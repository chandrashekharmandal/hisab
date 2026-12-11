# Hisab backend

Spring Boot 4.1.2 modular monolith (Java 21 target), PostgreSQL 18, Flyway, Firebase ID-token auth.

## Prerequisites

- JDK 21 or newer (`JAVA_HOME` set). Maven is not needed; use `./mvnw`.
- Docker (for Postgres and for Testcontainers in tests).

## Run locally

```bash
cp infra/.env.example infra/.env            # once; edit FIREBASE_PROJECT_ID when the Firebase project exists
docker compose -f infra/docker-compose.yml up -d --wait
cd backend
./mvnw spring-boot:run -Dspring-boot.run.profiles=dev
```

- `GET http://localhost:8080/actuator/health` → `{"status":"UP"}` (public)
- Everything under `/api/v1` needs `Authorization: Bearer <Firebase ID token>` issued for `FIREBASE_PROJECT_ID`.

The `dev` profile defaults to DB password `hisab_dev` and project ID `hisab-local`, and logs in plain text. Without a
profile, `FIREBASE_PROJECT_ID`, `DB_URL`, `DB_USERNAME` and `DB_PASSWORD` must come from the environment, and logs are
ECS JSON.

## Test

```bash
./mvnw test
```

Integration tests start their own `postgres:18-alpine` container via Testcontainers. Auth tests sign Firebase-shaped
JWTs with a throwaway RSA key (`support/TestJwts`). The validator rules (issuer, audience, expiry, subject) are the
same object production uses (`FirebaseJwtValidators`). Only the key source differs.

## Layout

```
com.hisab
├── common/config     SecurityConfig (JWT resource server), FirebaseProperties
├── common/security   FirebaseJwtValidators
├── common/web        GlobalExceptionHandler (ProblemDetail), RequestIdFilter, NotFoundException, @ValidTimeZone
├── user              /auth/sync, /users/me, CurrentUser resolver, UserRegisteredEvent
├── account           financial accounts and credit card details
├── category          per-user categories, defaults seeded on registration
├── merchant          merchant normalisation and rules (seeded), "remember for merchant"
└── transaction       transactions, filters/pagination, links (transfer, card payment, refund)
resources/db/migration  Flyway SQL (V1__users.sql, V2__core_finance.sql)
```

## Endpoints

| Method | Path | Result |
|---|---|---|
| POST | `/api/v1/auth/sync` | `201` first time (user created from token `sub`/`email`/`name`), `200` afterwards |
| GET | `/api/v1/users/me` | profile, or `404` if not synced yet |
| PATCH | `/api/v1/users/me` | `displayName`, `timezone` (IANA region IDs only) |
| DELETE | `/api/v1/users/me` | `204`; deletes the user and all their data (FK cascade) |
| | `/api/v1/accounts…` | list, create, get, patch, archive, `PUT …/credit-card-details` |
| | `/api/v1/categories…` | list, create, patch, delete |
| | `/api/v1/transactions…` | list (filters), create, get, patch, delete, `categorize`, `exclude`, `link`, unlink |

Full contract: [docs/api-design.md](../docs/api-design.md). Controllers take a `CurrentUser` parameter, which resolves
the registered user from the token (`404` if `/auth/sync` was never called).
