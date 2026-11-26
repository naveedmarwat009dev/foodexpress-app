use axum::{extract::State, Json};
use serde_json::{json, Value};

use crate::{
    error::{AppError, AppResult},
    models::{Category, Coupon, ValidateCouponReq},
    pricing, AppState,
};

pub async fn health(State(s): State<AppState>) -> AppResult<Json<Value>> {
    sqlx::query("SELECT 1").execute(&s.pool).await?;
    Ok(Json(json!({ "status": "ok", "service": "foodexpress-api", "version": env!("CARGO_PKG_VERSION") })))
}

/// Public app configuration so the client never hard-codes business values.
pub async fn config() -> Json<Value> {
    let wallets: Vec<Value> = pricing::WALLETS
        .iter()
        .map(|(name, account)| json!({ "name": name, "account": account }))
        .collect();
    Json(json!({
        "currency": "Rs.",
        "delivery_fee": pricing::DELIVERY_FEE,
        "free_delivery_above": pricing::FREE_DELIVERY_ABOVE,
        "tax_rate": pricing::TAX_RATE,
        "wallets": wallets,
    }))
}

pub async fn categories(State(s): State<AppState>) -> AppResult<Json<Vec<Category>>> {
    let rows = sqlx::query_as::<_, Category>(
        "SELECT c.id, c.name, c.icon,
                (SELECT COUNT(*) FROM foods f WHERE f.category_id = c.id AND f.is_available = 1) AS item_count
         FROM categories c ORDER BY c.sort_order",
    )
    .fetch_all(&s.pool)
    .await?;
    Ok(Json(rows))
}

pub async fn list_coupons(State(s): State<AppState>) -> AppResult<Json<Vec<Coupon>>> {
    let rows = sqlx::query_as::<_, Coupon>("SELECT * FROM coupons WHERE is_active = 1 ORDER BY min_order")
        .fetch_all(&s.pool)
        .await?;
    Ok(Json(rows))
}

pub async fn find_coupon(pool: &sqlx::SqlitePool, code: &str) -> AppResult<Coupon> {
    sqlx::query_as::<_, Coupon>("SELECT * FROM coupons WHERE code = ? COLLATE NOCASE")
        .bind(code.trim())
        .fetch_optional(pool)
        .await?
        .ok_or_else(|| AppError::BadRequest("Invalid coupon code".into()))
}

pub async fn validate_coupon(
    State(s): State<AppState>,
    Json(req): Json<ValidateCouponReq>,
) -> AppResult<Json<Value>> {
    let coupon = find_coupon(&s.pool, &req.code).await?;
    let discount = pricing::coupon_discount(&coupon, req.subtotal).map_err(AppError::BadRequest)?;
    Ok(Json(json!({
        "code": coupon.code,
        "description": coupon.description,
        "discount": discount,
    })))
}
