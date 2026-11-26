use axum::{
    routing::{get, patch, post, put},
    Router,
};

use crate::AppState;

mod admin;
mod auth;
mod foods;
mod meta;
mod orders;

pub fn router() -> Router<AppState> {
    Router::new()
        // meta
        .route("/health", get(meta::health))
        .route("/config", get(meta::config))
        .route("/categories", get(meta::categories))
        .route("/coupons", get(meta::list_coupons))
        .route("/coupons/validate", post(meta::validate_coupon))
        // auth
        .route("/auth/register", post(auth::register))
        .route("/auth/login", post(auth::login))
        .route("/auth/me", get(auth::me).put(auth::update_me))
        // catalogue
        .route("/foods", get(foods::list))
        .route("/foods/:id", get(foods::get_one))
        .route("/foods/:id/reviews", get(foods::reviews).post(foods::add_review))
        .route("/favorites", get(foods::favorites))
        .route("/favorites/:food_id", post(foods::toggle_favorite))
        // orders
        .route("/orders", get(orders::my_orders).post(orders::create))
        .route("/orders/:id", get(orders::get_one))
        .route("/orders/:id/cancel", post(orders::cancel))
        // admin
        .route("/admin/stats", get(admin::stats))
        .route("/admin/orders", get(admin::orders))
        .route("/admin/orders/:id/status", patch(admin::update_status))
        .route("/admin/foods", post(admin::create_food))
        .route("/admin/foods/:id", put(admin::update_food).delete(admin::delete_food))
}
