# Design System Master File

> **LOGIC:** When building a specific page, first check `design-system/pages/[page-name].md`.
> If that file exists, its rules **override** this Master file.
> If not, strictly follow the rules below.

---

**Project:** PaDaro
**Generated:** 2026-12-04 20:09:51
**Category:** Hyperlocal Services

---

## Global Rules

### Color Palette (PaDaro Harvest Orange + Warm Charcoal)

| Role | Light Hex | Dark Hex | CSS Variable | Flutter Mapping |
|------|-----------|----------|--------------|-----------------|
| Brand / Primary | `#B84111` | `#F08A4B` | `--primary` | `colorScheme.primary` (`padaroEmeraldLight / Dark`) |
| Brand Charcoal | `#1C1917` | `#F5F5F4` | `--ink` | `forest` / `colorScheme.onSurface` |
| Brand Deep | `#141312` | `#141312` | `--brand-deep` | `forestDeep` |
| Canvas Background | `#F6F5F2` | `#181615` | `--canvas` | `colorScheme.surfaceContainerLow` |
| Card Surface | `#FFFFFF` | `#1E1C1A` | `--surface` | `colorScheme.surface` |
| Primary Ink | `#1C1917` | `#F5F5F4` | `--ink` | `colorScheme.onSurface` |
| Muted Ink | `#57534E` | `#A8A29E` | `--muted` | `colorScheme.onSurfaceVariant` |
| Border / Divider | `#E5E2DC` | `#2E2B28` | `--line` | `colorScheme.outlineVariant` |
| Success (fg / bg) | `#16653A` / `#DCF4E4` | `#8EE0AE` / `#143324` | `--success` | `PadaroTone.success` |
| Attention (fg / bg) | `#8A4604` / `#FEECD0` | `#F7C97E` / `#36270E` | `--attention` | `PadaroTone.attention` |
| Danger (fg / bg) | `#9E281B` / `#FCE4DF` | `#F5B1A4` / `#421C17` | `--danger` | `PadaroTone.danger` |
| Info (fg / bg) | `#1B4F7D` / `#E0EEF9` | `#A3CAF2` / `#16293D` | `--info` | `PadaroTone.info` |

**Color Notes:** Anchored in Harvest Orange (`#B84111`) and Warm Charcoal (`#1C1917`), with Swiss/Minimal contrast discipline and full WCAG AA light/dark parity.

### Typography

- **Display / Headings (All Surfaces):** `Plus Jakarta Sans` (weights `600`, `700`, `800`) with fallback `['Inter', 'Roboto', 'Noto Sans']` for `₱` (U+20B1) glyph parity and tight negative tracking.
- **Body / Tables / UI (All Surfaces):** `Inter` (weights `400`, `500`, `600`, `700`) with `tabular-nums` (`PadaroTextStyles.numeric` / `FontFeature.tabularFigures()`) on all `₱` amounts, dates, metrics, and IDs.
- **Minimum Size Floor:** `12px` (`0.75rem`) across mobile and web; never lock navigation labels with `TextScaler.noScaling`.
- **Google Fonts (Web) / Bundled TTFs (Flutter):** [Plus Jakarta Sans + Inter](https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Plus+Jakarta+Sans:wght@600;700;800&display=swap) (and bundled offline in `mobile/assets/fonts/`).

### Spacing Variables

| Token | Value | Usage |
|-------|-------|-------|
| `--space-xs` | `4px` / `0.25rem` | Tight gaps |
| `--space-sm` | `8px` / `0.5rem` | Icon gaps, inline spacing |
| `--space-md` | `12px` / `0.75rem` | Compact card/chip spacing |
| `--space-lg` | `16px` / `1rem` | Standard padding |
| `--space-xl` | `24px` / `1.5rem` | Section padding |
| `--space-2xl` | `32px` / `2rem` | Large gaps |
| `--space-3xl` | `48px` / `3rem` | Section margins |

### Shadow Depths

| Level | Value | Usage |
|-------|-------|-------|
| `--shadow-sm` | `0 1px 2px rgba(0,0,0,0.05)` | Subtle lift |
| `--shadow-md` | `0 4px 6px rgba(0,0,0,0.1)` | Cards, buttons |
| `--shadow-lg` | `0 10px 15px rgba(0,0,0,0.1)` | Modals, dropdowns |
| `--shadow-xl` | `0 20px 25px rgba(0,0,0,0.15)` | Hero images, featured cards |

---

## Component Specs

### Buttons

```css
/* Primary Button */
.btn-primary {
  background: #B84111;
  color: #FFFFFF;
  padding: 12px 24px;
  border-radius: 16px;
  font-weight: 600;
  transition: all 200ms ease;
  cursor: pointer;
}

.btn-primary:hover {
  background: #9A340C;
  transform: translateY(-1px);
}

/* Secondary Button */
.btn-secondary {
  background: transparent;
  color: #B84111;
  border: 1.5px solid #E5E2DC;
  padding: 12px 24px;
  border-radius: 16px;
  font-weight: 600;
  transition: all 200ms ease;
  cursor: pointer;
}
```

### Cards

```css
.card {
  background: #FFFFFF;
  border: 1px solid #E5E2DC;
  border-radius: 16px;
  padding: 24px;
  transition: all 200ms ease;
  cursor: pointer;
}

.card:hover {
  border-color: #D4CFC7;
}
```

### Inputs

```css
.input {
  padding: 12px 16px;
  border: 1px solid #E5E2DC;
  border-radius: 16px;
  font-size: 16px;
  transition: border-color 200ms ease;
}

.input:focus {
  border-color: #B84111;
  outline: none;
  box-shadow: 0 0 0 3px rgb(184 65 17 / 16%);
}
```

### Modals

```css
.modal-overlay {
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(4px);
}

.modal {
  background: white;
  border-radius: 16px;
  padding: 32px;
  box-shadow: var(--shadow-xl);
  max-width: 500px;
  width: 90%;
}
```

---

## Style Guidelines

**Style:** Minimalism & Swiss Style

**Keywords:** Clean, simple, spacious, functional, white space, high contrast, geometric, sans-serif, grid-based, essential

**Best For:** Enterprise apps, dashboards, documentation sites, SaaS platforms, professional tools

**Key Effects:** Subtle hover (200-250ms), smooth transitions, sharp shadows if any, clear type hierarchy, fast loading

### Page Pattern

**Pattern Name:** Funnel (3-Step Conversion)

- **Conversion Strategy:** Progressive disclosure. Show only essential info per step. Use progress indicators. Multiple CTAs.
- **CTA Placement:** Each step: mini-CTA. Final: main CTA
- **Section Order:** Hero > Step 1 (problem) > Step 2 (solution) > Step 3 (action) > CTA progression

---

## Anti-Patterns (Do NOT Use)

- ❌ No map
- ❌ Hidden reviews

### Additional Forbidden Patterns

- ❌ **Emojis as icons** — Use SVG icons (Heroicons, Lucide, Simple Icons)
- ❌ **Missing cursor:pointer** — All clickable elements must have cursor:pointer
- ❌ **Layout-shifting hovers** — Avoid scale transforms that shift layout
- ❌ **Low contrast text** — Maintain 4.5:1 minimum contrast ratio
- ❌ **Instant state changes** — Always use transitions (150-300ms)
- ❌ **Invisible focus states** — Focus states must be visible for a11y

---

## Pre-Delivery Checklist

Before delivering any UI code, verify:

- [ ] No emojis used as icons (use SVG instead)
- [ ] All icons from consistent icon set (Heroicons/Lucide)
- [ ] `cursor-pointer` on all clickable elements
- [ ] Hover states with smooth transitions (150-300ms)
- [ ] Light mode: text contrast 4.5:1 minimum
- [ ] Focus states visible for keyboard navigation
- [ ] `prefers-reduced-motion` respected
- [ ] Responsive: 375px, 768px, 1024px, 1440px
- [ ] No content hidden behind fixed navbars
- [ ] No horizontal scroll on mobile
