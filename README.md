# PaDaro

> **Status:** Pre-release school project in active development. PaDaro is not publicly released.

**Mag-PaDaro ta.** PaDaro is a web and mobile-based rental marketplace for farm machinery, heavy equipment, vehicles, and generators designed for Bukidnon. Renters can book equipment for harvests, hauling, or construction, while owners list idle assets and manage requests. It evolved from an earlier barangay-level lending concept (**HULAM**).

## Academic Info

- **Institution:** San Isidro College of Malaybalay Bukidnon, Inc. (School of Information Technology)
- **Subjects:** Application Development and Emerging Technologies, System Integration Architecture, Database Management System
- **Team:** Bryan Flores, Greco Nonan, Kurt Vhasti Rapsing, Dave Karl Sioco

## Key Features (In Development)

- **Verified Accounts:** Browse listings immediately; renting and listing unlock after a moderator approves a submitted government ID.
- **5-Tab Flutter Mobile App:** `Explore`, `Jobs`, `Listings`, `Activity`, and `Profile` with light/dark themes, an interactive `MapLibre` equipment & jobs map, and an offline sample preview mode.
- **Equipment Listings & Farm Jobs:** Photo uploads (with AI-assisted descriptions), daily rates, blocked dates, and a Farm Jobs marketplace for agricultural and hauling coordination.
- **Concurrency-Safe Bookings & Handover Pass:** Database-level pessimistic locking prevents overlapping approvals, paired with a Handover Pass tracking PayMongo GCash refundable deposits, 5% (min ₱10) service fees, return proof photos, booking chat, and ratings.
- **Wallet, Notifications & Account Controls:** On-app balance (GCash top-ups, GCash/Maya withdrawals), EXP and Trust Points, email queue, FCM push notifications, and self-service account deletion.
- **Admin & Moderator Web Portals:** Role-separated dashboard (`/admin/*` and `/moderator/*`) for ID verification, listing moderation, analytics, and CSV export.

## Tech Stack

- **Mobile:** Flutter, Dart (`^3.13.5`), MapLibre, Firebase Cloud Messaging (FCM)
- **Web Portal:** React 19, Vite 8
- **Backend:** Supabase (PostgreSQL 17, Auth, Row Level Security, Private Storage, Deno Edge Functions)

## Project Structure

| Folder | Purpose |
| --- | --- |
| [`mobile/`](mobile/README.md) | Flutter mobile app and tests |
| [`admin-web/`](admin-web/README.md) | React + Vite Admin and Moderator web dashboard |
| [`supabase/`](supabase/README.md) | SQL migrations, Edge Functions, and PostgreSQL tests |
| [`landing/`](landing/index.html) | Public landing, Terms, Privacy, and Delete Account pages |
| [`docs/`](docs/) | Project proposal, architecture, guides, and QA documentation |

## Running Locally

### Mobile App (`mobile/`)

```sh
cd mobile
flutter pub get
flutter run
```

Tap **Enter sample preview** on the sign-in screen to explore the app offline without Supabase credentials.

Useful checks:

```sh
flutter analyze
flutter test
```

### Admin & Moderator Web (`admin-web/`)

```sh
cd admin-web
npm install
npm run dev
```

See [`mobile/README.md`](mobile/README.md) and [`supabase/README.md`](supabase/README.md) for environment variables and Supabase setup.

## Documentation

| Guide | Covers |
| --- | --- |
| [Chapter I Proposal](docs/chapter-1-project-proposal.md) | Academic project proposal and pivot from HULAM to PaDaro |
| [Architecture](docs/architecture.md) | System overview, monorepo layout, RBAC, and backend invariants |
| [Mobile App Guide](docs/mobile-app.md) | 5-tab navigation, map state, auth/ID verification, and build config |
| [Admin & Moderator Web Guide](docs/admin-web.md) | `/admin/*` and `/moderator/*` routes and portals |
| [Backend & Database Reference](docs/backend-and-database.md) | Migrations, Storage buckets, Edge Functions, `pg_cron`, and secrets |
| [Testing & QA](docs/testing-and-qa.md) | CI workflows and test commands across mobile, web, Deno, and PostgreSQL |
| [Changelog](CHANGELOG.md) | Development history and milestone notes |
