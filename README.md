# Hisab

A personal expense tracker for India, on Android and iOS. Bank, UPI and credit card transactions are captured
automatically from SMS on Android, and by statement import or manual entry on both platforms. A Spring Boot +
PostgreSQL backend is the single source of truth.

**Status (2026-11-08): all phases built; device, Firebase and AWS steps pending.** Backend 122 tests, parser 94, app 92,
all passing. See [docs/phase-checklist.md](docs/phase-checklist.md) for exactly what is verified and what is not.

Run locally: [backend/README.md](backend/README.md) · [processing/README.md](processing/README.md) ·
[mobile/README.md](mobile/README.md) · [docs/deployment.md](docs/deployment.md)

## Stack

| Part | Technology |
|---|---|
| Mobile | Flutter, Riverpod, GoRouter, Dio, Drift (SQLite), Firebase Auth, fl_chart |
| Android SMS | Kotlin capture + Dart parsers, WorkManager-driven sync |
| Backend | Java 21+, Spring Boot, Spring Security (Firebase JWT), Spring Data JPA, Flyway |
| Database | PostgreSQL |
| Statement parsing | Python FastAPI service (PDF / CSV / XLSX), called synchronously by the backend |
| Infra | Docker Compose locally; AWS (RDS, private S3, Secrets Manager), GitHub Actions, Sentry |

## Documentation

- [Architecture](docs/architecture.md): components, SMS pipeline, financial rules, dedupe, security
- [Database design](docs/database-design.md): schema, constraints, migration plan
- [API design](docs/api-design.md): `/api/v1` endpoints and conventions
- [Implementation plan](docs/implementation-plan.md): phases 0–10, prerequisites, risks
- [Phase checklist](docs/phase-checklist.md): acceptance criteria and progress

## Repository layout (target)

```
backend/      Spring Boot modular monolith
mobile/       Flutter app (+ Kotlin SMS module under android/)
processing/   Python statement parser service
infra/        docker-compose and env templates
docs/
```

The Expo/React Native prototype at the repo root is retired in Phase 3. Its SMS samples and default categories carry
over. See [implementation plan](docs/implementation-plan.md#existing-expo-prototype).
