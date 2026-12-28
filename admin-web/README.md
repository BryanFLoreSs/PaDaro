# PaDaro Staff Portal (`admin-web`)

React 19 + Vite 8 web dashboard providing role-separated **Admin Portal** (`/admin/*`) and **Moderator Workspace** (`/moderator/*`) views. See [the Admin & Moderator Web Guide](../docs/admin-web.md) for full route and component details.

## Local development & checks

Run `npm ci` and `npm run dev` in this directory. Copy `.env.example` to `.env.local` and supply the development Supabase URL and publishable key. Apply the repository migrations first, then sign in with an active `administrator` or `web_admin` account.

```sh
npm run lint       # ESLint
npm test           # Unit tests (src/**/*.test.mjs)
npm run build      # Production build -> dist/
npm run test:e2e   # Playwright E2E tests (e2e/)
```

System Administrators (`administrator`) can oversee business metrics, system health, notifications, accounts, account deletion requests, wallet withdrawals, listings, farm jobs, and transactions (with CSV export). Moderators (`web_admin`) can review ID verification submissions, equipment listings, watchlist items, and farm jobs. Authorization is enforced by database policies and operations.

For Vercel, select `admin-web` as the root directory, Vite as the framework, `npm run build` as the build command, and `dist` as the output directory. Configure both variables from `.env.example` in the deployment environment. Run `npm run build` for local production validation.
