# PaDaro Deployment & Operations

This guide covers end-to-end provisioning, deployment, legal page regeneration, and backup/recovery operations for PaDaro v1.0.0.

## 1. Supabase Provisioning

1. Create a dedicated Supabase project for PaDaro (never reuse HULAM's project) and link the CLI (`supabase link --project-ref <project-ref>`).
2. Apply all 64 migrations in order:
   ```sh
   supabase db push
   ```
3. Set Edge Function secrets (use real values only in the secret store, never in Git):
   ```sh
   supabase secrets set \
     PAYMONGO_SECRET_KEY="<paymongo-secret>" \
     PAYMONGO_WEBHOOK_SECRET="<paymongo-webhook-secret>" \
     PAYMONGO_LIVE_MODE="true" \
     RESEND_API_KEY="<resend-api-key>" \
     RESEND_FROM_EMAIL="PaDaro <noreply@your-domain>" \
     SEND_EMAIL_HOOK_SECRET="<auth-hook-secret>" \
     CRON_SECRET="<random-hex-32>" \
     PUSH_WEBHOOK_SECRET="<random-hex-32>" \
     FIREBASE_SERVICE_ACCOUNT="$(cat /path/to/service-account.json)" \
     NVIDIA_API_KEY="<nvidia-api-key>"
   ```
4. Deploy Edge Functions (`paymongo-return`, `paymongo-webhook`, and `send-push` use `--no-verify-jwt` as configured in `supabase/config.toml`):
   ```sh
   supabase functions deploy
   ```
5. Store Vault secrets in the Supabase SQL Editor for `pg_cron` and push triggers (`padaro_cron_secret`, `padaro_functions_url`, `padaro_push_function_url`, `padaro_push_webhook_secret`). See [Backend & Database Reference](backend-and-database.md) and [Push Notifications](push-notifications.md).
6. In **Authentication → URL Configuration**, set Site URL to `https://padaro.vercel.app/` (or your production domain) and include `io.supabase.padaro://login-callback/` in Redirect URLs.

## 2. Web Deployments (Vercel)

- **Landing & Legal Site (`landing/`)**: Root directory `landing`, static output, `landing/vercel.json` clean URLs. Host URL serves Privacy Policy (`/privacy`), Terms (`/terms`), and Delete Account (`/delete-account`).
- **Admin & Moderator Portal (`admin-web/`)**: Root directory `admin-web`, build command `npm run build`, output directory `dist`. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in Vercel environment settings.

## 3. Mobile Release Build (Android)

1. Place your Firebase `google-services.json` at `mobile/android/app/google-services.json` (ignored by Git).
2. Configure `mobile/android/key.properties` (ignored by Git) pointing to your upload keystore.
3. Build the signed release APK or App Bundle from `mobile/` with your production JSON outside Git:
   ```sh
   flutter build apk --release --dart-define-from-file=/path/to/padaro-prod.json
   ```

## 4. Legal Content Updates

Legal copy is maintained in a single Dart source file: [`mobile/lib/legal/legal_content.dart`](../mobile/lib/legal/legal_content.dart). Before public launch, resolve the operator/DPO placeholders listed in [`docs/legal/README.md`](legal/README.md), then regenerate HTML and Markdown copies from `mobile/`:

```sh
dart run tool/generate_legal_pages.dart
```

## 5. Backup & Restore Drill

Before shared schema changes or major demos:
1. Export dated PostgreSQL schema and data backups outside Git (encrypted).
2. Export matching objects from `equipment-photos`, `resident-ids`, `profile-avatars`, and `return-proofs` separately.
3. Test restore into an isolated database and verify Auth sign-in, RLS boundaries, booking records, and signed Storage photo access.
