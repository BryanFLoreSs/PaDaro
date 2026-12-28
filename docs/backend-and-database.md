# PaDaro Backend & Database Reference

PaDaro runs on **Supabase** (managed PostgreSQL 17, Auth, private Storage buckets, Deno Edge Functions, `pg_cron`, `pg_net`, and Vault).

## Database Migrations

[`supabase/migrations/`](../supabase/migrations/) contains **64 versioned SQL migrations** applied in filename order:

| Migration Range | Domain |
| --- | --- |
| `20261113000000` – `20261115010000` | Initial schema, Auth linking (`auth_user_id`), listing/booking participant RLS, calendar write serialization, admin RBAC, resident signup & borrowing |
| `20261118000000` – `20261126000000` | Owner transaction workflow, listing photo storage, rental rates, review status, equipment categories, `web_admin` RBAC, ID verification, PayMongo deposits & service fees, unverified Explore browsing |
| `20261203000000` – `20261208050000` | Signup email checks, account details/deletion, pickup locations & coordinates, booking chat, borrower ratings, pessimistic locking hardening, avatars, admin/moderator split & telemetry, notifications & email log, Trust Points & wallet |
| `20261209000000` – `20261212000000` | Account deletion requests, FCM push device tokens, notification email queue, request expiry, freed-date offers, `pg_cron` scheduled jobs, security advisor hardening, webhook/deletion hardening, wallet withdrawals |
| `20261222000000` – `20261227010000` | Rent-only marketplace, `service_role` grants, Farm Jobs marketplace, notification action types, durable storage cleanup queue, wallet top-ups, expanded heavy equipment categories, pickup-due notifications & action RPC |

## Storage Buckets

All four Supabase Storage buckets are **private** (`public = false`):

- `equipment-photos` — Listing photos uploaded by owners (5 MiB limit; JPEG, PNG, WebP).
- `resident-ids` — Government IDs uploaded for verification (5 MiB limit; JPEG, PNG, WebP).
- `profile-avatars` — User profile avatars.
- `return-proofs` — Equipment return proof photos.

When an account is deleted or deactivated, paths from `resident-ids` and `profile-avatars` are queued in `public.storage_cleanup_queue` for asynchronous removal by `cleanup-deleted-account-storage`.

## Edge Functions

[`supabase/functions/`](../supabase/functions/) contains 10 Edge Functions and shared modules in `_shared/` (`email_template.ts`, `paymongo_signature.ts`, `storage_cleanup.ts`):

| Function | `verify_jwt` (`config.toml`) | Purpose | Required Secrets |
| --- | --- | --- | --- |
| `create-paymongo-checkout` | `true` (default) | Creates a PayMongo GCash checkout for booking deposit + service fee | `PAYMONGO_SECRET_KEY`, optional `PAYMONGO_SUCCESS_URL`, `PAYMONGO_CANCEL_URL` |
| `create-wallet-topup-checkout` | `true` (default) | Creates a PayMongo GCash checkout for wallet top-ups | `PAYMONGO_SECRET_KEY`, optional `PAYMONGO_SUCCESS_URL`, `PAYMONGO_CANCEL_URL` |
| `paymongo-return` | `false` | Browser redirect landing page after PayMongo checkout | — |
| `paymongo-webhook` | `false` | Verifies PayMongo webhook signatures and reconciles payments | `PAYMONGO_WEBHOOK_SECRET`, optional `PAYMONGO_LIVE_MODE` |
| `send-otp-resend` | `true` (default) | Supabase Auth email hook sending 6-digit OTPs via Resend | `SEND_EMAIL_HOOK_SECRET`, `RESEND_API_KEY`, optional `RESEND_FROM_EMAIL` |
| `send-notification-email` | `true` (default) | Sends immediate notification emails via Resend | `RESEND_API_KEY`, optional `RESEND_FROM_EMAIL` |
| `deliver-queued-emails` | `true` (default; called with `CRON_SECRET`) | Drains queued notification emails in batches | `CRON_SECRET`, `RESEND_API_KEY`, optional `RESEND_FROM_EMAIL` |
| `send-push` | `false` | Dispatches FCM HTTP v1 push notifications from DB triggers | `PUSH_WEBHOOK_SECRET`, `FIREBASE_SERVICE_ACCOUNT` |
| `describe-listing-photo` | `true` (default) | Generates equipment listing photo descriptions via NVIDIA Vision | `NVIDIA_API_KEY`, optional `NVIDIA_VISION_MODEL` |
| `cleanup-deleted-account-storage` | `true` (default) | Purges queued Storage objects for deleted accounts | Uses built-in `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` |

## Scheduled Jobs (`pg_cron`) & Vault Secrets

Created automatically when `pg_cron`, `pg_net`, and Vault are available:

| Job | Schedule (UTC) | Calls |
| --- | --- | --- |
| `padaro-expire-stale-requests` | `5 16 * * *` (00:05 Manila) | `public.expire_stale_requests()` |
| `padaro-expire-date-offers` | `*/5 * * * *` | `public.expire_date_offers()` |
| `padaro-deliver-queued-emails` | `*/2 * * * *` | `public.dispatch_queued_email_delivery()` |
| `padaro-notify-pickup-due` | `0 * * * *` | `public.notify_pickup_due_bookings()` |

Required Supabase Vault secrets (set via SQL Editor, never committed):

- `padaro_cron_secret` (matches `CRON_SECRET`)
- `padaro_functions_url` (`https://<project-ref>.supabase.co`)
- `padaro_push_function_url` (`https://<project-ref>.supabase.co/functions/v1/send-push`)
- `padaro_push_webhook_secret` (matches `PUSH_WEBHOOK_SECRET`)
