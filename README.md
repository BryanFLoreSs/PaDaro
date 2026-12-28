# PaDaro

**Mag-PaDaro ta.** PaDaro is a rental marketplace for farm machinery, heavy
equipment, vehicles, and generators. A farmer can book a combine harvester for
the season, a trader can hire a cargo truck for harvest hauling, and a contractor
can rent a concrete mixer for a project. Owners list idle machinery and vehicles
and put them to work.

PaDaro launches in Bukidnon and is built to grow across the Philippines. Users
list and rent through the Flutter mobile app. Admins and moderators verify IDs,
review listings, and monitor transactions on the web dashboard.

PaDaro grew out of HULAM, a Barangay 10 (Malaybalay City) tool-lending system.
This repository started as a copy of HULAM on December 10, 2026. HULAM stays
in its own repository.

## What works today

- Verified accounts: users can browse right away, and renting or listing
  unlocks after a moderator approves a government ID.
- Five-tab resident experience (`Explore`, `Jobs`, `Listings`, `Activity`,
  `Profile`) with light/dark themes and an offline sample preview mode.
- Listings with photos (plus AI-assisted photo descriptions), categories,
  a daily rental rate, blocked dates, and a synchronized Nearby Equipment &
  Jobs map (`MapLibre`).
- Farm Jobs marketplace for posting, discovering, and chatting about
  agricultural and hauling jobs.
- Requests that owners approve or decline. The database refuses overlapping
  approvals using pessimistic locking.
- A Handover Pass that tracks the PayMongo GCash refundable deposit, the 5%
  (min ₱10) service fee, pickup-due reminders and pickup action sheets, due
  dates, and return. It also has return proof photos, booking chat, and
  renter ratings.
- EXP, Trust Points, an on-app balance with PayMongo GCash top-ups and
  GCash or Maya withdrawals, notifications, email queue, and FCM push.
- Self-service account deletion with durable Supabase Storage cleanup.
- Admin and Moderator web portals with analytics and formula-safe CSV export.

## Before the first release

- **New Supabase project.** Create a PaDaro project. Do not reuse HULAM's.
  Apply `supabase/migrations/` in order, deploy the Edge Functions, and set the
  secrets listed in [the Supabase notes](supabase/README.md). Vault secrets are
  now named `padaro_*`.
- **New Firebase project** for push. Add your own
  `mobile/android/app/google-services.json`, which is no longer in Git.
- **App IDs** are now `com.padaro.app` on Android and iOS. Register them in
  Firebase, Google Play, and Apple.
- **Web domain.** Password reset and PayMongo redirects default to
  `https://padaro.vercel.app/`. Change them with
  `--dart-define=PADARO_WEB_URL=...` and the `PAYMONGO_*_URL` secrets.
- **Logo and screenshots** still use HULAM artwork renamed to PaDaro, for
  example `landing/assets/padaro-glyph-*.svg` and `app-explore.webp`.
- **Legal.** Fill in the operator name, address, contact, and DPO in
  `mobile/lib/legal/legal_content.dart`. Then run
  `dart run tool/generate_legal_pages.dart`. See the open items in
  [docs/legal/README.md](docs/legal/README.md).

## Run the Android app

Install the Flutter SDK and add its `bin` folder to your PATH. Flutter includes
Dart, and this project requires Dart 3.13.5 or newer within the 3.x series.
Install Android Studio with the Android SDK and Platform Tools, then follow the
[Flutter Android setup guide](https://docs.flutter.dev/platform-integration/android/setup)
if `flutter doctor` reports a missing tool or license.

Clone the repository:

```sh
git clone https://github.com/BryanFLoreSs/PaDaro.git
cd PaDaro/mobile
```

### Run on an Android phone over USB

1. On your phone, open **Settings → About phone** and tap **Build number**
   seven times to enable Developer options. Menu names can vary by phone.
2. Open **Developer options** and turn on **USB debugging**.
3. Connect the phone with a USB data cable. Unlock it and tap **Allow** when
   it asks to allow USB debugging from your computer.
4. In your terminal, get the dependencies and find the phone's device ID.

   ```sh
   flutter pub get
   flutter devices
   ```

5. Copy the Android device ID shown by Flutter and replace `YOUR_DEVICE_ID`
   in this command.

   ```sh
   flutter run -d YOUR_DEVICE_ID lib/main.dart
   ```

If the phone does not appear, reconnect it with a data-capable cable and run
`adb devices`. If it shows `unauthorized`, unlock the phone and accept
the USB debugging prompt, then run `flutter devices` again.

### Run on an Android emulator

Start an emulator in Android Studio's **Device Manager**. Run `flutter pub get`
and `flutter devices`, then use the same `flutter run -d` command with the
emulator's device ID.

Tap **Enter sample preview** on the sign-in screen to try the sample catalog
and listing editor. The preview uses local sample data and runs without
Supabase credentials.

### Development commands

Run these from `mobile/`.

| Command | What it does |
| --- | --- |
| `dart format lib test` | Formats the app and test Dart files. |
| `flutter analyze` | Checks the Flutter project for code issues. |
| `flutter test` | Runs the Flutter tests. |
| `flutter build apk --debug` | Builds a test APK at `build/app/outputs/flutter-apk/app-debug.apk`. |

While `flutter run` is open, press `r` for hot reload, `R` for hot restart,
or `q` to quit. See the [Flutter command reference](https://docs.flutter.dev/reference/flutter-cli)
for more commands.

## Database and tools

Supabase provides PaDaro’s managed backend, PostgreSQL 17 database, Auth (password, Email OTP via Resend, and Google/Facebook OAuth), private Storage buckets (`equipment-photos` and `resident-ids`), and Edge Functions (`send-otp-resend`, `create-paymongo-checkout`, `create-wallet-topup-checkout`, `paymongo-return`, `paymongo-webhook`, `send-notification-email`, `deliver-queued-emails`, `send-push`, `describe-listing-photo`, and `cleanup-deleted-account-storage`). Both the Flutter app (`mobile/`) and React + Vite admin dashboard (`admin-web/`, deployed on Vercel) call Supabase over HTTPS with least-privilege Row Level Security (RLS). pgAdmin and `psql` are used for database administration, and dbdiagram.io was used for ERD modeling.

## Local SQL draft

Run the [initial PostgreSQL schema](database/001_initial_schema.sql) from the
repository root against an empty local development database:

```sh
createdb padaro
psql -X -v ON_ERROR_STOP=1 -d padaro -f database/001_initial_schema.sql
```

Use a database account that can create the tables and enable `btree_gist`.
Requested dates and owner-blocked dates include both endpoints. Application code
should approve a request and create its equipment transaction in the same
database transaction.

## Documentation

| Guide | Covers |
| --- | --- |
| [Changelog](CHANGELOG.md) | Release notes for `v1.0.0`. |
| [Architecture](docs/architecture.md) | System diagram, monorepo layout, roles/RBAC, and backend invariants. |
| [Mobile App Guide](docs/mobile-app.md) | 5-tab navigation, map state, auth/ID verification, and APK build config. |
| [Admin & Moderator Web Guide](docs/admin-web.md) | `/admin/*` and `/moderator/*` routes, portals, and Vercel deployment. |
| [Backend & Database Reference](docs/backend-and-database.md) | 64 migrations, private Storage buckets, 10 Edge Functions, `pg_cron`, and Vault secrets. |
| [Deployment & Operations](docs/deployment-and-operations.md) | Provisioning checklist, legal page generation, and backup/restore drills. |
| [Testing & QA](docs/testing-and-qa.md) | CI workflows and local test commands across mobile, web, Deno, and PostgreSQL. |
| [Push Notifications](docs/push-notifications.md) | Firebase Cloud Messaging (FCM) setup and `send-push` configuration. |
| [Legal Documents](docs/legal/README.md) | Privacy Policy, Terms & Conditions, and Delete Account pipeline. |

## Development structure

| Folder | Purpose |
| --- | --- |
| [`mobile/`](mobile/README.md) | Flutter mobile app and its tests. |
| [`admin-web/`](admin-web/README.md) | React + Vite Admin and Moderator dashboard. |
| [`supabase/`](supabase/README.md) | SQL migrations, Edge Functions, and PostgreSQL tests. |
| [`landing/`](landing/index.html) | Public landing site with Terms, Privacy, and Delete Account pages, deployed on Vercel. |
| [`docs/`](docs/) | Design, flowchart, wireframe, push, and legal documents. |
| [`.maestro/`](.maestro/) | Maestro end-to-end flows for the mobile app. |

## Background documents

`requirements.md`, `design-brief.md`, `ux-brief.md`, `ui-progress.md`, and
`docs/workflow-wireframes.md` describe the original HULAM scope. Barangay 10,
residents, and neighbor-to-neighbor lending are history there, not PaDaro's
rules.
