use std::collections::BTreeMap;

use axum::{
    extract::{Path, State},
    Json,
};
use sqlx::SqlitePool;

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    models::{CreateOrderReq, OrderDetail, OrderItem, OrderRow, StatusEvent},
    pricing,
    routes::meta::find_coupon,
    AppState,
};

pub const ORDER_SELECT: &str = "SELECT o.id, o.order_number, o.user_id, u.name AS customer_name,
        o.is_delivery, o.address, o.phone, o.notes, o.payment_method, o.wallet, o.subtotal,
        o.delivery_fee, o.discount, o.tax, o.total, o.coupon_code, o.status, o.estimated_mins,
        o.created_at,
        (SELECT COALESCE(SUM(qty), 0) FROM order_items WHERE order_id = o.id) AS item_count
    FROM orders o JOIN users u ON u.id = o.user_id";

pub async fn load_order(pool: &SqlitePool, id: i64) -> AppResult<OrderDetail> {
    let order = sqlx::query_as::<_, OrderRow>(&format!("{ORDER_SELECT} WHERE o.id = ?"))
        .bind(id)
        .fetch_optional(pool)
        .await?
        .ok_or_else(|| AppError::NotFound("Order not found".into()))?;
    let items = sqlx::query_as::<_, OrderItem>(
        "SELECT food_id, name, image_url, unit_price, qty FROM order_items WHERE order_id = ? ORDER BY id",
    )
    .bind(id)
    .fetch_all(pool)
    .await?;
    let history = sqlx::query_as::<_, StatusEvent>(
        "SELECT status, note, created_at FROM order_status_history WHERE order_id = ? ORDER BY id",
    )
    .bind(id)
    .fetch_all(pool)
    .await?;
    Ok(OrderDetail { order, items, history })
}

fn new_order_number() -> String {
    let date = chrono::Utc::now().format("%y%m%d");
    let suffix: String = uuid::Uuid::new_v4().simple().to_string()[..5].to_uppercase();
    format!("FE-{date}-{suffix}")
}

/// POST /api/orders — the server recalculates every price from the database,
/// so the client cannot tamper with totals.
pub async fn create(
    State(s): State<AppState>,
    user: AuthUser,
    Json(req): Json<CreateOrderReq>,
) -> AppResult<Json<OrderDetail>> {
    if req.items.is_empty() {
        return Err(AppError::BadRequest("Your cart is empty".into()));
    }
    let address = req.address.as_deref().unwrap_or("").trim().to_string();
    if req.is_delivery && address.len() < 5 {
        return Err(AppError::BadRequest("Please enter a complete delivery address".into()));
    }
    let wallet = match req.payment_method.as_str() {
        "COD" => None,
        "Digital" => {
            let w = req.wallet.clone().unwrap_or_default();
            if !pricing::WALLETS.iter().any(|(name, _)| *name == w) {
                return Err(AppError::BadRequest("Please choose a valid wallet".into()));
            }
            Some(w)
        }
        _ => return Err(AppError::BadRequest("Unknown payment method".into())),
    };

    // Merge duplicate lines and validate quantities.
    let mut qty_by_food: BTreeMap<i64, i64> = BTreeMap::new();
    for it in &req.items {
        if !(1..=50).contains(&it.qty) {
            return Err(AppError::BadRequest("Quantity must be between 1 and 50".into()));
        }
        *qty_by_food.entry(it.food_id).or_default() += it.qty;
    }

    let mut tx = s.pool.begin().await?;
    let mut lines = Vec::new();
    let (mut subtotal, mut max_prep, mut total_qty) = (0.0_f64, 0_i64, 0_i64);
    for (food_id, qty) in &qty_by_food {
        let row: Option<(String, f64, String, i64, bool)> = sqlx::query_as(
            "SELECT name, price, image_url, prep_time_mins, is_available FROM foods WHERE id = ?",
        )
        .bind(food_id)
        .fetch_optional(&mut *tx)
        .await?;
        let (name, price, image, prep, available) =
            row.ok_or_else(|| AppError::BadRequest(format!("Item #{food_id} no longer exists")))?;
        if !available {
            return Err(AppError::BadRequest(format!("{name} is currently unavailable")));
        }
        subtotal += price * *qty as f64;
        max_prep = max_prep.max(prep);
        total_qty += qty;
        lines.push((*food_id, name, image, price, *qty));
    }

    let (coupon_code, discount) = match req.coupon_code.as_deref().map(str::trim).filter(|c| !c.is_empty()) {
        Some(code) => {
            let c = find_coupon(&s.pool, code).await?;
            let d = pricing::coupon_discount(&c, subtotal).map_err(AppError::BadRequest)?;
            (Some(c.code), d)
        }
        None => (None, 0.0),
    };
    let bill = pricing::compute_bill(subtotal, discount, req.is_delivery);
    let eta = pricing::estimate_minutes(max_prep, total_qty, req.is_delivery);

    let order_id = sqlx::query(
        "INSERT INTO orders (order_number, user_id, is_delivery, address, phone, notes, payment_method,
                             wallet, subtotal, delivery_fee, discount, tax, total, coupon_code, estimated_mins)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(new_order_number())
    .bind(user.id)
    .bind(req.is_delivery)
    .bind(if req.is_delivery { address } else { "Pickup from restaurant".to_string() })
    .bind(req.phone.as_deref().map(str::trim))
    .bind(req.notes.as_deref().map(str::trim).filter(|n| !n.is_empty()))
    .bind(&req.payment_method)
    .bind(wallet)
    .bind(bill.subtotal)
    .bind(bill.delivery_fee)
    .bind(bill.discount)
    .bind(bill.tax)
    .bind(bill.total)
    .bind(coupon_code)
    .bind(eta)
    .execute(&mut *tx)
    .await?
    .last_insert_rowid();

    for (food_id, name, image, price, qty) in lines {
        sqlx::query(
            "INSERT INTO order_items (order_id, food_id, name, image_url, unit_price, qty) VALUES (?, ?, ?, ?, ?, ?)",
        )
        .bind(order_id)
        .bind(food_id)
        .bind(name)
        .bind(image)
        .bind(price)
        .bind(qty)
        .execute(&mut *tx)
        .await?;
    }
    sqlx::query("INSERT INTO order_status_history (order_id, status, note) VALUES (?, 'pending', 'Order placed')")
        .bind(order_id)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;

    tracing::info!(order_id, user = user.id, total = bill.total, "order placed");
    Ok(Json(load_order(&s.pool, order_id).await?))
}

pub async fn my_orders(State(s): State<AppState>, user: AuthUser) -> AppResult<Json<Vec<OrderRow>>> {
    let rows = sqlx::query_as::<_, OrderRow>(&format!(
        "{ORDER_SELECT} WHERE o.user_id = ? ORDER BY o.id DESC"
    ))
    .bind(user.id)
    .fetch_all(&s.pool)
    .await?;
    Ok(Json(rows))
}

pub async fn get_one(
    State(s): State<AppState>,
    user: AuthUser,
    Path(id): Path<i64>,
) -> AppResult<Json<OrderDetail>> {
    let detail = load_order(&s.pool, id).await?;
    if detail.order.user_id != user.id && !user.is_admin() {
        return Err(AppError::NotFound("Order not found".into()));
    }
    Ok(Json(detail))
}

pub async fn cancel(
    State(s): State<AppState>,
    user: AuthUser,
    Path(id): Path<i64>,
) -> AppResult<Json<OrderDetail>> {
    let detail = load_order(&s.pool, id).await?;
    if detail.order.user_id != user.id {
        return Err(AppError::NotFound("Order not found".into()));
    }
    if detail.order.status != "pending" {
        return Err(AppError::BadRequest(
            "This order is already being processed and can no longer be cancelled".into(),
        ));
    }
    set_status(&s.pool, id, "cancelled", Some("Cancelled by customer")).await?;
    Ok(Json(load_order(&s.pool, id).await?))
}

pub async fn set_status(pool: &SqlitePool, id: i64, status: &str, note: Option<&str>) -> AppResult<()> {
    let mut tx = pool.begin().await?;
    sqlx::query("UPDATE orders SET status = ? WHERE id = ?")
        .bind(status)
        .bind(id)
        .execute(&mut *tx)
        .await?;
    sqlx::query("INSERT INTO order_status_history (order_id, status, note) VALUES (?, ?, ?)")
        .bind(id)
        .bind(status)
        .bind(note)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(())
}
