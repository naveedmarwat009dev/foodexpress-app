//! FoodExpress API — entry point.
//!
//! Stack: Axum (HTTP) + SQLx (SQLite) + JWT auth + Argon2 password hashing.

mod auth;
mod config;
mod db;
mod error;
mod models;
mod pricing;
mod routes;

use std::net::SocketAddr;

use axum::Router;
use sqlx::SqlitePool;
use tower_http::{
    cors::{Any, CorsLayer},
    trace::TraceLayer,
};
use tracing_subscriber::EnvFilter;

/// Shared state handed to every request handler.
#[derive(Clone)]
pub struct AppState {
    pub pool: SqlitePool,
    pub jwt_secret: String,
}

#[tokio::main]
async fn main() -> anyhow_like::Result {
    dotenvy::dotenv().ok();
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| EnvFilter::new("foodexpress_api=debug,tower_http=info")),
        )
        .init();

    let cfg = config::Config::from_env();
    let pool = db::connect(&cfg.database_url).await?;
    db::migrate_and_seed(&pool).await?;

    let state = AppState {
        pool,
        jwt_secret: cfg.jwt_secret.clone(),
    };

    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_methods(Any)
        .allow_headers(Any);

    let app = Router::new()
        .nest("/api", routes::router())
        .layer(TraceLayer::new_for_http())
        .layer(cors)
        .with_state(state);

    let addr: SocketAddr = format!("{}:{}", cfg.host, cfg.port).parse()?;
    tracing::info!("🍔 FoodExpress API running on http://{addr}");
    tracing::info!("   Health check: http://localhost:{}/api/health", cfg.port);
    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app).await?;
    Ok(())
}

/// Tiny helper so `main` can use `?` on any error type without pulling in `anyhow`.
mod anyhow_like {
    pub type Result = std::result::Result<(), Box<dyn std::error::Error>>;
}
