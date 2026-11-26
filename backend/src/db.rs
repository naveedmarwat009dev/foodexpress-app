use std::str::FromStr;

use serde::Deserialize;
use sqlx::{
    sqlite::{SqliteConnectOptions, SqlitePoolOptions},
    SqlitePool,
};

use crate::auth::hash_password;

pub async fn connect(url: &str) -> Result<SqlitePool, sqlx::Error> {
    let opts = SqliteConnectOptions::from_str(url)?
        .create_if_missing(true)
        .foreign_keys(true)
        .journal_mode(sqlx::sqlite::SqliteJournalMode::Wal);
    SqlitePoolOptions::new()
        .max_connections(8)
        .connect_with(opts)
        .await
}

#[derive(Deserialize)]
struct SeedFood {
    name: String,
    price: f64,
    category: String,
    image_url: String,
    description: String,
    rating: f64,
    review_count: i64,
    prep_time_mins: i64,
    is_veg: bool,
    is_spicy: bool,
}

/// Runs migrations and, on first start, fills the database with demo data
/// (categories, 100 menu items, coupons and two demo accounts).
pub async fn migrate_and_seed(pool: &SqlitePool) -> Result<(), Box<dyn std::error::Error>> {
    sqlx::migrate!("./migrations").run(pool).await?;

    let (count,): (i64,) = sqlx::query_as("SELECT COUNT(*) FROM foods")
        .fetch_one(pool)
        .await?;
    if count > 0 {
        return Ok(());
    }

    tracing::info!("Empty database detected — seeding demo data…");
    let mut tx = pool.begin().await?;

    let categories = [
        ("Burgers", "🍔", 1),
        ("Pizzas", "🍕", 2),
        ("Fast Food", "🍟", 3),
        ("Desi", "🍛", 4),
        ("Desserts", "🍰", 5),
    ];
    for (name, icon, order) in categories {
        sqlx::query("INSERT INTO categories (name, icon, sort_order) VALUES (?, ?, ?)")
            .bind(name)
            .bind(icon)
            .bind(order)
            .execute(&mut *tx)
            .await?;
    }

    let foods: Vec<SeedFood> = serde_json::from_str(include_str!("../seed/foods.json"))?;
    for f in &foods {
        sqlx::query(
            "INSERT INTO foods (name, description, price, category_id, image_url, rating,
                                review_count, prep_time_mins, is_veg, is_spicy)
             VALUES (?, ?, ?, (SELECT id FROM categories WHERE name = ?), ?, ?, ?, ?, ?, ?)",
        )
        .bind(&f.name)
        .bind(&f.description)
        .bind(f.price)
        .bind(&f.category)
        .bind(&f.image_url)
        .bind(f.rating)
        .bind(f.review_count)
        .bind(f.prep_time_mins)
        .bind(f.is_veg)
        .bind(f.is_spicy)
        .execute(&mut *tx)
        .await?;
    }

    let coupons = [
        ("WELCOME20", "20% off your first order (max Rs. 500)", "percent", 20.0, 500.0, Some(500.0)),
        ("FOOD10", "10% off orders above Rs. 1000", "percent", 10.0, 1000.0, None),
        ("FLAT150", "Flat Rs. 150 off orders above Rs. 1500", "flat", 150.0, 1500.0, None),
    ];
    for (code, desc, kind, value, min, max) in coupons {
        sqlx::query(
            "INSERT INTO coupons (code, description, discount_type, value, min_order, max_discount)
             VALUES (?, ?, ?, ?, ?, ?)",
        )
        .bind(code)
        .bind(desc)
        .bind(kind)
        .bind(value)
        .bind(min)
        .bind(max)
        .execute(&mut *tx)
        .await?;
    }

    // Demo accounts for the project presentation.
    let users = [
        ("Admin", "admin@foodexpress.com", "admin123", "admin"),
        ("Demo Customer", "customer@foodexpress.com", "customer123", "customer"),
    ];
    for (name, email, pass, role) in users {
        let hash = hash_password(pass).map_err(|e| format!("{e:?}"))?;
        sqlx::query("INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)")
            .bind(name)
            .bind(email)
            .bind(hash)
            .bind(role)
            .execute(&mut *tx)
            .await?;
    }

    tx.commit().await?;
    tracing::info!("Seeded {} foods, {} categories, 3 coupons, 2 users", foods.len(), 5);
    Ok(())
}
