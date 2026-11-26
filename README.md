# 🍔 FoodExpress — Full-Stack Food Ordering App

**Flutter** mobile/web frontend + **Rust** REST API backend (Axum · SQLx · SQLite · JWT).

A complete food-delivery system: customers browse a 100-item menu, manage a cart, apply promo codes, pay by cash or wallet, and track orders live; admins run a kitchen dashboard, move orders through their workflow and manage the menu.

---

## ✨ Features

| Customer app | Admin panel | Backend |
|---|---|---|
| Sign up / log in (JWT, saved session) | Live dashboard: revenue, orders, customers | REST API in Rust (Axum 0.7) |
| Menu with search, categories, sorting, veg filter | 7-day revenue chart, best-sellers | SQLite database with migrations |
| Food details, ratings & written reviews | Order board with one-tap status actions | Argon2 password hashing |
| Favourites ❤️ | Auto-refresh every 10 s | JWT auth with customer / admin roles |
| Persistent cart with quantity controls | Add / edit / delete dishes | **Server-side price calculation** (tamper-proof) |
| Promo codes (WELCOME20, FOOD10, FLAT150) | Toggle availability (sold out) | Coupon engine (percent / flat, min order, cap) |
| Delivery or pickup, GST, free delivery over Rs. 2,500 | | Order status state machine with history |
| COD or digital wallet (EasyPaisa, JazzCash, NayaPay, bank) | | Pagination, filtering, sorting |
| Live order tracking with timeline & ETA countdown | | Verified-purchase review badges |
| Order history & one-tap reorder | | Unit tests, structured logging, CORS |
| Dark mode 🌙 | | Auto-seeding of 100 dishes + demo users |

---

## 🏗️ Architecture

```
┌──────────────────────┐    HTTP + JSON     ┌──────────────────────────┐
│   Flutter app        │ ─────────────────▶ │  Rust API (Axum)         │
│  Provider state mgmt │  Bearer JWT token  │  routes → handlers       │
│  ApiService (http)   │ ◀───────────────── │  pricing / auth modules  │
└──────────────────────┘                    │  SQLx  ──▶  SQLite file  │
                                            └──────────────────────────┘
```

```
foodexpress/
├── backend/                 Rust API
│   ├── Cargo.toml
│   ├── .env                 config (port, JWT secret, DB path)
│   ├── api.http             ready-made requests (VS Code REST Client)
│   ├── migrations/          SQL schema
│   ├── seed/foods.json      100 menu items
│   └── src/
│       ├── main.rs          server bootstrap, CORS, logging
│       ├── config.rs        env config
│       ├── db.rs            pool, migrations, seeding
│       ├── auth.rs          JWT + Argon2 + auth extractors
│       ├── error.rs         unified JSON error responses
│       ├── models.rs        DB rows & request/response DTOs
│       ├── pricing.rs       bill, coupons, ETA, status workflow (+ tests)
│       └── routes/          auth, foods, orders, admin, meta
├── frontend/                Flutter app
│   ├── pubspec.yaml
│   ├── setup.ps1 / setup.sh one-time platform setup
│   ├── lib/
│   │   ├── main.dart
│   │   ├── config/          API URL, theme
│   │   ├── models/          Food, Order, User, Config…
│   │   ├── services/        api_service.dart
│   │   ├── providers/       auth, cart, theme
│   │   ├── screens/         home, detail, cart, checkout, tracking, orders,
│   │   │                    favourites, profile, auth/, admin/
│   │   ├── widgets/         food card, cart bar, shared UI
│   │   └── utils/           formatters, status helpers
│   └── test/
└── .vscode/                 launch configs, tasks, recommended extensions
```

---

## 🧰 Prerequisites

1. **VS Code** with the recommended extensions (VS Code will prompt you): *Flutter*, *Dart*, *rust-analyzer*, *REST Client*.
2. **Rust** — install from <https://rustup.rs>.
   *Windows:* the installer will ask for **Visual Studio C++ Build Tools** — accept it (select "Desktop development with C++").
3. **Flutter SDK** (3.27 or newer) — <https://docs.flutter.dev/get-started/install>. Check with `flutter doctor`.

---

## 🚀 Running the project

### 1. Start the backend

```bash
cd backend
cargo run
```

First build takes 1–3 minutes. When you see

```
🍔 FoodExpress API running on http://0.0.0.0:8080
```

the database `foodexpress.db` has been created and seeded automatically. Test it: open <http://localhost:8080/api/health> in a browser.

> Leave this terminal running.

### 2. Set up & run the Flutter app (new terminal)

```powershell
cd frontend
powershell -ExecutionPolicy Bypass -File setup.ps1    # Windows, first time only
# ./setup.sh                                           # macOS / Linux
flutter run -d chrome
```

Or in VS Code: **Run and Debug → "Flutter: Chrome"** (F5).

The setup script runs `flutter create .` to generate the `android/`, `ios/`, `web/`, `windows/` folders and enables HTTP traffic for the Android emulator.

### Which device?

| Device | API URL used automatically |
|---|---|
| Chrome / Windows desktop | `http://localhost:8080/api` |
| Android emulator | `http://10.0.2.2:8080/api` |
| Real phone (same Wi-Fi) | `flutter run --dart-define=API_URL=http://<your-PC-IP>:8080/api` |

Find your PC's IP with `ipconfig` (Windows). Allow port 8080 through Windows Firewall if needed.

---

## 🔑 Demo accounts & codes

| Role | Email | Password |
|---|---|---|
| Admin | `admin@foodexpress.com` | `admin123` |
| Customer | `customer@foodexpress.com` | `customer123` |

The login screen has one-tap buttons to fill these in.

| Coupon | Rule |
|---|---|
| `WELCOME20` | 20% off, max Rs. 500 |
| `FOOD10` | 10% off orders above Rs. 1,000 |
| `FLAT150` | Rs. 150 off orders above Rs. 1,500 |

**Suggested demo flow:** log in as customer on Chrome → order → open a second browser window (or the Android emulator) as admin → accept and advance the order → watch the customer's tracking screen update live.

---

## 📡 API reference

Base URL: `http://localhost:8080/api` · 🔒 = requires `Authorization: Bearer <token>` · 👑 = admin only

| Method | Endpoint | Description |
|---|---|---|
| GET | `/health` | Service health |
| GET | `/config` | Delivery fee, tax rate, wallets |
| GET | `/categories` | Categories with item counts |
| GET | `/coupons` | Active coupons |
| POST | `/coupons/validate` | `{code, subtotal}` → discount |
| POST | `/auth/register` | `{name, email, password, phone?}` → `{token, user}` |
| POST | `/auth/login` | `{email, password}` → `{token, user}` |
| GET / PUT | `/auth/me` 🔒 | Get / update profile |
| GET | `/foods` | Query: `category, search, sort (popular, rating, price_asc, price_desc, prep_time, newest), veg, max_price, page, limit` |
| GET | `/foods/:id` | Single item |
| GET / POST | `/foods/:id/reviews` (POST 🔒) | List / add-or-update review `{rating 1-5, comment}` |
| GET | `/favorites` 🔒 | My favourites |
| POST | `/favorites/:food_id` 🔒 | Toggle favourite |
| POST | `/orders` 🔒 | Place order `{items:[{food_id,qty}], is_delivery, address, phone, notes, payment_method: COD/Digital, wallet, coupon_code}` |
| GET | `/orders` 🔒 | My orders |
| GET | `/orders/:id` 🔒 | Order with items + status history |
| POST | `/orders/:id/cancel` 🔒 | Cancel (only while `pending`) |
| GET | `/admin/stats` 👑 | Dashboard numbers |
| GET | `/admin/orders?status=` 👑 | `active`, `all`, or a status |
| PATCH | `/admin/orders/:id/status` 👑 | `{status, note?}` — validated transition |
| POST | `/admin/foods` 👑 | Create dish |
| PUT / DELETE | `/admin/foods/:id` 👑 | Update / delete dish |

Errors always look like `{"error": "message"}` with a proper HTTP status (400, 401, 403, 404, 409, 500).

`backend/api.http` contains ready-to-send examples for all of these.

### Order workflow

```
pending ──▶ confirmed ──▶ preparing ──▶ ready ──▶ out_for_delivery ──▶ delivered
   │             │                        └──(pickup)─────────────────▶ delivered
   └──▶ cancelled ◀┘
```

Invalid jumps (e.g. `pending → delivered`) are rejected by the server.

### Billing rules (`src/pricing.rs`)

* Delivery fee Rs. 100, **free above Rs. 2,500**; pickup has no fee
* GST 5% on (subtotal − discount)
* ETA = longest prep time + 2 min per 3 extra items + 20 min travel (or 5 min for pickup)

---

## 🗄️ Database schema

`users` · `categories` · `foods` · `reviews` · `favorites` · `coupons` · `orders` · `order_items` · `order_status_history` — see `backend/migrations/0001_init.sql`.

To reset all data: stop the server, delete `backend/foodexpress.db*`, and start it again (or run the VS Code task **Backend: reset database**).

---

## 🧪 Tests

```bash
cd backend  && cargo test        # pricing, coupons, workflow, JWT, password hashing
cd frontend && flutter test      # formatters & models
cd frontend && flutter analyze   # static analysis
```

---

## 🛠️ Troubleshooting

| Problem | Fix |
|---|---|
| App says *"Cannot reach the server"* | Make sure `cargo run` is running; check <http://localhost:8080/api/health> |
| Android emulator can't connect | Run `setup.ps1` (enables cleartext HTTP); the app uses `10.0.2.2` automatically |
| `linker link.exe not found` (Windows) | Install Visual Studio C++ Build Tools, then restart VS Code |
| Port 8080 already in use | Change `PORT` in `backend/.env` and run Flutter with `--dart-define=API_URL=http://localhost:<port>/api` |
| Images don't load on web | Some image hosts block browser CORS — the app shows a placeholder; works on mobile |
| `Invalid or expired token` | Log out and log in again (tokens last 7 days) |

---

## 🔮 Possible extensions

Push notifications (FCM) · real payment gateway · Google Maps address picker · rider app · WebSocket live updates instead of polling · Docker deployment with PostgreSQL.
