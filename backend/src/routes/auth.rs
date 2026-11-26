use axum::{extract::State, Json};

use crate::{
    auth::{create_token, hash_password, verify_password, AuthUser},
    error::{AppError, AppResult},
    models::{AuthResponse, LoginReq, RegisterReq, UpdateProfileReq, User},
    AppState,
};

async fn load_user(pool: &sqlx::SqlitePool, id: i64) -> AppResult<User> {
    sqlx::query_as::<_, User>("SELECT * FROM users WHERE id = ?")
        .bind(id)
        .fetch_optional(pool)
        .await?
        .ok_or_else(|| AppError::NotFound("User not found".into()))
}

fn valid_email(e: &str) -> bool {
    let parts: Vec<&str> = e.split('@').collect();
    parts.len() == 2 && !parts[0].is_empty() && parts[1].contains('.')
}

pub async fn register(
    State(s): State<AppState>,
    Json(req): Json<RegisterReq>,
) -> AppResult<Json<AuthResponse>> {
    let name = req.name.trim();
    let email = req.email.trim().to_lowercase();
    if name.len() < 2 {
        return Err(AppError::BadRequest("Name must be at least 2 characters".into()));
    }
    if !valid_email(&email) {
        return Err(AppError::BadRequest("Please enter a valid email".into()));
    }
    if req.password.len() < 6 {
        return Err(AppError::BadRequest("Password must be at least 6 characters".into()));
    }
    let hash = hash_password(&req.password).map_err(|e| AppError::Internal(e.to_string()))?;

    let id = sqlx::query("INSERT INTO users (name, email, phone, password_hash) VALUES (?, ?, ?, ?)")
        .bind(name)
        .bind(&email)
        .bind(req.phone.as_deref().map(str::trim))
        .bind(hash)
        .execute(&s.pool)
        .await
        .map_err(|e| match AppError::from(e) {
            AppError::Conflict(_) => AppError::Conflict("An account with this email already exists".into()),
            other => other,
        })?
        .last_insert_rowid();

    let user = load_user(&s.pool, id).await?;
    let token = create_token(user.id, &user.role, &s.jwt_secret)?;
    Ok(Json(AuthResponse { token, user }))
}

pub async fn login(
    State(s): State<AppState>,
    Json(req): Json<LoginReq>,
) -> AppResult<Json<AuthResponse>> {
    let user = sqlx::query_as::<_, User>("SELECT * FROM users WHERE email = ?")
        .bind(req.email.trim().to_lowercase())
        .fetch_optional(&s.pool)
        .await?
        .filter(|u| verify_password(&req.password, &u.password_hash))
        .ok_or_else(|| AppError::Unauthorized("Incorrect email or password".into()))?;
    let token = create_token(user.id, &user.role, &s.jwt_secret)?;
    Ok(Json(AuthResponse { token, user }))
}

pub async fn me(State(s): State<AppState>, user: AuthUser) -> AppResult<Json<User>> {
    Ok(Json(load_user(&s.pool, user.id).await?))
}

pub async fn update_me(
    State(s): State<AppState>,
    user: AuthUser,
    Json(req): Json<UpdateProfileReq>,
) -> AppResult<Json<User>> {
    if let Some(name) = req.name.as_deref().map(str::trim) {
        if name.len() < 2 {
            return Err(AppError::BadRequest("Name must be at least 2 characters".into()));
        }
        sqlx::query("UPDATE users SET name = ? WHERE id = ?")
            .bind(name)
            .bind(user.id)
            .execute(&s.pool)
            .await?;
    }
    if let Some(phone) = req.phone.as_deref().map(str::trim) {
        sqlx::query("UPDATE users SET phone = ? WHERE id = ?")
            .bind(phone)
            .bind(user.id)
            .execute(&s.pool)
            .await?;
    }
    Ok(Json(load_user(&s.pool, user.id).await?))
}
