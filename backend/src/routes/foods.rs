use axum::{
    extract::{Path, Query, State},
    Json,
};
use serde_json::{json, Value};
use sqlx::{QueryBuilder, Sqlite};

use crate::{
    auth::{AuthUser, MaybeUser},
    error::{AppError, AppResult},
    models::{Food, FoodQuery, Paginated, Review, ReviewReq},
    AppState,
};

pub const FOOD_SELECT: &str = "SELECT f.id, f.name, f.description, f.price, f.category_id,
        c.name AS category, f.image_url, f.rating, f.review_count, f.prep_time_mins,
        f.is_veg, f.is_spicy, f.is_available,
        EXISTS(SELECT 1 FROM favorites fv WHERE fv.food_id = f.id AND fv.user_id = ";

fn push_filters(qb: &mut QueryBuilder<'_, Sqlite>, q: &FoodQuery, is_admin: bool) {
    qb.push(" WHERE 1 = 1");
    if !(is_admin && q.include_unavailable.unwrap_or(false)) {
        qb.push(" AND f.is_available = 1");
    }
    if let Some(cat) = q.category.as_ref().filter(|c| !c.is_empty() && *c != "All") {
        qb.push(" AND c.name = ").push_bind(cat.clone());
    }
    if let Some(term) = q.search.as_ref().map(|s| s.trim()).filter(|s| !s.is_empty()) {
        let like = format!("%{}%", term.to_lowercase());
        qb.push(" AND (LOWER(f.name) LIKE ")
            .push_bind(like.clone())
            .push(" OR LOWER(f.description) LIKE ")
            .push_bind(like)
            .push(")");
    }
    if q.veg == Some(true) {
        qb.push(" AND f.is_veg = 1");
    }
    if let Some(max) = q.max_price {
        qb.push(" AND f.price <= ").push_bind(max);
    }
}

/// GET /api/foods — search, filter, sort and paginate the menu.
pub async fn list(
    State(s): State<AppState>,
    MaybeUser(user): MaybeUser,
    Query(q): Query<FoodQuery>,
) -> AppResult<Json<Paginated<Food>>> {
    let uid = user.as_ref().map(|u| u.id).unwrap_or(-1);
    let is_admin = user.as_ref().map(|u| u.is_admin()).unwrap_or(false);
    let page = q.page.unwrap_or(1).max(1);
    let limit = q.limit.unwrap_or(30).clamp(1, 200);

    let mut count_qb: QueryBuilder<Sqlite> =
        QueryBuilder::new("SELECT COUNT(*) FROM foods f JOIN categories c ON c.id = f.category_id");
    push_filters(&mut count_qb, &q, is_admin);
    let (total,): (i64,) = count_qb.build_query_as().fetch_one(&s.pool).await?;

    let mut qb: QueryBuilder<Sqlite> = QueryBuilder::new(FOOD_SELECT);
    qb.push_bind(uid)
        .push(") AS is_favorite FROM foods f JOIN categories c ON c.id = f.category_id");
    push_filters(&mut qb, &q, is_admin);
    let order = match q.sort.as_deref() {
        Some("rating") => "f.rating DESC, f.review_count DESC",
        Some("price_asc") => "f.price ASC",
        Some("price_desc") => "f.price DESC",
        Some("prep_time") => "f.prep_time_mins ASC",
        Some("newest") => "f.id DESC",
        _ => "f.review_count DESC, f.rating DESC", // popular
    };
    qb.push(" ORDER BY ").push(order);
    qb.push(" LIMIT ").push_bind(limit).push(" OFFSET ").push_bind((page - 1) * limit);

    let items = qb.build_query_as::<Food>().fetch_all(&s.pool).await?;
    Ok(Json(Paginated { items, total, page, limit }))
}

pub async fn load_food(pool: &sqlx::SqlitePool, id: i64, uid: i64) -> AppResult<Food> {
    let sql = format!(
        "{FOOD_SELECT} ?) AS is_favorite FROM foods f JOIN categories c ON c.id = f.category_id WHERE f.id = ?"
    );
    sqlx::query_as::<_, Food>(&sql)
        .bind(uid)
        .bind(id)
        .fetch_optional(pool)
        .await?
        .ok_or_else(|| AppError::NotFound("Food item not found".into()))
}

pub async fn get_one(
    State(s): State<AppState>,
    MaybeUser(user): MaybeUser,
    Path(id): Path<i64>,
) -> AppResult<Json<Food>> {
    let uid = user.map(|u| u.id).unwrap_or(-1);
    Ok(Json(load_food(&s.pool, id, uid).await?))
}

// ---------- Reviews ----------
pub async fn reviews(State(s): State<AppState>, Path(id): Path<i64>) -> AppResult<Json<Vec<Review>>> {
    let rows = sqlx::query_as::<_, Review>(
        "SELECT r.id, r.food_id, r.user_id, u.name AS user_name, r.rating, r.comment, r.created_at,
                EXISTS(SELECT 1 FROM order_items oi JOIN orders o ON o.id = oi.order_id
                       WHERE oi.food_id = r.food_id AND o.user_id = r.user_id
                         AND o.status = 'delivered') AS verified
         FROM reviews r JOIN users u ON u.id = r.user_id
         WHERE r.food_id = ? ORDER BY r.created_at DESC, r.id DESC LIMIT 50",
    )
    .bind(id)
    .fetch_all(&s.pool)
    .await?;
    Ok(Json(rows))
}

/// POST /api/foods/:id/reviews — create or update the caller's review and
/// recompute the item's average rating incrementally.
pub async fn add_review(
    State(s): State<AppState>,
    user: AuthUser,
    Path(food_id): Path<i64>,
    Json(req): Json<ReviewReq>,
) -> AppResult<Json<Value>> {
    if !(1..=5).contains(&req.rating) {
        return Err(AppError::BadRequest("Rating must be between 1 and 5".into()));
    }
    let comment = req.comment.unwrap_or_default().trim().chars().take(500).collect::<String>();
    let mut tx = s.pool.begin().await?;

    let (rating, count): (f64, i64) =
        sqlx::query_as("SELECT rating, review_count FROM foods WHERE id = ?")
            .bind(food_id)
            .fetch_optional(&mut *tx)
            .await?
            .ok_or_else(|| AppError::NotFound("Food item not found".into()))?;

    let previous: Option<(i64,)> =
        sqlx::query_as("SELECT rating FROM reviews WHERE food_id = ? AND user_id = ?")
            .bind(food_id)
            .bind(user.id)
            .fetch_optional(&mut *tx)
            .await?;

    let (new_rating, new_count) = match previous {
        Some((old,)) => {
            sqlx::query("UPDATE reviews SET rating = ?, comment = ?, created_at = datetime('now') WHERE food_id = ? AND user_id = ?")
                .bind(req.rating).bind(&comment).bind(food_id).bind(user.id)
                .execute(&mut *tx).await?;
            let c = count.max(1);
            ((rating * c as f64 - old as f64 + req.rating as f64) / c as f64, c)
        }
        None => {
            sqlx::query("INSERT INTO reviews (food_id, user_id, rating, comment) VALUES (?, ?, ?, ?)")
                .bind(food_id).bind(user.id).bind(req.rating).bind(&comment)
                .execute(&mut *tx).await?;
            ((rating * count as f64 + req.rating as f64) / (count + 1) as f64, count + 1)
        }
    };
    let new_rating = (new_rating * 10.0).round() / 10.0;
    sqlx::query("UPDATE foods SET rating = ?, review_count = ? WHERE id = ?")
        .bind(new_rating)
        .bind(new_count)
        .bind(food_id)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;

    Ok(Json(json!({ "rating": new_rating, "review_count": new_count })))
}

// ---------- Favourites ----------
pub async fn favorites(State(s): State<AppState>, user: AuthUser) -> AppResult<Json<Vec<Food>>> {
    let sql = format!(
        "{FOOD_SELECT} ?) AS is_favorite FROM foods f JOIN categories c ON c.id = f.category_id
         JOIN favorites fav ON fav.food_id = f.id AND fav.user_id = ?
         ORDER BY fav.created_at DESC"
    );
    let rows = sqlx::query_as::<_, Food>(&sql)
        .bind(user.id)
        .bind(user.id)
        .fetch_all(&s.pool)
        .await?;
    Ok(Json(rows))
}

pub async fn toggle_favorite(
    State(s): State<AppState>,
    user: AuthUser,
    Path(food_id): Path<i64>,
) -> AppResult<Json<Value>> {
    let removed = sqlx::query("DELETE FROM favorites WHERE user_id = ? AND food_id = ?")
        .bind(user.id)
        .bind(food_id)
        .execute(&s.pool)
        .await?
        .rows_affected();
    if removed > 0 {
        return Ok(Json(json!({ "is_favorite": false })));
    }
    sqlx::query("INSERT INTO favorites (user_id, food_id) VALUES (?, ?)")
        .bind(user.id)
        .bind(food_id)
        .execute(&s.pool)
        .await
        .map_err(|e| match AppError::from(e) {
            AppError::Conflict(_) => AppError::NotFound("Food item not found".into()),
            other => other,
        })?;
    Ok(Json(json!({ "is_favorite": true })))
}
