# Hisab — Deployment and release

Status: **prepared, not executed.** The images build and run locally (`docker compose --profile app`). Nothing has
been deployed to AWS: there is no AWS account, domain or Firebase project yet. Each step below says what it needs.

## 1. Local, all in containers

```bash
cp infra/.env.example infra/.env                                  # set PROCESSING_INTERNAL_TOKEN, optionally HISAB_DEV_AUTH_SECRET
docker compose -f infra/docker-compose.yml --profile app up -d --build
curl localhost:8080/actuator/health                               # {"status":"UP"}
```

- The parser has no published port. Only the backend can reach it, on the compose network.
- To use the API from a phone on the same Wi-Fi, change the backend port mapping to `"0.0.0.0:8080:8080"`. Then
  build the app with `--dart-define=HISAB_API_BASE_URL=http://<mac-lan-ip>:8080`.

## 2. AWS target (personal scale, ~1 user)

| Piece | Service | Notes |
|---|---|---|
| Backend | ECS Fargate service, 1 task (0.5 vCPU / 1 GB) | image from ECR; `SPRING_PROFILES_ACTIVE=prod` |
| Statement parser | ECS Fargate service, 1 task (0.25 vCPU / 0.5 GB) | **no load balancer**; reachable only through ECS Service Connect / Cloud Map from the backend's security group |
| Database | RDS PostgreSQL 18, `db.t4g.micro`, storage encrypted (KMS) | not publicly accessible; SG allows 5432 from the backend SG only |
| HTTPS | Application Load Balancer + ACM certificate for your domain | HTTP → HTTPS redirect; target = backend:8080; health check `/actuator/health` |
| Secrets | AWS Secrets Manager → ECS task `secrets` | `DB_PASSWORD`, `PROCESSING_INTERNAL_TOKEN`; plain env: `DB_URL`, `DB_USERNAME`, `FIREBASE_PROJECT_ID`, `PROCESSING_URL` |
| Logs | CloudWatch Logs (awslogs driver) | backend logs are ECS JSON; retention 30 days |
| Errors | Sentry (optional) | not integrated yet. Add `sentry-spring-boot` once it supports Spring Boot 4, plus `sentry_flutter` |
| Files | **none** | statements are parsed in memory and discarded, so the blueprint's S3 bucket isn't needed. If file retention is ever added: private bucket, block public access, SSE-KMS, lifecycle expiry |

The `prod` profile has no defaults for `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `FIREBASE_PROJECT_ID`, `PROCESSING_URL`
or `PROCESSING_INTERNAL_TOKEN`. A missing one stops startup. `HISAB_DEV_AUTH_SECRET` must **not** be set in
production. If it is, the backend refuses to start.

### Steps

1. Create a Firebase project and enable Email/Password sign-in. Note the project ID.
2. Create ECR repos `hisab-backend` and `hisab-processing`, then build and push:
   `docker build -t <ecr>/hisab-backend:<sha> backend && docker push …` (same for `processing`).
3. Create the VPC with private subnets for RDS and the tasks and public subnets for the ALB. Add the security groups
   from the table.
4. Create RDS with automated backups (retention 14 days) and point-in-time recovery, and set a deletion-protection
   flag.
5. Create the secrets, task definitions and two ECS services (parser first, then backend).
6. Create the ALB, ACM certificate and DNS record (Route 53 or your registrar).
7. Smoke test: `curl https://api.<domain>/actuator/health`, then sign in from the app.

## 3. Backups and restore drill

- RDS automated snapshots plus PITR cover infrastructure loss. Every quarter, also run
  `pg_dump --format=custom` and keep the result in a separate, encrypted location.
- **Restore drill** (do it once before relying on the app, then yearly):
  1. Restore the latest snapshot to a new instance (`hisab-restore-test`).
  2. Point a local backend at it (`DB_URL=…`, `dev` profile) and check that `/api/v1/transactions` returns data.
  3. Delete the test instance. Record the date and duration in this file.

## 4. CI

`.github/workflows/ci.yml` runs backend tests (Testcontainers), parser tests and Flutter analyze and tests on every
push and PR. Dependabot (`.github/dependabot.yml`) opens weekly update PRs for Maven, pip, pub and Actions. Neither has
run yet; the repository isn't on GitHub.

## 5. Mobile release builds

**Android (sideload; Play's SMS policy blocks a store listing):**

1. Accept the SDK licences once: `flutter doctor --android-licenses`.
2. Create an upload keystore (`keytool -genkey -v -keystore ~/hisab-release.jks -alias hisab -keyalg RSA
   -keysize 2048 -validity 10000`). Keep it outside the repo; `*.jks` is git-ignored.
3. Add `mobile/android/key.properties` (git-ignored) and the release `signingConfig`.
4. Build with `flutter build apk --release --dart-define=HISAB_API_BASE_URL=https://api.<domain>`, then
   `adb install`.

**iOS:**

1. Install Xcode fully (`sudo xcodebuild -runFirstLaunch`) and CocoaPods.
2. Add `GoogleService-Info.plist`.
3. Build with `flutter build ipa`, then use TestFlight (paid Apple Developer account), or install with a free
   personal team (the app expires after 7 days).

## 6. Release checklist

- [ ] Firebase project created; Email/Password enabled; app config files added
- [ ] `HISAB_DEV_AUTH_SECRET` absent from every production setting
- [ ] RDS private, encrypted, backups on, restore drill done
- [ ] Parser service has no public route; `PROCESSING_INTERNAL_TOKEN` set on both services
- [ ] HTTPS only (ALB redirect); health check green
- [ ] CI green on `main`
- [ ] Android release APK signed and installed; SMS permission flow tested on the phone
- [ ] iOS build installed; statement import tested
