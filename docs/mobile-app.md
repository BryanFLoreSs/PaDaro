# PaDaro Mobile App Guide

The PaDaro mobile app (`mobile/`) is built with Flutter and Dart (`^3.13.5`, CI pinned to Flutter `3.47.7`). It targets Android (`com.padaro.app`) and iOS.

## Entry Point & Modes

[`mobile/lib/main.dart`](../mobile/lib/main.dart) inspects compile-time `--dart-define` / `--dart-define-from-file` values:

- **Live Supabase Mode**: When `SUPABASE_URL` (HTTPS) and `SUPABASE_PUBLISHABLE_KEY` (`sb_publishable_...`) are provided, initializes `Supabase`, `AppTelemetry`, and `PadaroPush`, then routes to `AuthScreen` (`resident_auth.dart`).
- **Sample Preview Mode**: When Supabase defines are omitted, launches `ResidentSignIn` (`resident_sign_in.dart`) with **Enter sample preview** (`resident_preview.dart`) using local sample data (`sample_catalog.dart`) so UI flows can be inspected offline.

## Navigation & Feature Modules

Signed-in residents navigate a five-tab floating bar (`padaro_floating_nav_bar.dart`):

| Tab | Primary Files | Responsibilities |
| --- | --- | --- |
| **Explore** | `resident_borrowing.dart`, `nearby_equipment_map.dart`, `pickup_map.dart` | Browse verified equipment by category, filter by date range and search area, view pickup pins on MapLibre, and submit rental requests. |
| **Jobs** | `farm_jobs_tab.dart`, `farm_jobs_models.dart`, `farm_job_chat.dart` | Post, browse, and apply to Farm Jobs; view jobs on the shared nearby map; coordinate via job chat. |
| **Listings** | `resident_owner_listings.dart`, `resident_listings.dart`, `resident_listing_schedule.dart`, `listing_photos.dart`, `listing_photo_description.dart` | Create/edit listings, upload photos (compressed via `flutter_image_compress`), generate AI photo descriptions, set daily rental rates, pin pickup coordinates, and block/unblock dates. |
| **Activity** | `resident_handover_pass.dart`, `resident_pickup_action_sheet.dart`, `resident_request_history.dart`, `resident_booking_chat.dart`, `resident_date_offer.dart`, `return_proof_photos.dart`, `resident_borrower_rating_card.dart` | Track incoming/outgoing requests, Handover Pass (PayMongo GCash deposit + 5% min ₱10 service fee), pickup action sheets, return proof photos, booking chat, freed-date offers, and renter ratings. |
| **Profile** | `resident_profile.dart`, `resident_verification.dart`, `resident_wallet.dart`, `wallet_topup.dart`, `wallet_withdrawal.dart`, `resident_achievements.dart`, `resident_notifications.dart`, `account_deletion.dart`, `resident_theme.dart` | Government ID verification, on-app wallet (PayMongo GCash top-up, GCash/Maya withdrawal), EXP & Trust Points, notifications, light/dark theme toggle, legal pages, and self-service account deletion. |

### Shared Nearby Map State

`pickup_map.dart` exposes `padaroNearbyLocation` (`ValueNotifier<NearbyLocationSelection?>`) backed by `SharedPreferences` (`saveNearbyLocation`, `loadNearbyLocation`, `clearNearbyLocation`). Explore, `NearbyEquipmentMapScreen`, and `FarmJobsTab` listen to this notifier so search-area updates stay synchronized across tabs.

## Authentication, Verification & Push

- **Auth Methods**: Email/password, Email OTP (via `send-otp-resend`), Google/Facebook OAuth (`io.supabase.padaro://login-callback/`), and browser-based password recovery (`PADARO_WEB_URL`, defaulting to `https://padaro.vercel.app/`).
- **Legal Consent**: Sign-up requires accepting the current `legalVersion` from `mobile/lib/legal/legal_content.dart`, recorded in Supabase Auth user metadata (`legal_version`, `legal_accepted_at`).
- **ID Verification**: Unverified users can browse Explore; renting or listing requires moderator approval of an uploaded government ID.
- **Push Notifications**: `padaro_push.dart` registers device FCM tokens via `register_push_device_token` on sign-in and removes them on sign-out. See [Push Notifications](push-notifications.md).

## Configuration & Build Commands

Run from `mobile/`:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

Build a release Android APK with a non-committed config JSON (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, optional `PADARO_WEB_URL`):

```sh
flutter build apk --release --dart-define-from-file=/path/to/padaro-prod.json
```

See [`mobile/README.md`](../mobile/README.md) for USB debugging, emulator setup, and keystore signing (`android/key.properties`), and [Testing & QA](testing-and-qa.md) for Maestro E2E flows.
