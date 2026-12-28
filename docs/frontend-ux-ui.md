# PaDaro Frontend UX/UI

PaDaro helps residents across Bukidnon and the Philippines find farm machinery, heavy equipment, and vehicles, request dates, and track pickup and return. The Flutter preview connects the renter and owner screens around the same sample request.

| Screen | What the resident can do |
| --- | --- |
| Resident entry | Open the sample account from the welcome screen. |
| Explore | Search names and descriptions. Filter by category, offer type, and available dates. |
| Equipment details | Check the photo, owner, offer, and dates. |
| Request dates | Choose a date range (owner-blocked and reserved days are greyed out, and a range cannot cross them), review the rental estimate where applicable, and submit the request. |
| Renter status | See the owner's decision and follow pickup and return. |
| My listings | Create or edit a sample listing, choose a bundled photo, and manage blocked dates. |
| Owner request review | Approve or decline the request. Owner-blocked dates and overlapping active reservations prevent approval. |
| Owner handoff and return | Confirm the deposit, then record release and return times. The renter can see those records in My requests. |

## Current resident app design

The resident preview opens with a collage of equipment photos and one action to enter the sample account. Explore opens with a compact farming illustration hero with a top/bottom contrast scrim and an overlapping floating pill search bar above a compact daily availability banner, a wrapping `PadaroFilterBar` (date presets, nearby filter, category menu, and conditional reset), and a persistent floating bottom-center `PadaroFloatingMapButton` (`Map`) above the bottom navigation bar. On phones each preview card is a compact row with a square photo, name, owner, and offer, while the live catalog uses an elevated rounded grid with a verified badge; from 620 logical pixels the preview catalog also uses two columns with the photo on top. The whole card opens the equipment details. Renters can return directly to Explore from an empty requests screen. Booking activity shows pickup and return timestamps beside their corresponding events.

- Use [`resident_theme.dart`](../mobile/lib/resident_theme.dart) for the palette, typography (`Plus Jakarta Sans` display + `Inter` body bundled in `mobile/assets/fonts/`, `12px` minimum floor, and `PadaroTextStyles.numeric` for tabular `₱` figures), and component themes. The canvas is warm stone (`#F6F5F2`), cards and fields are white, charcoal marks headers, and harvest orange (`#B84111`) marks primary actions. Status-bucket views (Requests, Inbox, My listings, Mobile Admin) use the single-row `PadaroSegmentedNav` with compact count badges, while multi-facet filters (Explore, Schedule, and contextual alert chips like `Overdue`, `Pay due`, `Rejected`) use `PadaroFilterBar` + `PadaroFilterChip` with solid primary active fill and `onPrimary` text; soft tint highlights selected navigation. Sage/emerald marks success, with amber reserved for statuses that need attention.
- Use the shared `PadaroRadius` scale: `16 px` (`lg`) for cards, buttons, and fields, `12 px` (`md`) for nested containers, `8 px` (`sm`) for small badges and thumbnails, `24 px` (`xl`) for sheets, and `999 px` (`pill`) for status chips. All clickable controls (buttons, filter/category chips, segmented controls, and icon buttons) share a uniform `48 dp` height via `PadaroControlHeight.standard`. Use the themed title sizes and keep layouts readable on narrow phones.
- Use `ResidentBrandMark` for the PaDaro "P" plow-furrow mark. It matches the launcher icon.
- Use [`ResidentAppBar`](../mobile/lib/resident_app_bar.dart) for resident headers and `ResidentBarSurface` for navigation or fixed booking actions. Both use opaque surfaces. Let the scaffold reserve space for fixed bars.
- Keep booking statuses visible as text. Keep the five navigation labels `Explore`, `Jobs`, `Listings`, `Activity`, and `Profile`.
- When changing a resident screen, verify it at phone width and run the resident booking and owner-overlap widget tests. Update this guide if the shared design changes.

## Preview the flow

From the `mobile` directory, run `flutter pub get` and `flutter run`. Choose **Enter resident sample preview**, open the Kubota L4018 4WD Tractor, request dates, and submit a request. Open **Owner** to approve it, confirm the deposit, mark it released, and mark it returned. Open **My requests** to check the matching renter status.

To try an overlap, create a listing under **Owner → My listings**. Return to Owner, expand the listing, and approve Marco's sample request. Select Ernesto's request for the same listing. Its approval action is disabled because the reservation includes one of the same dates.

The preview uses sample accounts, bundled photos, and in-memory data that resets on restart. Supabase authentication, device photo uploads, persistent records, and server-side checks across real users are separate from the Flutter demo. Residents arrange pickup, return, and payment directly.
