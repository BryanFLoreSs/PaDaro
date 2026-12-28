# PaDaro Architecture

PaDaro is a multi-surface rental marketplace for farm machinery, heavy equipment, vehicles, and generators, launching in Bukidnon and built to scale across the Philippines.

## System Overview

```mermaid
flowchart LR
  Mobile["Flutter Mobile App (mobile/)"] -->|HTTPS / Auth / RPC / Storage| Supabase["Supabase (PostgreSQL 17, Auth, Storage, pg_cron)"]
  AdminWeb["Admin & Moderator Portal (admin-web/)"] -->|HTTPS / Auth / RPC / Storage| Supabase
  Landing["Landing & Legal Site (landing/)"] -->|Static Hosting| Vercel["Vercel"]
  AdminWeb -->|Static Hosting| Vercel

  Supabase -->|Edge Functions| PayMongo["PayMongo (GCash Checkout & Webhooks)"]
  Supabase -->|Edge Functions| Resend["Resend (OTP & Queued Emails)"]
  Supabase -->|Edge Functions| FCM["Firebase Cloud Messaging (Push)"]
  Supabase -->|Edge Functions| NVIDIA["NVIDIA Vision API (Photo Descriptions)"]
```

## Monorepo Structure

| Path | Purpose | Stack |
| --- | --- | --- |
| [`mobile/`](../mobile/README.md) | Resident mobile app (Android & iOS) | Flutter, Dart `^3.13.5`, `supabase_flutter`, `maplibre`, `firebase_messaging` |
| [`admin-web/`](../admin-web/README.md) | Staff Admin & Moderator web dashboard | React 19, Vite 8, `@supabase/supabase-js` |
| [`landing/`](../landing/index.html) | Public landing, Privacy Policy, Terms, and Delete Account pages | Static HTML/CSS/SVG, Vercel |
| [`supabase/`](../supabase/README.md) | Database migrations, Edge Functions, and SQL test suite | PostgreSQL 17, Deno Edge Functions, `pg_cron`, `pg_net`, Vault |
| [`docs/`](./) | Architecture, app, backend, operations, QA, and legal documentation | Markdown, Mermaid |
| [`.maestro/`](../.maestro/) | Mobile end-to-end UI flows | Maestro YAML (`com.padaro.app`) |
| [`scripts/`](../scripts/qa-check.mjs) | Repository integrity and QA audit checks | Node.js |

## Roles and Access Control

Authorization is enforced in PostgreSQL via Row Level Security (RLS) policies and `SECURITY DEFINER` RPCs—UI checks in `mobile/` and `admin-web/` only control navigation.

| Role (`account_role`) | Primary Surface | Capabilities |
| --- | --- | --- |
| `resident` | Flutter Mobile App | Browse listings and farm jobs freely; after moderator ID approval, create listings, submit rental requests, manage Handover Passes, post/apply to Farm Jobs, and use wallet top-ups/withdrawals. |
| `web_admin` (Moderator) | `admin-web` (`/moderator/*`) | Review government ID submissions (`IdQueueView`), approve/reject equipment listings (`ListingQueueView`), monitor flagged accounts (`WatchlistView`), and moderate Farm Jobs (`FarmJobsView`). |
| `administrator` (System Admin) | `admin-web` (`/admin/*` & `/moderator/*`) | Full operational oversight: Business Overview, System Health, Notifications & Email, Accounts & Team (including account deletions and wallet withdrawals), Listings, Farm Jobs, and Transactions with CSV export. |

## Core Backend Invariants

1. **No Concurrent Double-Bookings**: Owner approval runs inside a database transaction with pessimistic row locking and date-range overlap checks against active bookings and owner-blocked dates (both start and end dates inclusive). Verified by `supabase/tests/pessimistic_locking.sql` and `supabase/tests/concurrent_approvals.sh`.
2. **Private Media Storage**: `equipment-photos`, `resident-ids`, `profile-avatars`, and `return-proofs` are private Supabase Storage buckets accessed via signed URLs or RLS-scoped policies.
3. **Durable Storage Cleanup**: Account deletion/deactivation enqueues media paths in `public.storage_cleanup_queue`, which the `cleanup-deleted-account-storage` Edge Function removes from Storage.
4. **Payment & Ledger Integrity**: PayMongo GCash checkouts (`create-paymongo-checkout`, `create-wallet-topup-checkout`) are reconciled via signature-verified webhooks (`paymongo-webhook`).

## Related Documentation

- [Mobile App Guide](mobile-app.md)
- [Admin & Moderator Web Guide](admin-web.md)
- [Backend & Database Reference](backend-and-database.md)
- [Deployment & Operations](deployment-and-operations.md)
- [Testing & QA](testing-and-qa.md)
