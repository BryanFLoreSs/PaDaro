# PaDaro Testing & QA

PaDaro validates changes across mobile, web, database, Edge Functions, and static site integrity.

## CI/CD Workflows

Five GitHub Actions workflows in [`.github/workflows/`](../.github/workflows/) run on pull requests and pushes to `main` and `development`:

| Workflow | Trigger Paths | Runner | Checks |
| --- | --- | --- | --- |
| `mobile.yml` | `mobile/**` | `macos-latest` (Flutter `3.47.7`) | `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test tool`, `flutter analyze`, `flutter test` |
| `admin-web.yml` | `admin-web/**` | `ubuntu-latest` (Node `22`) | `npm ci`, `npm run lint`, `npm test`, `npm run build`, Playwright Chromium `npm run test:e2e` |
| `database.yml` | `supabase/**` | `ubuntu-latest` (`postgres:17-alpine`) | `bash supabase/tests/verify_postgres.sh` (all 24 SQL test scripts + concurrent approval race test) |
| `edge-functions.yml` | `supabase/functions/**` | `ubuntu-latest` (Deno `v2.x`) | `deno check` and `deno test` on `_shared/` modules and `paymongo-return/index.ts` |
| `qa-audit.yml` | `supabase/tests/**`, `landing/**`, `.maestro/**`, `scripts/qa-check.mjs` | `ubuntu-latest` (Node `22`) | `node scripts/qa-check.mjs` (SQL test registry completeness, landing page/asset checks, Maestro YAML hygiene, QA context validation) |

## Running Tests Locally

### Repository Audit
```sh
node scripts/qa-check.mjs
```

### Mobile (`mobile/`)
36 unit and widget test files live in `mobile/test/`:
```sh
cd mobile
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

### Mobile E2E (`.maestro/`)
9 Maestro flows (`appId: com.padaro.app`) cover sample preview, login, onboarding, explore/filters, listing photo & map pin, owner listings, activity & handover, wallet & rewards, and profile/theme:
```sh
maestro test .maestro/
```

### Admin & Moderator Web (`admin-web/`)
4 unit test files (`admin-web/src/lib/*.test.mjs`) and 2 Playwright E2E specs (`admin-web/e2e/auth.spec.mjs`, `portals.spec.mjs`):
```sh
cd admin-web
npm run lint
npm test
npm run build
npm run test:e2e
```

### Edge Functions (`supabase/functions/`)
```sh
deno check supabase/functions/_shared/email_template.ts \
  supabase/functions/_shared/paymongo_signature.ts \
  supabase/functions/_shared/storage_cleanup.ts \
  supabase/functions/paymongo-return/index.ts

deno test supabase/functions/_shared/email_template.test.ts \
  supabase/functions/_shared/paymongo_signature.test.ts \
  supabase/functions/_shared/storage_cleanup.test.ts
```

### Database (`supabase/tests/`)
Run against a **disposable** PostgreSQL 17 instance (the concurrency test creates committed fixtures):
```sh
PGHOST=localhost PGPORT=5432 PGUSER=postgres PGPASSWORD=postgres PGDATABASE=postgres \
  bash supabase/tests/verify_postgres.sh
```

## Known Testing Gaps

- **Maestro E2E** is run locally against emulators/simulators or devices and is not yet executed in GitHub Actions.
- **Admin Web Playwright E2E** mocks Supabase Auth/REST responses rather than hitting a live staging project.
