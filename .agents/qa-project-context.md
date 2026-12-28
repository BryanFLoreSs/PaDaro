# QA Project Context — PaDaro

> Generated from repository evidence on 2026-12-23. Unknowns are marked explicitly rather than assumed.

## Product

- **Name:** PaDaro (`README.md`)
- **Description:** Equipment, machinery, vehicle, and tool rental marketplace launching in Bukidnon and built to scale across the Philippines (`README.md`).
- **Type:** Multi-surface application: Flutter mobile app (`mobile/`), React + Vite admin/moderator web dashboard (`admin-web/`), static marketing/legal landing site (`landing/`), and Supabase/PostgreSQL backend (`supabase/`).
- **Production / Public URL:** `https://padaro.vercel.app/` (configured in `supabase/config.toml` and `README.md`; exact separate URLs for `admin-web/` vs `landing/` and any staging URL are unknown / not evidenced in repo).
- **Critical User Journeys** (evidenced from `README.md`, `.maestro/*.yaml`, `mobile/test/`, and `supabase/tests/`):
  1. **Account Auth & ID Verification:** Sign up/sign in (password, Email OTP via Resend, or Google/Facebook OAuth), submit government ID to private `resident-ids` bucket, and await moderator approval before renting or listing (`README.md`, `.maestro/login.yaml`, `supabase/tests/admin_rbac_and_verification.sql`).
  2. **Browse, Filter & Farm Jobs Discovery:** Explore equipment listings by category, search/filters, pickup map coordinates, and farm jobs (`.maestro/explore-and-filters.yaml`, `mobile/test/farm_jobs_test.dart`).
  3. **Owner Listing & Availability Management:** Create/edit listings with photos (`equipment-photos` bucket), daily rental rate, pickup map pin, and owner-blocked dates (`.maestro/owner-listings.yaml`, `.maestro/listing-photo-and-map-pin.yaml`, `supabase/tests/owner_workflow.sql`).
  4. **Rental Request, Date Offers & Concurrent Approval:** Renter submits booking request; owner approves or declines. Database enforces overlap checks and pessimistic locking so concurrent approvals cannot double-book (`README.md`, `supabase/tests/pessimistic_locking.sql`, `supabase/tests/concurrent_approvals.sh`, `supabase/tests/request_expiry_and_offers.sql`).
  5. **Handover Pass, PayMongo Deposit & Return:** Tracks PayMongo GCash refundable deposit and 5% (min ₱10) service fee, pickup, due date, return photos, booking chat, and renter ratings (`README.md`, `.maestro/activity-and-handover.yaml`, `mobile/test/resident_handover_pass_test.dart`).
  6. **Wallet, Withdrawals & Rewards:** On-app balance, GCash/Maya withdrawals, EXP, and Trust Points (`README.md`, `.maestro/wallet-and-rewards.yaml`, `supabase/tests/wallet_withdrawals.sql`).
  7. **Admin & Moderator Web Portal:** Role-separated `/admin` and `/moderator` portals for ID verification, listing reviews, watchlist, farm jobs, transaction oversight, and formula-safe CSV exports (`README.md`, `admin-web/src/lib/admin_helpers.test.mjs`, `supabase/tests/verify_admin_moderator_revamp.sql`).
  8. **Notifications & Account Deletion:** Push notifications (Firebase Messaging), queued email delivery, and account deletion requests (`supabase/functions/`, `supabase/tests/account_deletion_requests.sql`, `supabase/tests/push_device_tokens.sql`).

## Tech Stack

PaDaro is organized as a multi-app repository (`README.md`, `AGENTS.md`):

### 1. Mobile App (`mobile/`)
- **Framework & Language:** Flutter + Dart SDK constraint `^3.13.5` (`mobile/pubspec.yaml`; Flutter `3.47.7` pinned in `.github/workflows/mobile.yml`).
- **Key Dependencies** (`mobile/pubspec.yaml` range / `mobile/pubspec.lock` resolved):
  - `supabase_flutter`: `^2.18.3` / `2.18.3`
  - `firebase_core`: `^5.2.0` / `5.2.0`
  - `firebase_messaging`: `^17.1.0` / `17.1.0`
  - `maplibre`: `^0.4.1` / `0.4.1`
  - `geolocator`: `^14.1.2` / `14.1.2`
  - `image_picker`: `^1.2.4` / `1.2.4`
  - `http`: `^1.6.0` / `1.6.0`
  - `flutter_lints`: `^6.0.0` / `6.0.0`

### 2. Admin & Moderator Dashboard (`admin-web/`)
- **Framework & Build:** React (`^19.0.0` in `admin-web/package.json`, `19.3.1` in `admin-web/package-lock.json`) + Vite (`^8.3.8` in `package.json`, `8.3.8` in `package-lock.json`).
- **Backend Client:** `@supabase/supabase-js` (`^2.0.0` in `package.json`, `2.119.0` in `package-lock.json`).
- **Hosting:** Vercel (`admin-web/vercel.json`, `README.md`).

### 3. Landing Site (`landing/`)
- **Stack:** Static HTML/CSS/SVG (`landing/index.html`, `privacy.html`, `terms.html`, `delete-account.html`).
- **Hosting:** Vercel (`landing/vercel.json`, `README.md`).

### 4. Shared Backend (`supabase/`)
- **Database & Auth:** Supabase managed PostgreSQL 17 with Row Level Security (RLS), Auth (password, Email OTP via Resend, Google/Facebook OAuth), and private Storage buckets (`equipment-photos`, `resident-ids`) (`README.md`, `supabase/config.toml`).
- **Schema & Edge Functions:** 64 versioned SQL migrations (`supabase/migrations/*.sql`) and 10 Edge Functions (`cleanup-deleted-account-storage`, `create-paymongo-checkout`, `create-wallet-topup-checkout`, `deliver-queued-emails`, `describe-listing-photo`, `paymongo-return`, `paymongo-webhook`, `send-notification-email`, `send-otp-resend`, `send-push`) plus `_shared/` (`supabase/functions/`).

## Test Stack

### Mobile (`mobile/`)
- **Unit & Widget Tests:**
  - **Framework:** `flutter_test` (SDK) (`mobile/pubspec.yaml`).
  - **Test Directory:** `mobile/test/` (35 `*_test.dart` files).
  - **Observed Execution (2026-12-23):** **Blocked locally** — `flutter` and `dart` binaries were not found on `PATH` or standard local SDK locations; `dart format`, `flutter analyze`, and `flutter test` could not run here.
- **Mobile E2E Tests:**
  - **Framework:** Maestro (executed via `maestro` MCP server; CLI not installed on `PATH`).
  - **Test Directory:** `.maestro/` (9 `.yaml` flows, `appId: com.padaro.app`: `sample-preview.yaml`, `login.yaml`, `onboarding.yaml`, `explore-and-filters.yaml`, `listing-photo-and-map-pin.yaml`, `owner-listings.yaml`, `activity-and-handover.yaml`, `wallet-and-rewards.yaml`, `profile-and-theme.yaml`).
  - **Observed Execution (2026-12-23):**
    - **Android (`192.168.1.5:36013`):** **Blocked** — `INSTALL_FAILED_USER_RESTRICTED: Install canceled by user` (enable "Install via USB" in Developer Options).
    - **iOS Simulator (`5E4238CF-6E88-4615-94A4-FDFB49D7D6BC`):**
      - **2026-12-23 (Sample Preview build):** `sample-preview.yaml` **Passed** (21/21 commands in 15s); 8 live/authenticated flows **0/8** on Sample Preview build.
      - **2026-12-26 (Live Supabase-configured build via `--dart-define-from-file`):** **8/8 live flows Passed** after updating stale selectors for the 5-tab UI (`Explore`, `Jobs`, `Listings`, `Activity`, `Profile`) and rent-only marketplace:
        - `login.yaml` (32/32, 21s)
        - `onboarding.yaml` (9/9, 22s)
        - `explore-and-filters.yaml` (18/18, 19s — note: signed-in account had no third-party listings visible on Explore, so listing-detail navigation was not exercised on live data)
        - `owner-listings.yaml` (17/17, 17s)
        - `wallet-and-rewards.yaml` (19/19, 19s)
        - `profile-and-theme.yaml` (20/20, 32s)
        - `activity-and-handover.yaml` (21/21, 19s — exercised via `Activity` → `Owner inbox` active booking `#1`)
        - `listing-photo-and-map-pin.yaml` (22/22, 36s)

### Admin Web (`admin-web/`)
- **Unit Tests:**
  - **Framework:** Node.js built-in test runner (`node --test src/**/*.test.mjs` in `admin-web/package.json`; Node `v24.19.0` locally, Node `22` in CI).
  - **Test Directory:** `admin-web/src/lib/` (4 test files: `admin_helpers.test.mjs`, `formatters.test.mjs`, `notifications.test.mjs`, `telemetry.test.mjs`).
  - **Observed Execution (2026-12-23):** **Passed** — `npm test` ran 36/36 passing tests; `npm run build` (`vite build`) transformed 85 modules and built cleanly.
- **Linting:**
  - **Tool:** ESLint (`^8.57.1` in `admin-web/package.json`, `8.57.1` in `admin-web/package-lock.json`) + `eslint-plugin-react` (`^7.37.5` / `7.37.5`), config `admin-web/.eslintrc.json` (`react/prop-types` disabled for React 19).
  - **Observed Execution (2026-12-23):** **Passed** — `npm run lint` (`eslint src --ext .js,.jsx`) exited with 0 errors and 0 warnings.
- **E2E / Integration:**
  - **Framework:** Playwright (`@playwright/test` `1.66.1` in `admin-web/package-lock.json`), config `admin-web/playwright.config.mjs`.
  - **Test Directory:** `admin-web/e2e/` (`auth.spec.mjs` and `portals.spec.mjs` — 8 Chromium tests covering login/reset validation, Admin Portal navigation, `web_admin` RBAC redirect, and unauthorized denial with mocked Supabase APIs).

### Landing (`landing/`)
- **Static Integrity Gate:** Covered by `scripts/qa-check.mjs` (verifies required pages, `<title>` / `<meta name="viewport">`, and local `assets/` references).
- **Browser Tests:** None selected yet.

### Backend / Database (`supabase/`)
- **SQL & Concurrency Tests:**
  - **Framework:** `psql` + Bash harness (`supabase/tests/verify_postgres.sh`, `supabase/tests/concurrent_approvals.sh`).
  - **Test Directory:** `supabase/tests/` (25 `.sql` files: 1 bootstrap + 24 test files, all registered in `supabase/tests/verify_postgres.sh`, plus 2 `.sh` scripts).
  - **Observed Execution (2026-12-23):** **Blocked locally** — `psql` is available (`/opt/homebrew/opt/libpq/bin/psql`) and Docker CLI is installed, but connecting to `/var/run/docker.sock` failed with `permission denied` inside this environment, so an ephemeral `postgres:17-alpine` container could not be started (`bash -n supabase/tests/verify_postgres.sh` passed).
- **Edge Functions (`supabase/functions/`):**
  - **Framework:** Deno built-in `Deno.test` (`supabase/functions/_shared/email_template.test.ts`, `supabase/functions/_shared/paymongo_signature.test.ts`, `supabase/functions/_shared/storage_cleanup.test.ts`).
  - **Observed Execution (2026-12-27):** **Passed** — `deno check` + `deno test` passed all 11 `_shared` tests.

## CI/CD

GitHub Actions workflows in `.github/workflows/` trigger on `pull_request` and `push` to `main` and `development` with path filters (`permissions: contents: read`):

1. **`.github/workflows/mobile.yml` (`Flutter checks`):**
   - **Paths:** `mobile/**`, `.github/workflows/mobile.yml`
   - **Runner:** `macos-latest`, installs Flutter `3.47.7`
   - **Steps:** `flutter pub get` → `dart format --output=none --set-exit-if-changed lib test tool` → `flutter analyze` → `flutter test`
2. **`.github/workflows/admin-web.yml` (`Admin web checks`):**
   - **Paths:** `admin-web/**`, `.github/workflows/admin-web.yml`
   - **Runner:** `ubuntu-latest`, Node `22`
   - **Steps:** `npm ci` → `npm run lint` → `npm test --if-present` → `npm run build` → `npx playwright install --with-deps chromium` → `npm run test:e2e` (uploads `admin-web/playwright-report/` on failure)
3. **`.github/workflows/database.yml` (`Database checks`):**
   - **Paths:** `supabase/**`, `.github/workflows/database.yml`
   - **Runner:** `ubuntu-latest` with `postgres:17-alpine` service
   - **Steps:** `bash supabase/tests/verify_postgres.sh`
4. **`.github/workflows/edge-functions.yml` (`Edge Function checks`):**
   - **Paths:** `supabase/functions/**`, `.github/workflows/edge-functions.yml`
   - **Runner:** `ubuntu-latest`, Deno `v2.x`
   - **Steps:** `deno check` + `deno test` on `email_template`, `paymongo_signature`, `storage_cleanup`, and `deno check` on `paymongo-return/index.ts`
5. **`.github/workflows/qa-audit.yml` (`QA audit checks`):**
   - **Paths:** `supabase/tests/**`, `landing/**`, `.maestro/**`, `.agents/qa-project-context.md`, `scripts/qa-check.mjs`, `.github/workflows/qa-audit.yml`
   - **Runner:** `ubuntu-latest`, Node `22`
   - **Steps:** `node scripts/qa-check.mjs` (SQL test registry completeness, `landing/` pages & assets, `.maestro/*.yaml` hygiene, QA context completeness)
6. **Remaining CI Gaps:**
   - Maestro flows (`.maestro/`) are not executed on an emulator in CI.
   - `admin-web` Playwright E2E runs against mocked Supabase APIs rather than a live staging backend.

## Environments

- **Local Development:**
  - Mobile: Flutter app with **Enter sample preview** mode for offline catalog/editor testing without Supabase credentials (`README.md`).
  - Admin Web: `npm run dev` (Vite) with `admin-web/.env` (`.env.example` present).
  - Database: Local PostgreSQL (`database/001_initial_schema.sql` draft or `supabase/migrations/*.sql` against disposable DB).
- **CI:** Ephemeral `postgres:17-alpine` container for `database.yml`; `macos-latest` for Flutter; `ubuntu-latest` for `admin-web`.
- **Production / Staging:**
  - `https://padaro.vercel.app/` configured as `site_url` and PayMongo/auth redirect base (`supabase/config.toml`, `README.md`).
  - Managed Supabase project (`project_id = "padaro"` in `supabase/config.toml`) and Vercel deployments (`admin-web/vercel.json`, `landing/vercel.json`).
  - Staging environment existence, separate staging URLs, and staging-vs-production parity details are **unknown / not evidenced in repository**.

## Quality Goals

- **Agreed Numeric Targets:** **Unknown / not defined in repository.** No coverage threshold, flake-rate SLA, or suite-duration budget was found in `AGENTS.md`, `README.md`, or CI workflows.
- **Proposed Baseline (for team confirmation, assuming early-stage product):**
  - 100% pass rate on CI gates (`flutter analyze`, `flutter test`, `admin-web` unit/build, `verify_postgres.sh` including `farm_jobs.sql`).
  - Flakiness `<2%` and unit/DB suites `<5 min` in CI.

## Risk Areas

Incident history and production telemetry are unavailable in the repository, so **Risk Levels below are proposed assessments** based on `AGENTS.md`, `README.md`, and `supabase/tests/`:

| Area | Risk Level | Business Impact | Notes |
| --- | --- | --- | --- |
| Concurrent booking approvals & date overlaps | Critical (Proposed) | Double-booked equipment, disputes, lost trust | Explicitly called out in `AGENTS.md` and `README.md`; covered by `pessimistic_locking.sql` and `concurrent_approvals.sh` |
| PayMongo GCash deposit, webhooks & wallet withdrawals | Critical (Proposed) | Financial loss, stuck deposits, payout failures | Edge Functions `create-paymongo-checkout`, `paymongo-webhook`, and `wallet_withdrawals.sql` |
| RLS policies & Admin/Moderator RBAC | Critical (Proposed) | Unauthorized data access or privilege escalation | `AGENTS.md` requires testing allowed & denied access; `admin_rbac_and_verification.sql`, `security_advisor_hardening.sql` |
| ID verification & account deletion | Important (Proposed) | Compliance/privacy risk, blocked onboarding | Private `resident-ids` bucket, `account_deletion_requests.sql` |
| Farm Jobs feature (`farm_jobs`) | Important (Proposed) | Silent SQL/RLS regressions | Covered by `supabase/tests/farm_jobs.sql` (now registered in `verify_postgres.sh`) and `admin_helpers.test.mjs` |
| Admin Web UI & workflows | Monitor (Proposed) | Broken moderation/admin operations | `admin-web/src/lib/` helpers, formatters, notifications, and telemetry are unit-tested; auth and portal RBAC flows are covered by Playwright E2E (`admin-web/e2e/`) |
| Push notifications & email delivery | Monitor (Proposed) | Missed booking updates or OTP failures | Relies on external Firebase/Resend (`send-push`, `send-otp-resend`, `deliver-queued-emails`) |

## Team

- **QA Headcount:** Unknown (not evidenced in repository).
- **Dev:QA Ratio:** Unknown (not evidenced in repository).
- **Methodology:** Unknown; `AGENTS.md` specifies GitHub issues, `development` branch as implementation base, and group review/approval before commits/pushes.

## Conventions

- **Branching & PRs:** Use `development` as the base branch for implementation work; link the assigned GitHub issue (`AGENTS.md`). CI runs on `pull_request` and `push` to `main` and `development`.
- **Test File Naming & Placement:**
  - Mobile unit/widget: `mobile/test/*_test.dart` (separate `test/` directory).
  - Mobile E2E: `.maestro/*.yaml` (separate `.maestro/` directory).
  - Admin Web unit: `admin-web/src/**/*.test.mjs` (co-located with `src/lib/`).
  - Database: `supabase/tests/*.sql` and `*.sh` (separate `supabase/tests/` directory, orchestrated by `verify_postgres.sh`).
- **Formatting & Static Analysis:**
  - Mobile: `dart format --output=none --set-exit-if-changed lib test tool` and `flutter analyze` (`mobile.yml`, `AGENTS.md`).
  - Admin Web: `admin-web/.eslintrc.json` (`eslint:recommended`, `plugin:react/recommended`) wired via `npm run lint`.
- **Selectors & Test Data:**
  - Mobile E2E (Maestro): Uses text/accessibility labels and `maestro_audit_a11y_ux_test.dart` for accessibility/UX checks.
  - Admin Web E2E: Playwright role/label/ID selectors in `admin-web/e2e/*.spec.mjs` against mocked Supabase REST/Auth routes.
  - Test Data: `AGENTS.md` mandates sample data only for development/recovery tests and keeping secrets/backups out of Git.
