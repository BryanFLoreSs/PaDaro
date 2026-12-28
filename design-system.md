# PaDaro Resident App — Design System (High-Contrast Field Pass)

*Locked in Phase 3 Round 4 from the approved [Handover Pass hero screen](designs/final/handover-pass.html). Designed to map directly to Flutter's [resident_theme.dart](mobile/lib/resident_theme.dart) and [resident_ui.dart](mobile/lib/resident_ui.dart).*

## 1. Color Tokens & Semantic Roles

| Token | Hex | Flutter Mapping | Role |
|---|---|---|---|
| `color.brand.primary` | `#B84111` | `padaroEmeraldLight` | Primary action fill, active accents, focus ring |
| `color.brand.charcoal` | `#1C1917` | `forest` | High-contrast headers, brand ink |
| `color.brand.charcoalDeep` | `#141312` | `forestDeep` | Pressed / deep header states |
| `color.brand.primaryTint` | `#FCE8DF` | `primaryContainer` | Step badges and soft brand callouts |
| `color.canvas.bg` | `#F6F5F2` | `surfaceContainerLow` | Main app background (reduces outdoor glare vs. stark white) |
| `color.canvas.surface` | `#FFFFFF` | `surface` | Cards, active step sheet, bottom bar |
| `color.ink.primary` | `#1C1917` | `onSurface` | Primary headings and body |
| `color.ink.muted` | `#57534E` | `onSurfaceVariant` | Secondary copy, timestamps, captions |
| `color.border.subtle` | `#E5E2DC` | `outlineVariant` | Default card borders and dividers |
| `color.border.dashed` | `#B5AFA7` | Custom dashed | Locked-step bridge and upcoming disabled gates |
| `color.status.success.fg / bg` | `#16653A` / `#DCF4E4` | `PadaroTone.success` | Completed steps, approved listings, deposit confirmed |
| `color.status.attention.fg / bg` | `#8A4604` / `#FEECD0` | `PadaroTone.attention` | *"Your turn"* banners, pending review, in-person deposit prompt |
| `color.status.danger.fg / bg` | `#9E281B` / `#FCE4DF` | `PadaroTone.danger` | Overdue alerts, rejected listings, network/conflict errors |
| `color.status.info.fg / bg` | `#1B4F7D` / `#E0EEF9` | `PadaroTone.info` | *"Waiting on counterpart"* banners, in-flight saving state |

Dark mode (`@media (prefers-color-scheme: dark)` / `ThemeMode.dark`) maps primary to `#F08A4B`, canvas to `#181615`, surface to `#1E1C1A`, primary ink to `#F5F5F4`, muted ink to `#A8A29E`, and dark status pairs (`#8EE0AE`/`#143324`, `#F7C97E`/`#36270E`, `#F5B1A4`/`#421C17`, `#A3CAF2`/`#16293D`, `#D6D3D1`/`#2B2825`).

## 2. Typography Scale

- **Unified Font Pairing (Mobile, Admin Web, Landing):**
  - **Display / Headings:** `Plus Jakarta Sans` (weights `600`, `700`, `800`) with fallback `['Inter', 'Roboto', 'Noto Sans']` so `₱` (U+20B1) always renders crisply.
  - **Body / UI / Tables:** `Inter` (weights `400`, `500`, `600`, `700`) with `font-variant-numeric: tabular-nums` (`PadaroTextStyles.numeric` / `FontFeature.tabularFigures()`) on all `₱` amounts, dates, metrics, and `11:59 PM` deadlines.
  - **Offline Mobile Bundling:** Static `.ttf` files are bundled under `mobile/assets/fonts/` so the resident app renders identically offline.
- **12px Minimum Floor:** No readable label, badge, or caption may render below `12px` (`0.75rem` on web), and `TextScaler.noScaling` must never lock navigation labels.
- **Scale:**
  - `3xl` / `displaySmall`: 26px / 700–800 weight / 1.18 line-height (`-0.5` tracking) — Screen / Hero titles.
  - `2xl` / `headlineMedium`: 22px / 700 weight / 1.22 line-height — Section & card headers.
  - `lg` / `titleLarge`: 18px / 700 weight / 1.28 line-height — App bar & active step headings.
  - `md` / `titleMedium`: 15px / 600 weight — List item titles, completed step pills.
  - `base` / `bodyMedium`: 14px / 400 weight / 1.42–1.5 line-height — Plain-English instructions and body copy.
  - `xs` / `bodySmall` & `labelSmall`: 12px / 400–600 weight — Timestamps (`Asia/Manila`), helper captions, badges.

## 3. Spacing, Radii & Elevation (4pt Grid)

- **Spacing (`PadaroSpace`):** `xs: 4`, `sm: 8`, `md: 12`, `lg: 16`, `xl: 24`, `xxl: 32`.
- **Radii (`PadaroRadius`):** `sm: 8`, `md: 12`, `lg: 16` (cards, buttons, fields), `xl: 24` (sheets), `pill: 999` (status pills).
- **Elevation:** Flat 1px bordered cards by default; reserve `0 12px 28px rgba(25, 62, 49, 0.12)` + 2px `forest` border exclusively for the **Active Step Card** so the eye lands on it immediately.

## 4. Iconography

- Crisp 2px stroke rounded vector icons (Material Rounded / Lucide-style, 16–20px). Never use raw emojis for functional status or locks.
- **Accessibility rule:** Every icon-bearing status badge MUST pair an icon with a text label (never color alone).

## 5. Core Components & States

1. **Field Pass Header + 4-Notch Meter:** Dark `forest` background, back link (≥48dp), wrapping role pill (*Borrowing* / *Lending*), 4-segment progress meter (`done` mint green, `active` warm amber, `danger` soft coral), item title, and 2-column `minmax(0, 1fr)` date + `₱` fee cards.
2. **Active Step + Lock Bridge Card:** Top turn strip (`aria-live="polite"` / `Semantics(liveRegion: true)`), plain-English guidance, inline `danger` error box (when failed), 52dp+ primary CTA (disabled with *"Saving…"* label while in flight), optional low-emphasis secondary button (*Decline* in Step 1 only), and dashed bottom lock bridge showing what unlocks next.
3. **Chronological Step Pills:** Always rendered in strict **1 → 2 → 3 → 4** order (completed steps collapse into compact single-line pills above the active card).
4. **5-Tab Bottom Navigation (`PadaroFloatingNavBar`):** `Explore`, `Jobs`, `Listings`, `Activity` (with action-needed count badge), `Profile` — ≥48dp tap targets, clear icon + label.
5. **Day 1 Empty State:** Centered calm icon container, plain explanation of how PaDaro works in Bukidnon & across the Philippines, and one primary CTA (*Browse equipment* or *Post your first listing*).

## 6. Usage Rules

- **Strict 360dp safety:** Every horizontal row must wrap or truncate cleanly (`min-width: 0` / `Expanded` in Flutter) — zero horizontal overflow.
- **One primary action per screen:** Never put two filled primary buttons side by side.
- **Duplicate-submit protection:** Every mutation CTA locks while awaiting Supabase RPC response.
- **Aligned live flows:** UI renders from Supabase tables/RPCs and Edge Functions, supporting PayMongo GCash deposits & wallet top-ups, booking & farm job chat, FCM push notifications, and on-app balance withdrawals.
