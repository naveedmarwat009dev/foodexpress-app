use axum::{
    extract::{Path, Query, State},
    Json,
};
use serde::Deserialize;
use serde_json::{json, Value};

use crate::{
    auth::AdminUser,
    error::{AppError, AppResult},
    models::{Food, FoodUpsert, OrderDetail, OrderRow, UpdateStatusReq},
    pricing,
    routes::{
        foods::load_food,
        orders::{load_order, set_status, ORDER_SELECT},
    },
    AppState,
};

/// GET /api/admin/stats — dashboard numbers.
pub async fn stats(State(s): State<AppState>, _admin: AdminUser) -> AppResult<Json<Value>> {
    let p = &s.pool;
    let (total_orders, revenue): (i64, f64) = sqlx::query_as(
        "SELECT COUNT(*), COALESCE(SUM(CASE WHEN status != 'cancelled' THEN total END), 0.0) FROM orders",
    )
    .fetch_one(p)
    .await?;
    let (today_orders, today_revenue): (i64, f64) = sqlx::query_as(
        "SELECT COUNT(*), COALESCE(SUM(CASE WHEN status != 'cancelled' THEN total END), 0.0)
         FROM orders WHERE date(created_at) = date('now')",
    )
    .fetch_one(p)
    .await?;
    let (active_orders,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) FROM orders WHERE status NOT IN ('delivered', 'cancelled')",
    )
    .fetch_one(p)
    .await?;
    let (customers,): (i64,) = sqlx::query_as("SELECT COUNT(*) FROM users WHERE role = 'customer'")
        .fetch_one(p)
        .await?;
    let (foods,): (i64,) = sqlx::query_as("SELECT COUNT(*) FROM foods").fetch_one(p).await?;

    let by_status: Vec<(String, i64)> =
        sqlx::query_as("SELECT status, COUNT(*) FROM orders GROUP BY status")
            .fetch_all(p)
            .await?;
    let top_items: Vec<(String, i64, f64)> = sqlx::query_as(
        "SELECT oi.name, SUM(oi.qty) AS q, SUM(oi.qty * oi.unit_price)
         FROM order_items oi JOIN orders o ON o.id = oi.order_id
         WHERE o.status != 'cancelled'
         GROUP BY oi.food_id ORDER BY q DESC LIMIT 5",
    )
    .fetch_all(p)
    .await?;
    let last_7: Vec<(String, f64, i64)> = sqlx::query_as(
        "WITH RECURSIVE d(day) AS (
             SELECT date('now', '-6 days') UNION ALL SELECT date(day, '+1 day') FROM d WHERE day < date('now'))
         SELECT d.day,
                COALESCE((SELECT SUM(total) FROM orders WHERE date(created_at) = d.day AND status != 'cancelled'), 0.0),
                (SELECT COUNT(*) FROM orders WHERE date(created_at) = d.day)
         FROM d ORDER BY d.day",
    )
    .fetch_all(p)
    .await?;

    Ok(Json(json!({
        "total_orders": total_orders,
        "total_revenue": revenue,
        "today_orders": today_orders,
        "today_revenue": today_revenue,
        "active_orders": active_orders,
        "total_customers": customers,
        "total_foods": foods,
        "orders_by_status": by_status.into_iter().map(|(k, v)| json!({"status": k, "count": v})).collect::<Vec<_>>(),
        "top_items": top_items.into_iter().map(|(n, q, r)| json!({"name": n, "qty": q, "revenue": r})).collect::<Vec<_>>(),
        "revenue_last_7_days": last_7.into_iter().map(|(d, r, c)| json!({"date": d, "revenue": r, "orders": c})).collect::<Vec<_>>(),
    })))
}

#[derive(Deserialize)]
pub struct AdminOrderQuery {
    pub status: Option<String>,
}

pub async fn orders(
    State(s): State<AppState>,
    _admin: AdminUser,
    Query(q): Query<AdminOrderQuery>,
) -> AppResult<Json<Vec<OrderRow>>> {
    let rows = match q.status.as_deref() {
        Some("active") => {
            sqlx::query_as::<_, OrderRow>(&format!(
                "{ORDER_SELECT} WHERE o.status NOT IN ('delivered','cancelled') ORDER BY o.id DESC"
            ))
            .fetch_all(&s.pool)
            .await?
        }
        Some(st) if !st.is_empty() && st != "all" => {
            sqlx::query_as::<_, OrderRow>(&format!("{ORDER_SELECT} WHERE o.status = ? ORDER BY o.id DESC"))
                .bind(st)
                .fetch_all(&s.pool)
                .await?
        }
        _ => {
            sqlx::query_as::<_, OrderRow>(&format!("{ORDER_SELECT} ORDER BY o.id DESC LIMIT 200"))
                .fetch_all(&s.pool)
                .await?
        }
    };
    Ok(Json(rows))
}

pub async fn update_status(
    State(s): State<AppState>,
    _admin: AdminUser,
    Path(id): Path<i64>,
    Json(req): Json<UpdateStatusReq>,
) -> AppResult<Json<OrderDetail>> {
    if !pricing::STATUSES.contains(&req.status.as_str()) {
        return Err(AppError::BadRequest("Unknown status".into()));
    }
    let current = load_order(&s.pool, id).await?;
    if !pricing::can_transition(&current.order.status, &req.status, current.order.is_delivery) {
        return Err(AppError::BadRequest(format!(
            "Cannot move an order from '{}' to '{}'",
            current.order.status, req.status
        )));
    }
    set_status(&s.pool, id, &req.status, req.note.as_deref()).await?;
    Ok(Json(load_order(&s.pool, id).await?))
}

fn validate_food(f: &FoodUpsert) -> AppResult<()> {
    if f.name.trim().len() < 2 {
        return Err(AppError::BadRequest("Name is too short".into()));
    }
    if f.price <= 0.0 {
        return Err(AppError::BadRequest("Price must be greater than zero".into()));
    }
    Ok(())
}

pub async fn create_food(
    State(s): State<AppState>,
    AdminUser(admin): AdminUser,
    Json(f): Json<FoodUpsert>,
) -> AppResult<Json<Food>> {
    validate_food(&f)?;
    let id = sqlx::query(
        "INSERT INTO foods (name, description, price, category_id, image_url, prep_time_mins, is_veg, is_spicy, is_available)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(f.name.trim())
    .bind(f.description.unwrap_or_default())
    .bind(f.price)
    .bind(f.category_id)
    .bind(f.image_url.unwrap_or_default())
    .bind(f.prep_time_mins.unwrap_or(15))
    .bind(f.is_veg.unwrap_or(false))
    .bind(f.is_spicy.unwrap_or(false))
    .bind(f.is_available.unwrap_or(true))
    .execute(&s.pool)
    .await?
    .last_insert_rowid();
    Ok(Json(load_food(&s.pool, id, admin.id).await?))
}

pub async fn update_food(
    State(s): State<AppState>,
    AdminUser(admin): AdminUser,
    Path(id): Path<i64>,
    Json(f): Json<FoodUpsert>,
) -> AppResult<Json<Food>> {
    validate_food(&f)?;
    let res = sqlx::query(
        "UPDATE foods SET name = ?, description = ?, price = ?, category_id = ?, image_url = ?,
                prep_time_mins = ?, is_veg = ?, is_spicy = ?, is_available = ? WHERE id = ?",
    )
    .bind(f.name.trim())
    .bind(f.description.unwrap_or_default())
    .bind(f.price)
    .bind(f.category_id)
    .bind(f.image_url.unwrap_or_default())
    .bind(f.prep_time_mins.unwrap_or(15))
    .bind(f.is_veg.unwrap_or(false))
    .bind(f.is_spicy.unwrap_or(false))
    .bind(f.is_available.unwrap_or(true))
    .bind(id)
    .execute(&s.pool)
    .await?;
    if res.rows_affected() == 0 {
        return Err(AppError::NotFound("Food item not found".into()));
    }
    Ok(Json(load_food(&s.pool, id, admin.id).await?))
}

pub async fn delete_food(
    State(s): State<AppState>,
    _admin: AdminUser,
    Path(id): Path<i64>,
) -> AppResult<Json<Value>> {
    let res = sqlx::query("DELETE FROM foods WHERE id = ?")
        .bind(id)
        .execute(&s.pool)
        .await
        .map_err(|e| match AppError::from(e) {
            AppError::Conflict(_) => AppError::Conflict(
                "This item appears in past orders. Mark it unavailable instead of deleting.".into(),
            ),
            other => other,
        })?;
    if res.rows_affected() == 0 {
        return Err(AppError::NotFound("Food item not found".into()));
    }
    Ok(Json(json!({ "deleted": true })))
}
