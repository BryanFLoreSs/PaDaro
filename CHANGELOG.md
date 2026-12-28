# Changelog

All notable changes to PaDaro are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-29

Initial production-ready release of the **PaDaro** heavy equipment, farm machinery, vehicle, and generator rental marketplace.

### Added

- **Flutter Mobile App (`mobile/`)**
  - Five-tab resident workspace (`Explore`, `Jobs`, `Listings`, `Activity`, `Profile`) with light and dark theme support (`resident_theme.dart`, `padaro_theme_reveal.dart`).
  - Equipment discovery with category filters (farm machinery, heavy equipment, vehicles, generators), date-range availability search, and an interactive **Nearby Equipment & Jobs Map** (`nearby_equipment_map.dart`, `pickup_map.dart`) synchronized via `padaroNearbyLocation`.
  - **Farm Jobs Marketplace** (`farm_jobs_tab.dart`, `farm_job_chat.dart`, `farm_jobs_models.dart`) for posting, browsing, and chatting about agricultural and hauling jobs.
  - **Owner Listings & Schedule** (`resident_owner_listings.dart`, `resident_listing_schedule.dart`, `listing_photos.dart`) with photo uploads, AI-assisted photo descriptions (`describe-listing-photo`), daily rental rate editing, pickup map pins, and owner-blocked dates.
  - **Handover Pass & Booking Lifecycle** (`resident_handover_pass.dart`, `resident_pickup_action_sheet.dart`, `resident_booking_chat.dart`, `return_proof_photos.dart`, `resident_borrower_rating_card.dart`) covering PayMongo GCash refundable deposits and 5% (minimum ₱10) service fees, pickup-due action sheets, return proof photos, booking chat, and renter ratings.
  - **On-App Wallet & Rewards** (`resident_wallet.dart`, `wallet_topup.dart`, `wallet_withdrawal.dart`, `resident_achievements.dart`) with PayMongo GCash wallet top-ups, GCash/Maya withdrawal requests, EXP, and Trust Points.
  - **Notifications, Push & Account Lifecycle** (`resident_notifications.dart`, `padaro_push.dart`, `resident_verification.dart`, `account_deletion.dart`, `padaro_onboarding_tour.dart`) with Firebase Cloud Messaging (FCM) push notifications, government ID upload, and self-service account deletion requests.
  - **Branding & Sample Preview**: Adaptive Android launcher icons, branded splash screen (`padaro_splash.dart`), and an offline sample preview mode (`resident_preview.dart`) when Supabase build defines are omitted.

- **Admin & Moderator Web Portal (`admin-web/`)**
  - React 19 + Vite 8 web application with role-separated routing (`resolvePortalRoute`) for System Administrators (`/admin/*`) and Moderators (`/moderator/*`).
  - **Admin Portal**: Business Overview (`BusinessOverview.jsx`), System Health (`SystemHealthView.jsx`), Notifications & Email (`NotificationsView.jsx`), Accounts & Team (`AccountsView.jsx` with `DeletionRequestsPanel.jsx` and `WithdrawalRequestsPanel.jsx`), Listings (`ListingsView.jsx`), Farm Jobs (`FarmJobsView.jsx`), and Transactions (`TransactionsView.jsx` with formula-safe CSV export).
  - **Moderator Workspace**: Listing Queue (`ListingQueueView.jsx`), ID Verification Queue (`IdQueueView.jsx` with signed-URL ID preview modal), Watchlist (`WatchlistView.jsx`), and Farm Jobs moderation.
  - Responsive mobile drawer navigation and PWA manifest/icons.

- **Public Landing & Legal Pages (`landing/`, `docs/legal/`)**
  - Public landing page (`landing/index.html`) and single-source legal document pipeline (`mobile/lib/legal/legal_content.dart` + `mobile/tool/generate_legal_pages.dart`) generating `landing/privacy.html`, `landing/terms.html`, `landing/delete-account.html`, and Markdown review copies under `docs/legal/`.

- **Supabase Backend (`supabase/`)**
  - 64 versioned PostgreSQL 17 migrations (`supabase/migrations/`) covering core marketplace schema, Auth user linking, rent-only marketplace rules, Farm Jobs, PayMongo deposits and wallet top-ups/withdrawals, notifications, email queue, push device tokens, request expiry, freed-date offers, and pickup-due reminders.
  - 10 Deno Edge Functions (`supabase/functions/`): `cleanup-deleted-account-storage`, `create-paymongo-checkout`, `create-wallet-topup-checkout`, `deliver-queued-emails`, `describe-listing-photo`, `paymongo-return`, `paymongo-webhook`, `send-notification-email`, `send-otp-resend`, and `send-push`.
  - 4 `pg_cron` scheduled jobs (`padaro-expire-stale-requests`, `padaro-expire-date-offers`, `padaro-deliver-queued-emails`, `padaro-notify-pickup-due`).

- **Documentation (`docs/`)**
  - Added comprehensive v1.0.0 documentation: `docs/architecture.md`, `docs/mobile-app.md`, `docs/admin-web.md`, `docs/backend-and-database.md`, `docs/deployment-and-operations.md`, `docs/testing-and-qa.md`, and `docs/presentation-workflow-and-voiceover.md`.

### Changed

- Aligned package versions to `1.0.0` (`mobile/pubspec.yaml` set to `1.0.0+6`, `admin-web/package.json` and `admin-web/package-lock.json` set to `1.0.0`).
- Synchronized nearby search area state across Explore, Nearby Equipment Map, and Farm Jobs Map via `padaroNearbyLocation`.
- Updated `supabase/config.toml` to disable JWT verification on `send-push` (authenticated via `PUSH_WEBHOOK_SECRET` header instead).

### Security

- Enforced least-privilege Row Level Security (RLS) across API-exposed tables, private Storage buckets (`equipment-photos`, `resident-ids`, `profile-avatars`, `return-proofs`), and database-level pessimistic locking (`btree_gist` exclusion / serialized approval RPCs) to prevent concurrent double-bookings.
- Added durable storage cleanup queue (`storage_cleanup_queue`) and `cleanup-deleted-account-storage` Edge Function to purge deleted account media from Storage.
- Hardened PayMongo webhook signature verification (`paymongo_signature.ts`) and security advisor lints (`20261211000000_security_advisor_hardening.sql`).

### Infrastructure & QA

- 5 GitHub Actions CI workflows (`.github/workflows/mobile.yml`, `admin-web.yml`, `database.yml`, `edge-functions.yml`, `qa-audit.yml`).
- Automated test suites: 36 Flutter test files (`mobile/test/`), 9 Maestro E2E flows (`.maestro/`), 4 `admin-web` unit test modules + Playwright E2E specs (`admin-web/e2e/`), 25 SQL test/bootstrap files (`supabase/tests/`), concurrent approval shell test (`concurrent_approvals.sh`), Deno `_shared` tests, and `scripts/qa-check.mjs`.
