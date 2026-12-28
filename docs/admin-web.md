# PaDaro Admin & Moderator Web Portal

The staff web portal (`admin-web/`) is a React 19 + Vite 8 single-page application that connects to Supabase over HTTPS using `@supabase/supabase-js`.

## Role-Based Routing

[`admin-web/src/main.jsx`](../admin-web/src/main.jsx) authenticates staff users via Supabase Auth, verifies an active `user_accounts` row with `account_role` in `('administrator', 'web_admin')`, and delegates route resolution to `resolvePortalRoute` in [`admin-web/src/lib/admin_helpers.js`](../admin-web/src/lib/admin_helpers.js):

- **`administrator`** (System Admin): Accesses `/admin/*` and can also switch into `/moderator/*`.
- **`web_admin`** (Moderator): Restricted to `/moderator/*`; attempts to visit `/admin/*` are redirected to `/moderator/listings`.
- Any other role or inactive account sees **Staff access required**.

## Admin Portal (`/admin/*`)

Implemented in [`admin-web/src/portals/admin/AdminLayout.jsx`](../admin-web/src/portals/admin/AdminLayout.jsx):

| Route | Component | Capabilities |
| --- | --- | --- |
| `/admin/overview` | `BusinessOverview.jsx` | Marketplace KPIs, charts (`Charts.jsx`), and operational summaries. |
| `/admin/health` | `SystemHealthView.jsx` | Client/web telemetry and system health indicators. |
| `/admin/notifications` | `NotificationsView.jsx` | Broadcast announcements and email delivery oversight. |
| `/admin/accounts` | `AccountsView.jsx`, `DeletionRequestsPanel.jsx`, `WithdrawalRequestsPanel.jsx` | Account activation/deactivation, role management, account deletion approvals (triggers `cleanup-deleted-account-storage`), and GCash/Maya withdrawal processing. |
| `/admin/listings` | `ListingsView.jsx` | Full equipment listing directory and moderation actions. |
| `/admin/jobs` | `FarmJobsView.jsx` | Farm Jobs oversight and moderation. |
| `/admin/transactions` | `TransactionsView.jsx` | Rental transactions, deposits, pickups, returns, overdue tracking, and formula-safe CSV export. |

## Moderator Workspace (`/moderator/*`)

Implemented in [`admin-web/src/portals/moderator/ModeratorLayout.jsx`](../admin-web/src/portals/moderator/ModeratorLayout.jsx):

| Route | Component | Capabilities |
| --- | --- | --- |
| `/moderator/listings` | `ListingQueueView.jsx` | Review pending equipment listings and record `approved` / `rejected` outcomes with notes. |
| `/moderator/ids` | `IdQueueView.jsx`, `ResidentIdPreviewModal.jsx` | Inspect government IDs via short-lived signed URLs from the private `resident-ids` bucket and approve/reject verification. |
| `/moderator/watchlist` | `WatchlistView.jsx` | Monitor flagged accounts and overdue/risk indicators. |
| `/moderator/jobs` | `FarmJobsView.jsx` | Moderate posted Farm Jobs. |

## Local Development & Verification

Copy `admin-web/.env.example` to `admin-web/.env.local` and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`.

Run from `admin-web/`:

```sh
npm ci
npm run dev        # Local Vite dev server
npm run lint       # ESLint (src/**/*.js,jsx)
npm test           # Node built-in unit tests (src/**/*.test.mjs)
npm run build      # Production bundle -> dist/
npm run test:e2e   # Playwright Chromium E2E tests (admin-web/e2e/)
```

## Deployment

`admin-web/vercel.json` configures SPA rewrites for Vercel. Set `admin-web` as the Vercel Root Directory, `npm run build` as the build command, `dist` as the output directory, and configure `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in Vercel environment variables.
