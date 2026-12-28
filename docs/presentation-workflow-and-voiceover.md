# PaDaro Live Presentation Workflow & Voice-Over Script

**Tagline:** *Mag-PaDaro ta.*  
**Target Runtime:** ~9:20 (Full Live Demo) · Includes a 3-Minute Pitch Cut Guide  
**Surfaces Covered:** Flutter Mobile App (`mobile/`), Moderator Web Portal (`/moderator`), Admin Web Portal (`/admin`), and Supabase/PostgreSQL Backend (`supabase/`)

---

## 1. Pre-Demo Setup Checklist (15 Minutes Before Presenting)

### Devices & Browser Windows
- **Phone / Emulator (Screen-mirrored via `scrcpy` or Android Studio):**
  - Open on the **PaDaro Splash / Sign-In screen**.
  - Enable **Do Not Disturb** so personal notifications never interrupt the demo.
- **Browser Window (100% zoom, bookmarks/extensions hidden — 2 tabs only):**
  - **Tab 1:** Moderator Portal (`/moderator`) signed in as a Moderator.
  - **Tab 2:** Admin Portal (`/admin/overview`) signed in as a System Admin.

### Pre-Seeded Demo Accounts & Sample Data
- [ ] **Renter Account** (verified ID, existing EXP/Trust Points so the level bar and discount pill look populated, plus 1 approved booking ready for the Handover Pass).
- [ ] **Owner Account** (verified ID, 2–3 active equipment listings with photos and map pickup pins, 1 pending incoming request, and an existing wallet balance ready for withdrawal).
- [ ] **Moderator & Admin Accounts** (with at least 1 pending ID verification, 1 pending listing review, 1 pending withdrawal request, and completed transactions for the analytics charts).
- [ ] **Phone Gallery Assets:** Save 1 clean equipment photo (e.g., tractor, harvester, or generator) and 1 return-condition photo so uploads take 2 seconds.
- [ ] **Pre-Seeded Farm Jobs:** At least 2–3 postings across different task types (`Harvesting`, `Equipment operator`, `Hauling`) and pay units (`Per day`, `Per hectare`, `Per sack`, `Fixed total`).
- [ ] **Offline Fallback:** Verify that tapping **Enter sample preview** on the mobile Sign-In screen works offline in case venue Wi-Fi drops.

---

## 2. Master Presentation Timeline & Pacing

| Act | Section | Surface | Time |
| :--- | :--- | :--- | :--- |
| **1** | The Hook & Vision | Title Slide / Mobile Splash | `0:00 – 0:35` |
| **2** | Sign-In, Onboarding, Theme & Verified Trust | Mobile (Renter) | `0:35 – 1:20` |
| **3** | Renter Discovery — Explore, Nearby Map & Smart Booking | Mobile (Renter) | `1:20 – 2:20` |
| **4** | Owner Experience — AI Listing, Calendar & Conflict-Free Approval | Mobile (Owner) | `2:20 – 3:35` |
| **5** | Handover Pass, PayMongo GCash, Chat, Return Proof & Freed-Date Offers | Mobile (Renter ↔ Owner) | `3:35 – 5:05` |
| **6** | Farm Jobs Marketplace & Job Chat | Mobile | `5:05 – 5:50` |
| **7** | Gamification (EXP & Trust Points), Wallet & Account Controls | Mobile | `5:50 – 6:50` |
| **8** | Moderator Web Portal | Web (`/moderator`) | `6:50 – 7:35` |
| **9** | Admin Web Portal & Analytics | Web (`/admin`) | `7:35 – 8:35` |
| **10** | Architecture, Security & Closing | Summary / End Card | `8:35 – 9:20` |

---

## 3. Complete Act-by-Act Workflow & Word-for-Word Voice-Over

---

### ACT 1: The Hook & Vision (`0:00 – 0:35`)

**On-Screen Actions:**
1. Open on a clean title slide (*"PaDaro — Mag-PaDaro ta."*) or launch the **PaDaro mobile app** directly so the plow-furrow "P" splash screen appears.
2. Transition cleanly onto the **Sign-In screen** ready for Act 2.

**Key Callouts:**
- Built in Bukidnon, designed to scale across the Philippines.
- Connects idle farm machinery, heavy equipment, vehicles, and generators with verified renters and farm workers.

**Voice-Over:**
> "Good day everyone. Across Bukidnon—and agricultural provinces all over the Philippines—expensive farm machinery, heavy equipment, cargo trucks, and generators often sit idle for weeks. Meanwhile, farmers facing tight harvest windows, traders needing haulers, and contractors on strict deadlines struggle to find reliable equipment on time.
>
> That’s why we built **PaDaro**—*Mag-PaDaro ta.* PaDaro is a mobile-first equipment rental and farm-jobs marketplace designed in Bukidnon and built to scale nationwide. It connects equipment owners who want to put idle assets to work with verified renters and farm workers—backed by live availability, PayMongo GCash payments, and role-separated Moderator and Admin web portals.
>
> Let’s jump straight into the mobile app."

---

### ACT 2: Sign-In, Onboarding, Theme & Verified Trust (`0:35 – 1:20`)

**On-Screen Actions:**
1. On the **Sign-In screen**, point out **Email + Password**, **Email OTP** (powered by Resend), **Google**, and **Facebook** sign-in, plus **Enter sample preview** for offline exploration.
2. Sign in as the **Renter** → land immediately on **Explore**.
3. Briefly toggle **Light / Dark mode** (showing the circular theme reveal animation) and mention the interactive **Onboarding Tour**.
4. Tap the **Verification banner / Profile → ID Verification**: show the Government ID upload screen and how a verified account displays the **Verified** badge.

**Key Callouts:**
- Instant browsing without a sign-up wall; renting and listing unlock after Government ID verification.
- Private `resident-ids` storage bucket + Moderator approval.

**Voice-Over:**
> "Getting started on PaDaro is frictionless. Users can sign in with Email and Password, passwordless Email OTP, Google, or Facebook—and anyone can browse the marketplace right away without hitting a wall.
>
> We also built a guided onboarding tour and full light-and-dark theme support so the app stays readable whether you’re checking schedules indoors or out in bright daylight on the farm.
>
> Because we’re dealing with high-value machinery, trust comes first. While anyone can explore listings immediately, renting or listing equipment unlocks only after submitting a valid government ID. That ID is stored in a private bucket and reviewed by a Moderator before the user receives their **Verified** badge—ensuring every booking starts with real-world accountability."

---

### ACT 3: Renter Discovery — Explore, Nearby Map & Smart Booking (`1:20 – 2:20`)

**On-Screen Actions:**
1. On the **Explore** tab, scroll the equipment catalog and tap category filter chips (farm machinery, heavy equipment, vehicles, generators) and the date availability filter.
2. Tap the **Nearby Equipment Map** button → pan/zoom around pins and tap a pin to preview a listing.
3. Open a listing detail screen: swipe through photos, point out the daily rate and **Pickup Location Map Pin**.
4. Tap **Request Dates**:
   - Show the live **Availability Calendar** where owner-blocked dates and existing reservations are automatically greyed out.
   - Select an open date range.
   - Pause on the **transparent fee breakdown** (daily rate × days, 5% service fee with ₱10 minimum, refundable deposit, and any automatic tier discount).
5. Tap **Submit Request**.

**Key Callouts:**
- Real-time availability calendar prevents requesting already-booked or owner-blocked dates.
- Transparent pricing: Daily Rate + Refundable Deposit + 5% Service Fee (min ₱10) minus loyalty discount.

**Voice-Over:**
> "Finding the right equipment takes seconds. On the **Explore** tab, renters can search and filter by equipment category or by the exact dates they need.
>
> If location matters—like finding a tractor or cargo truck close to your barangay—renters can switch to the **Nearby Equipment Map**, inspect live pins around them, and tap straight into a listing.
>
> Inside a listing, you see real photos, the daily rate, and the exact pickup pin on the map. When you open the booking calendar, you’re looking at live availability—any dates blocked by the owner or already reserved by another renter are automatically disabled.
>
> Before submitting, PaDaro shows a completely transparent breakdown: the rental rate, the refundable security deposit, our 5% service fee with a ten-peso minimum, and any loyalty discount automatically applied. One tap submits the request to the owner."

---

### ACT 4: Owner Experience — AI Listing, Calendar & Conflict-Free Approval (`2:20 – 3:35`)

**On-Screen Actions:**
1. Tap the **Owner** tab on the floating bottom navigation bar.
2. Tap **Add Listing**:
   - Select the pre-staged equipment photo from the gallery.
   - Tap the **AI Photo Description** button (`describe-listing-photo` Edge Function) and show the auto-drafted listing text.
   - Set the category, daily rental rate, **Pickup Map Pin**, and **Blocked Dates** on the owner calendar.
3. Switch to **Incoming Requests**:
   - Open the pending request submitted in Act 3.
   - Point out the **Borrower Indicators** (past completed rentals and renter rating).
   - Tap **Approve**.

**Key Callouts:**
- AI Photo Description lowers friction for busy equipment owners.
- Database-level double-booking prevention: PostgreSQL `btree_gist` exclusion constraints + pessimistic row locking (`FOR UPDATE`) inside the approval transaction.

**Voice-Over:**
> "Now let’s switch to the **Owner** tab. Putting idle machinery to work is designed to be effortless. When an owner adds a new listing and uploads a photo, they can tap our **AI Photo Description** tool—powered by a Supabase Edge Function—which inspects the photo and drafts a clear listing description automatically.
>
> From there, the owner sets the daily rate, drops the exact pickup pin on the map, and blocks off any personal maintenance or harvest dates they don’t want booked.
>
> When a rental request comes in, the owner sees the requester’s verified profile and borrower rating indicators right on the card. And here is one of our most important engineering safeguards: when the owner taps **Approve**, the approval runs inside a single PostgreSQL transaction using **pessimistic row locking** and **`btree_gist` exclusion constraints**. Even if two renters request overlapping dates and the owner taps approve simultaneously, the database strictly rejects the conflict—making double-bookings mathematically impossible."

---

### ACT 5: Handover Pass, PayMongo GCash, Chat, Return Proof & Freed-Date Offers (`3:35 – 5:05`)

**On-Screen Actions:**
1. Tap the **Activity** tab: show the **Rental / Owner Dashboard Summary** card (Active rentals, PayMongo due, Overdue alerts, Rental volume).
2. Open the approved booking’s **Handover Pass**:
   - Tap **Pay Deposit** → show the **PayMongo GCash** checkout flow → return showing **Deposit Paid** (verified by signed webhook).
   - Open **Booking Chat** and send a quick pickup message.
   - Show the **Pickup Action Popup** (quick actions when pickup day arrives: Release, Message, View Pass).
3. As **Owner**, tap **Mark Released** (status updates to released with due date tracking).
4. As **Renter**, upload **Return Proof Photos** from the gallery.
5. As **Owner**, tap **Mark Returned** (mention **Early Return** + **Freed-Date Offers** to waitlisted renters) and submit a **Renter Rating**.
6. Briefly show **Request History** and the **Notifications** bell (categorized in-app alerts, FCM push notifications, and email notifications).

**Key Callouts:**
- End-to-end Handover Pass lifecycle: Approved → PayMongo GCash Deposit Paid → Released → Return Proof Photos → Returned & Rated.
- Smart schedule recovery: stale requests auto-expire, and early returns/cancellations trigger **Freed-Date Offers** via bottom sheet.

**Voice-Over:**
> "Once approved, everything moves into the **Activity** tab and the **Handover Pass**—our single source of truth from payment to return.
>
> First, the renter pays the refundable GCash deposit and service fee through **PayMongo**. Our signed webhook verifies the payment automatically and updates the pass in real time. Both sides can coordinate pickup details inside the built-in **Booking Chat**, and on pickup day, PaDaro surfaces a **Pickup Action Popup** so the owner can mark the item released in one tap.
>
> When the job is done, the renter uploads **Return Proof Photos** documenting the machine’s condition before the owner marks it **Returned** and submits a **Renter Rating** that builds the renter’s reputation.
>
> And we even handle real-world schedule changes smartly: stale unapproved requests expire automatically, and if an equipment unit is returned early or a booking is cancelled, PaDaro can send an **Early-Date Offer** notification to the next renter in line—letting them accept the newly freed dates in a single bottom sheet. Every state change also triggers categorized in-app notifications, push alerts, and email updates."

---

### ACT 6: Farm Jobs Marketplace & Job Chat (`5:05 – 5:50`)

**On-Screen Actions:**
1. Tap the **Jobs** tab on the bottom navigation bar.
2. Scroll through the 6 task type filter chips: `Equipment operator`, `Cultivating`, `Harvesting`, `Planting`, `Weeding`, `Hauling`.
3. Open a Farm Job card showing location pin, date range, and flexible pay unit (`Per day`, `Per hectare`, `Per sack`, or `Fixed total`).
4. Tap **Apply** (or show applicant list on a posted job) and open **Job Chat**.

**Key Callouts:**
- Solves both sides of the harvest bottleneck: equipment *and* skilled labor.
- 6 agricultural task categories and 4 real-world pay units (`Per day`, `Per hectare`, `Per sack`, `Fixed total`).

**Voice-Over:**
> "Equipment alone doesn’t finish a harvest—you also need skilled people. That’s why PaDaro includes a built-in **Farm Jobs Marketplace** right on the **Jobs** tab.
>
> Farm owners and contractors can post seasonal work across six core categories: **Equipment Operator, Cultivating, Harvesting, Planting, Weeding, and Hauling**. Because agricultural pay isn’t one-size-fits-all, postings support real local pay units—**per day, per hectare, per sack, or a fixed total**.
>
> Verified local workers can filter by task, inspect the job’s location and schedule, apply in one tap, and coordinate directly with the poster inside **Job Chat**."

---

### ACT 7: Gamification (EXP & Trust Points), Wallet & Account Controls (`5:50 – 6:50`)

**On-Screen Actions:**
1. Open **Profile → Rewards / Achievements**:
   - Show the **EXP progress bar**, onboarding quests, unlockable badges, and **Trust Points**.
   - Highlight the level tiers: Level 1 → *Active Member* (5% off) → *Community Builder* (10% off) → *PaDaro Champion* (15% off deposits & rental fees).
2. Open **Wallet**:
   - Show the live peso balance and the combined **Wallet & Trust Points Ledger**.
   - Tap **Top Up** → show PayMongo GCash presets (`₱100` to `₱50,000`).
   - Tap **Withdraw** → select **GCash** or **Maya**, enter amount, and show payout request tracking.
3. Briefly scroll to **Legal & Account Deletion** in Profile to show in-app Terms, Privacy Policy, and self-service Account Deletion.

**Key Callouts:**
- Loyalty incentives: up to 15% off deposits and rental fees at *PaDaro Champion*.
- Full wallet loop: PayMongo GCash top-ups + GCash/Maya withdrawals + automated storage cleanup on account deletion.

**Voice-Over:**
> "To reward reliability and keep equipment coming back on time, PaDaro features a built-in reputation and rewards system. Completing verified bookings, returning gear on time, and finishing milestones earn **EXP** and spendable **Trust Points**.
>
> As users level up—from *Active Member* to *Community Builder* and all the way to **PaDaro Champion**—they automatically unlock up to a **15% discount** on deposits and rental fees.
>
> Inside the **Wallet**, users can see their peso balance and full transaction ledger. Renters can top up via PayMongo GCash, while equipment owners can withdraw their rental earnings directly to **GCash or Maya**. Users also have full access to legal policies and self-service **Account Deletion** right from their profile, with automated storage cleanup on the backend."

---

### ACT 8: Moderator Web Portal (`/moderator`) (`6:50 – 7:35`)

**On-Screen Actions:**
1. Switch to **Browser Tab 1 (`/moderator`)**.
2. Click **ID Queue**: open a pending resident’s ID preview modal (loaded via a 5-minute signed URL) and click **Verify ID** (or show Reject with notes).
3. Click **Listing Queue**: inspect a pending equipment listing’s photos, category, and rate, and click **Approve**.
4. Briefly show **Watchlist** (overdue/flagged accounts) and **Farm Jobs** oversight.

**Key Callouts:**
- Database-enforced Role-Based Access Control separates Moderator duties from System Admin privileges.
- 5-minute signed URLs ensure private IDs are never exposed publicly.

**Voice-Over:**
> "Behind the mobile app is our React and Vite web operations platform—split strictly by database-enforced **Role-Based Access Control** into two portals: **Moderator** and **Admin**.
>
> Here in the **Moderator Portal**, community moderators handle day-to-day trust and safety without needing full system-admin privileges. In the **ID Queue**, they inspect government IDs using short-lived, private signed URLs and approve or reject accounts—automatically emailing and notifying the user.
>
> In the **Listing Queue**, moderators verify equipment photos and rates before listings go live. They also have a **Watchlist** to stay ahead of overdue rentals and a **Farm Jobs** view to keep job postings clean and legitimate."

---

### ACT 9: Admin Web Portal (`/admin`) (`7:35 – 8:35`)

**On-Screen Actions:**
1. Switch to **Browser Tab 2 (`/admin/overview`)**.
2. **Business Overview:** Point to live KPI cards and interactive charts.
3. **System Health:** Show live mobile & web telemetry, response timings, and error tracking.
4. **Notifications & Email:** Show email delivery queue and logs.
5. **Accounts & Team:** Show role management (Admin / Moderator / Resident), account activation, **Withdrawal Requests Panel** (GCash/Maya payouts), and **Account Deletion Requests Panel**.
6. **Transactions:** Filter by status (deposit paid, released, returned, overdue) and click **Export CSV**.

**Key Callouts:**
- Complete operational visibility: KPIs, System Health telemetry, email delivery logs, payout approvals, and one-click CSV export.

**Voice-Over:**
> "For platform operators, the **Admin Portal** provides full business and technical visibility.
>
> **Business Overview** surfaces live marketplace KPIs and visual charts so operators can track rental volume and adoption at a glance. **System Health** monitors real-time telemetry, load timings, and error reports from both the Flutter app and web portals.
>
> Under **Notifications & Email**, admins can audit automated email delivery. In **Accounts & Team**, they manage user roles, review **GCash and Maya withdrawal requests**, and process **account deletion requests** cleanly.
>
> Finally, the **Transactions** view tracks every deposit, service fee, pickup, return, and overdue record—with one-click **CSV Export** for accounting and reporting."

---

### ACT 10: Architecture, Security & Closing (`8:35 – 9:20`)

**On-Screen Actions:**
1. Stay on the **Admin Portal** or switch to a clean closing slide with the PaDaro logo and *"Mag-PaDaro ta."*

**Key Callouts:**
- Stack: Flutter + React/Vite + Supabase (PostgreSQL 17).
- Security: Least-privilege RLS, private storage buckets, signed PayMongo webhooks, 10 Edge Functions, scheduled database jobs.

**Voice-Over:**
> "To tie it all together technically: PaDaro runs on **Flutter** for mobile, **React and Vite** for our Moderator and Admin web portals, and **Supabase with PostgreSQL 17** for the backend.
>
> Every table is protected by least-privilege **Row Level Security**, sensitive IDs live in private storage buckets, payments are verified via signed **PayMongo webhooks**, and ten **Edge Functions** plus scheduled database jobs handle OTP emails, AI listing descriptions, push notifications, request expiry, freed-date offers, and automated storage cleanup.
>
> PaDaro turns idle machinery into income, connects farmers with reliable gear and skilled labor, and enforces trust at every step. Built in Bukidnon, ready for the Philippines—**Mag-PaDaro ta.** Thank you, and we’re happy to take your questions."

---

## 4. 3-Minute Pitch Cut Guide

If you only have **3 minutes** (for a hackathon, investor pitch, or capstone lightning round), follow this compressed sequence:

| Beat | What to Show | Target Time |
| :--- | :--- | :--- |
| **1. Hook** | Title / Splash screen — Bukidnon problem + PaDaro vision (Act 1) | `0:00 – 0:20` |
| **2. Trust & Explore** | Instant Explore + Nearby Map + Verified ID badge (Acts 2–3) | `0:20 – 0:50` |
| **3. Owner & Zero Double-Booking** | AI Photo Description + Approve request with DB date-lock (Act 4) | `0:50 – 1:25` |
| **4. Handover Pass & PayMongo** | PayMongo GCash deposit → Chat → Return Proof → Rating (Act 5) | `1:25 – 2:05` |
| **5. Farm Jobs + Rewards & Wallet** | 6 task types + *PaDaro Champion* 15% off + GCash/Maya payout (Acts 6–7) | `2:05 – 2:35` |
| **6. Web Ops & Close** | Moderator ID Queue + Admin Analytics/CSV + *"Mag-PaDaro ta."* (Acts 8–10) | `2:35 – 3:00` |

---

## 5. Live Demo Contingency & Q&A Cheat Sheet

- **“What if two people book the same tractor at the exact same second?”**  
  PostgreSQL `btree_gist` exclusion constraints combined with pessimistic row locking (`FOR UPDATE`) inside the approval RPC ensure only one booking can commit for overlapping dates.
- **“How do you protect users’ government IDs?”**  
  IDs are uploaded to a private Supabase Storage bucket (`resident-ids`) protected by RLS. Moderators and Admins only view them through temporary 5-minute signed URLs, and deleted accounts trigger automated storage cleanup.
- **“How does PaDaro make money?”**  
  A transparent **5% service fee (minimum ₱10)** on rentals, paired with loyalty tier discounts (up to **15% off** at *PaDaro Champion*) to encourage repeat verified usage.
- **“What if the internet drops mid-demo?”**  
  On the mobile Sign-In screen, tap **Enter sample preview** to walk through Explore, date availability, and owner overlap checks completely offline.
