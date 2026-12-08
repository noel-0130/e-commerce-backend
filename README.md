# E-Commerce Backend (Ruby on Rails API)

A RESTful JSON API for the E-Commerce application. It provides email/password and Google authentication with email verification, a product catalog, a cart (with a cart-token flow), checkout with stock handling, and per-user order history.

## Tech Stack

- Ruby 3.4.13, Ruby on Rails 8.1 (API-only)
- PostgreSQL
- Session authentication with a database-backed session store (`activerecord-session_store`)
- BCrypt password hashing
- Google Sign-In via OIDC (`googleauth`)
- ActionMailer with a custom Gmail API delivery method
- Rack CORS (with credentials)
- Testing: RSpec (`rspec-rails`, `factory_bot_rails`) and Minitest
- Tooling: `dotenv-rails`, `brakeman`, `bundler-audit`, `rubocop-rails-omakase`, Kamal, Thruster

## Features

- User registration and login (email + password, Google OAuth)
- Email verification via tokenized link
- Product catalog CRUD
- Shopping cart and cart items
- Checkout with stock validation and deduction
- Per-user order history

> Note: There is no category, brand, or admin functionality in this codebase.

## Data Models

- `User` — has one `Cart`, has many `Order`s; email/password or Google identity
- `Cart` — belongs to `User`, has many `CartItem`s, carries a unique `token`
- `CartItem` — belongs to `Cart` and `Product`
- `Product` — has many `CartItem`s
- `Order` — belongs to `User` (optional), has many `OrderItem`s
- `OrderItem` — belongs to `Order` and `Product`
- `SeedRun` — tracks idempotent seed runs

## Requirements

- Ruby 3.4.13
- PostgreSQL (running locally or reachable via `DATABASE_URL`)
- Bundler

## Installation & Setup

### 1. Clone the repo

```bash
git clone https://github.com/noel-0130/e-commerce-backend.git
cd e-commerce-backend
```

### 2. Install dependencies

Gems are not vendored in Git; install them locally:

```bash
bundle install
```

### 3. Configure environment variables

Copy the example file for your environment and fill in the values (see [Environment Variables](#environment-variables)):

```bash
cp .env.example .env.development
```

### 4. Set up the database

```bash
bin/rails db:prepare
bin/rails db:seed
```

Or run the setup script (installs deps, prepares the DB, and starts the server):

```bash
bin/setup
```

### 5. Run the server

```bash
bin/rails server -b 0.0.0.0 -p 3000
```

The API is available at `http://localhost:3000`.

### Docker

A production-oriented `Dockerfile` is included (multi-stage build, `EXPOSE 80`, started via `./bin/thrust ./bin/rails server`). Container-based local development is not covered here.

## Environment Variables

Environment variables are loaded by `dotenv-rails` from `.env`, `.env.development`, and `.env.production` (all gitignored).

| Variable | Required | Description |
| --- | --- | --- |
| `DATABASE_URL` | Yes | PostgreSQL connection URL. Used by development, test, and production (`config/database.yml`). |
| `RAILS_MAX_THREADS` | No | DB connection pool / thread count (defaults to 5). |
| `SECRET_KEY_BASE` | Yes | Rails secret key base. |
| `GOOGLE_CLIENT_ID` | Yes | Google OAuth client ID. Also used as the OIDC audience when verifying Google sign-in tokens. |
| `GOOGLE_CLIENT_SECRET` | Yes | Google OAuth client secret, used by the Gmail API mailer. |
| `GOOGLE_REFRESH_TOKEN` | Yes | Google OAuth refresh token, used by the Gmail API mailer. |
| `GMAIL_SENDER` | Yes | From address for verification emails (defaults to `no-reply@example.com`). |
| `API_URL` | Yes | Public base URL of this API, used to build the email verification link. |
| `FRONTEND_URL` | Yes | Frontend base URL, used for email-verification redirects. |
| `ALLOWED_ORIGINS` | Yes | Comma-separated CORS origins (defaults to `http://localhost:5173`). Credentials are enabled. |
| `SENTRY_DSN` | No | Sentry DSN for error monitoring. Monitoring is disabled when unset. |
| `SENTRY_ENVIRONMENT` | No | Sentry environment label (defaults to `Rails.env`). |
| `SENTRY_RELEASE` | No | Sentry release name (defaults to the git SHA). |

Development/production use the `:gmail_api` mailer delivery method, so the Google credentials and `GMAIL_SENDER` must be configured for verification emails to send. The test environment uses the `:test` delivery method.

Sentry error monitoring is enabled in development, production, and staging when `SENTRY_DSN` is set. Performance sampling runs at `0.1` in production and `1.0` elsewhere. When deploying with Docker/Kamal, set `SENTRY_DSN` and `SENTRY_ENVIRONMENT=production` in the deploy environment — `.env` files are not loaded in production.

## Database Setup

- PostgreSQL is required. Point `DATABASE_URL` at your database.
- Create/migrate/seed:

```bash
bin/rails db:prepare
bin/rails db:seed
```

- Seeds upsert products and preserve users; runs are tracked in `seed_runs` for idempotency. To reset and reseed while preserving records, use `bin/rails db:seed:replant`.

### Test database caveat

In `config/database.yml`, the `test` environment uses the same `ENV["DATABASE_URL"]` as development. If you run tests without overriding `DATABASE_URL`, they will use your development database. Always point tests at a separate test database, for example:

```bash
export DATABASE_URL=postgresql://user:password@localhost:5432/ecommerce_test
bin/rails db:test:prepare
```

## Authentication

Authentication is **session-based** using a database-backed session store:

- Cookie name: `_noelshop_session` (`config/initializers/session_store.rb`).
- Cookie flags: `httponly`, `same_site: :lax` in development and `same_site: :none` + `secure` in production (production requires HTTPS).
- Sessions are stored in the `sessions` table via `active_record_store`.
- CORS allows credentials, so the frontend must send cookies (e.g. `fetch(..., { credentials: "include" })`).

Rules enforced by the code:

- Passwords must be at least 8 characters.
- Email/password login requires a verified email; otherwise the API returns `403` with `code: "email_not_verified"`.
- Google sign-in expects a Google ID token in the `credential` parameter; unverified Google emails and email conflicts are rejected.
- Email verification: registration sends an email whose link points to `GET /api/v1/auth/verify_email?token=...`. That endpoint redirects to `#{FRONTEND_URL}/email-verified` or `#{FRONTEND_URL}/verify-failed`.
- `resend_verification` is rate-limited to 3 requests per hour.

Access by area:

- Products: public (no authentication).
- Creating a cart and listing/viewing orders: requires a session.
- Cart show, cart item operations, and checkout: require the `X-Cart-Token` header (the token returned when the cart is created).

## API Reference

- Base URL: `http://localhost:3000`
- Format: JSON
- Session-authenticated requests rely on the session cookie being sent.
- Cart operations require the `X-Cart-Token` header.

### Health

| Method | Path | Auth | Notes |
| --- | --- | --- | --- |
| GET | `/up` | None | Rails health check. |

### Auth (`/api/v1/auth`)

| Method | Path | Auth | Body / Query | Notes |
| --- | --- | --- | --- | --- |
| POST | `/api/v1/auth/register` | None | `name`, `email`, `password` | Returns `201`; sends a verification email. |
| POST | `/api/v1/auth/login` | None | `email`, `password` | Sets the session; `403` (`email_not_verified`) until the email is verified. |
| POST | `/api/v1/auth/google` | None | `credential` | Verifies the Google ID token and sets the session. |
| GET | `/api/v1/auth/me` | Session | — | Returns the current user or `401`. |
| DELETE | `/api/v1/auth/logout` | Session | — | Clears the session. |
| GET | `/api/v1/auth/verify_email` | None | `token` (query) | Redirects to the frontend success/failure page. |
| POST | `/api/v1/auth/resend_verification` | None | `email` | Always returns `200`; rate-limited to 3/hour. |

### Products (`/api/products`)

Public endpoints.

| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| GET | `/api/products` | — | Array of products. |
| GET | `/api/products/:id` | — | Single product. |
| POST | `/api/products` | `product`: `name`, `description`, `price`, `stock`, `image_url` | `201` on success; validation failures return `{ "errors": [...] }`. |
| PATCH / PUT | `/api/products/:id` | `product`: same fields | `200` on success. |
| DELETE | `/api/products/:id` | — | `204 No Content`. |

### Carts (`/api/carts`)

| Method | Path | Auth | Notes |
| --- | --- | --- | --- |
| POST | `/api/carts` | Session | Returns `201` with `{ id, token }`. Reuses the user's existing cart if present. |
| GET | `/api/carts/:id` | `X-Cart-Token` | Returns `{ id, items: [...], total }`. |

### Cart Items (`/api/carts/:cart_id/cart_items`)

All require the `X-Cart-Token` header.

| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| POST | `/api/carts/:cart_id/cart_items` | `cart_item`: `product_id`, `quantity` | `201`; adds quantity, or increments an existing item. |
| PATCH / PUT | `/api/carts/:cart_id/cart_items/:id` | `action_type`: `increase` or `decrease`; **or** `cart_item`: `quantity` (and other permitted fields) | `200`; returns `422` for invalid action/quantity. |
| DELETE | `/api/carts/:cart_id/cart_items/:id` | — | `204 No Content`. |

### Checkout (`/api/carts/:cart_id/checkout`)

| Method | Path | Auth | Body | Notes |
| --- | --- | --- | --- | --- |
| POST | `/api/carts/:cart_id/checkout` | `X-Cart-Token` | `customer_name`, `customer_email`, `shipping_address` | `201` with `{ message, order_id, total_amount, status }`. |

Checkout errors:

- Empty cart → `422` with `{ "error": "Cart is empty" }`.
- Insufficient stock → `422` with `{ "error": "Insufficient stock for <product>" }`.
- Validation failure → `422` with `{ "errors": [...] }`.
- Cart not found → `404` with `{ "error": "Cart or product not found" }`.

Stock is validated and decremented inside a transaction, and the cart is cleared on success.

### Orders (`/api/orders`)

All require a session; results are scoped to the current user.

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/api/orders` | Array of the user's orders, newest first. |
| GET | `/api/orders/:id` | A single order, or `404` if not owned by the user. |

Each serialized order includes `id`, `order_number` (`ORD-<id>`), customer fields, `total_amount`, `status`, `created_at`, and `items` (with `product_id`, `name`, `price`, `quantity`, `subtotal`).

## Request / Response Examples

### Register

```bash
curl -X POST http://localhost:3000/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"name":"Juan Dela Cruz","email":"juan@example.com","password":"password123"}'
```

```json
{ "message": "Check your email to verify your account" }
```

### Login

```bash
curl -X POST http://localhost:3000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"juan@example.com","password":"password123"}' \
  -c cookies.txt
```

```json
{
  "message": "Login successful",
  "user": { "id": 1, "email": "juan@example.com", "name": "Juan Dela Cruz" }
}
```

### Current user

```bash
curl http://localhost:3000/api/v1/auth/me -b cookies.txt
```

```json
{
  "user": {
    "id": 1,
    "email": "juan@example.com",
    "name": "Juan Dela Cruz",
    "email_verified_at": "2026-01-01T00:00:00.000Z"
  }
}
```

### List products

```bash
curl http://localhost:3000/api/products
```

```json
[
  {
    "id": 1,
    "name": "Mechanical Keyboard",
    "description": "Gaming Keyboard",
    "price": "1500.0",
    "stock": 10,
    "created_at": "2026-01-01T00:00:00.000Z",
    "updated_at": "2026-01-01T00:00:00.000Z",
    "image_url": null
  }
]
```

### Create a product

```bash
curl -X POST http://localhost:3000/api/products \
  -H "Content-Type: application/json" \
  -d '{"product":{"name":"Mechanical Keyboard","description":"Gaming Keyboard","price":1500.0,"stock":10,"image_url":null}}'
```

### Create a cart (session required)

```bash
curl -X POST http://localhost:3000/api/carts -b cookies.txt
```

```json
{ "id": 1, "token": "a1b2c3..." }
```

### View a cart (cart token required)

```bash
curl http://localhost:3000/api/carts/1 -H "X-Cart-Token: a1b2c3..."
```

```json
{
  "id": 1,
  "items": [
    {
      "cart_item_id": 1,
      "product_id": 1,
      "name": "Mechanical Keyboard",
      "price": "1500.0",
      "stock": 10,
      "quantity": 2,
      "image_url": null,
      "subtotal": "3000.0"
    }
  ],
  "total": "3000.0"
}
```

### Add to cart

```bash
curl -X POST http://localhost:3000/api/carts/1/cart_items \
  -H "Content-Type: application/json" \
  -H "X-Cart-Token: a1b2c3..." \
  -d '{"cart_item":{"product_id":1,"quantity":2}}'
```

### Update cart item quantity

```bash
curl -X PATCH http://localhost:3000/api/carts/1/cart_items/1 \
  -H "Content-Type: application/json" \
  -H "X-Cart-Token: a1b2c3..." \
  -d '{"action_type":"increase"}'
```

### Checkout

```bash
curl -X POST http://localhost:3000/api/carts/1/checkout \
  -H "Content-Type: application/json" \
  -H "X-Cart-Token: a1b2c3..." \
  -d '{"customer_name":"Juan Dela Cruz","customer_email":"juan@example.com","shipping_address":"Ormoc City, Leyte"}'
```

```json
{
  "message": "Checkout successful",
  "order_id": 1,
  "total_amount": "3000.0",
  "status": "pending"
}
```

### List orders (session required)

```bash
curl http://localhost:3000/api/orders -b cookies.txt
```

## Running Tests

The project has both an RSpec suite (`spec/`) and a Minitest suite (`test/`).

### RSpec

```bash
export DATABASE_URL=postgresql://user:password@localhost:5432/ecommerce_test
RAILS_ENV=test bin/rails db:test:prepare
bundle exec rspec
```

Run a single file or example:

```bash
bundle exec rspec spec/models/order_spec.rb
bundle exec rspec spec/models/order_spec.rb:5
```

RSpec loads `spec_helper`/`rails_helper` from `.rspec`, infers spec type from file location, and includes FactoryBot syntax (factories live in `spec/factories/`).

### Minitest

```bash
bin/rails test
```

### Continuous Integration

`.github/workflows/ci.yml` runs RuboCop, Brakeman, bundler-audit, Minitest (`bin/rails test`), and RSpec (`bundle exec rspec`) against a PostgreSQL service, after `bin/rails db:test:prepare`.

## Links

- Frontend: [https://github.com/noel-0130/e-commerce-frontend](https://github.com/noel-0130/e-commerce-frontend)
- Live Site: [https://noel-llosa.vercel.app/](https://noel-llosa.vercel.app/)
