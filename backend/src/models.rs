//! Database rows and API DTOs.

use serde::{Deserialize, Serialize};
use sqlx::FromRow;

// ---------- Users ----------
#[derive(Debug, Serialize, FromRow)]
pub struct User {
    pub id: i64,
    pub name: String,
    pub email: String,
    pub phone: Option<String>,
    pub role: String,
    pub created_at: String,
    #[serde(skip_serializing)]
    pub password_hash: String,
}

#[derive(Deserialize)]
pub struct RegisterReq {
    pub name: String,
    pub email: String,
    pub password: String,
    pub phone: Option<String>,
}

#[derive(Deserialize)]
pub struct LoginReq {
    pub email: String,
    pub password: String,
}

#[derive(Deserialize)]
pub struct UpdateProfileReq {
    pub name: Option<String>,
    pub phone: Option<String>,
}

#[derive(Serialize)]
pub struct AuthResponse {
    pub token: String,
    pub user: User,
}

// ---------- Catalogue ----------
#[derive(Debug, Serialize, FromRow)]
pub struct Category {
    pub id: i64,
    pub name: String,
    pub icon: String,
    pub item_count: i64,
}

#[derive(Debug, Serialize, FromRow)]
pub struct Food {
    pub id: i64,
    pub name: String,
    pub description: String,
    pub price: f64,
    pub category_id: i64,
    pub category: String,
    pub image_url: String,
    pub rating: f64,
    pub review_count: i64,
    pub prep_time_mins: i64,
    pub is_veg: bool,
    pub is_spicy: bool,
    pub is_available: bool,
    pub is_favorite: bool,
}

#[derive(Deserialize)]
pub struct FoodQuery {
    pub category: Option<String>,
    pub search: Option<String>,
    /// popular | rating | price_asc | price_desc | prep_time | newest
    pub sort: Option<String>,
    pub veg: Option<bool>,
    pub max_price: Option<f64>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
    pub include_unavailable: Option<bool>,
}

#[derive(Serialize)]
pub struct Paginated<T> {
    pub items: Vec<T>,
    pub total: i64,
    pub page: i64,
    pub limit: i64,
}

#[derive(Deserialize)]
pub struct FoodUpsert {
    pub name: String,
    pub description: Option<String>,
    pub price: f64,
    pub category_id: i64,
    pub image_url: Option<String>,
    pub prep_time_mins: Option<i64>,
    pub is_veg: Option<bool>,
    pub is_spicy: Option<bool>,
    pub is_available: Option<bool>,
}

// ---------- Reviews ----------
#[derive(Debug, Serialize, FromRow)]
pub struct Review {
    pub id: i64,
    pub food_id: i64,
    pub user_id: i64,
    pub user_name: String,
    pub rating: i64,
    pub comment: String,
    pub created_at: String,
    pub verified: bool,
}

#[derive(Deserialize)]
pub struct ReviewReq {
    pub rating: i64,
    pub comment: Option<String>,
}

// ---------- Coupons ----------
#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Coupon {
    pub code: String,
    pub description: String,
    pub discount_type: String,
    pub value: f64,
    pub min_order: f64,
    pub max_discount: Option<f64>,
    pub is_active: bool,
}

#[derive(Deserialize)]
pub struct ValidateCouponReq {
    pub code: String,
    pub subtotal: f64,
}

// ---------- Orders ----------
#[derive(Deserialize)]
pub struct OrderItemReq {
    pub food_id: i64,
    pub qty: i64,
}

#[derive(Deserialize)]
pub struct CreateOrderReq {
    pub items: Vec<OrderItemReq>,
    pub is_delivery: bool,
    pub address: Option<String>,
    pub phone: Option<String>,
    pub notes: Option<String>,
    pub payment_method: String,
    pub wallet: Option<String>,
    pub coupon_code: Option<String>,
}

#[derive(Debug, Serialize, FromRow)]
pub struct OrderRow {
    pub id: i64,
    pub order_number: String,
    pub user_id: i64,
    pub customer_name: String,
    pub is_delivery: bool,
    pub address: String,
    pub phone: Option<String>,
    pub notes: Option<String>,
    pub payment_method: String,
    pub wallet: Option<String>,
    pub subtotal: f64,
    pub delivery_fee: f64,
    pub discount: f64,
    pub tax: f64,
    pub total: f64,
    pub coupon_code: Option<String>,
    pub status: String,
    pub estimated_mins: i64,
    pub created_at: String,
    pub item_count: i64,
}

#[derive(Debug, Serialize, FromRow)]
pub struct OrderItem {
    pub food_id: i64,
    pub name: String,
    pub image_url: String,
    pub unit_price: f64,
    pub qty: i64,
}

#[derive(Debug, Serialize, FromRow)]
pub struct StatusEvent {
    pub status: String,
    pub note: Option<String>,
    pub created_at: String,
}

#[derive(Serialize)]
pub struct OrderDetail {
    #[serde(flatten)]
    pub order: OrderRow,
    pub items: Vec<OrderItem>,
    pub history: Vec<StatusEvent>,
}

#[derive(Deserialize)]
pub struct UpdateStatusReq {
    pub status: String,
    pub note: Option<String>,
}
