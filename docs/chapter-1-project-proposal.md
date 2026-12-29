# SAN ISIDRO COLLEGE OF MALAYBALAY BUKIDNON, INC.
### School of Information Technology

---

## Development of PaDaro: A Web and Mobile-Based Heavy Equipment, Farm Machinery, and Vehicle Rental Management System for Bukidnon

A Project Proposal  
Presented to the Faculty of  
San Isidro College of Malaybalay Bukidnon, Inc.  
School of Information Technology  

In Partial Fulfillment of the Requirements for the Subjects  
**Application Development and Emerging Technologies**  
**System Integration Architecture**  
**Database Management System**  

**Prepared by:**  
FLORES, Bryan  
NONAN, Greco  
RAPSING, Kurt Vhasti  
SIOCO, Dave Karl  

**December 29, 2026**

---

# CHAPTER I

## THE PROBLEM AND ITS SETTING

### I. Rationale

Agricultural production, commodity trading, and local infrastructure development in Bukidnon depend heavily on specialized assets such as combine harvesters, tractors, cargo trucks, concrete mixers, and industrial generators. Because these high-value machines and vehicles require substantial capital investment, purchasing and maintaining them outright is economically impractical for individual farmers, small contractors, and seasonal traders who only need them for specific harvest windows, hauling runs, or project phases. At the same time, equipment owners frequently leave machinery and vehicles idle between peak seasons. Localized equipment rental therefore serves as a practical mechanism for both expanding access to productive machinery and generating return on underutilized assets.

Across Bukidnon, however, the process of sourcing and renting heavy equipment, farm machinery, and vehicles remains largely fragmented and informal. Renters typically rely on word-of-mouth referrals, personal contacts, or unverified social media posts to inquire about equipment availability, daily rental rates, pickup locations, and operator or hauling arrangements. Without a centralized digital platform, both equipment owners and renters face recurring operational bottlenecks: unverified counterparties, double-booked schedules, unclear deposit and payment terms, lack of documented handover and return conditions, and difficulty coordinating agricultural labor alongside machinery rentals.

This study initially began as **HULAM**, a small-scale, barangay-level tool and equipment borrowing and rental concept scoped to Barangay 10, Malaybalay City, Bukidnon. During the proposal review, the academic panel recommended expanding beyond small household tool lending and a single-barangay boundary to address higher-value, higher-impact rentals—such as farm machinery, heavy equipment, commercial vehicles, and generators—across a broader provincial market. In response to the panel's recommendation, the researchers pivoted and engineered **PaDaro** (*"Mag-PaDaro ta."*), a web and mobile-based rental marketplace launching in Bukidnon and architected to scale across the Philippines.

PaDaro is implemented as a multi-surface cloud platform comprising a **Flutter mobile application** (targeting Android and iOS) for renters, equipment owners, and farm job posters; a role-separated **React and Vite web portal** for platform moderators and system administrators; and a **Supabase (PostgreSQL 17)** backend enforcing Row Level Security (RLS), pessimistic row-level locking to prevent concurrent double-bookings, private media storage, automated scheduled jobs, and Deno Edge Functions. Through the five-tab mobile interface (`Explore`, `Jobs`, `Listings`, `Activity`, and `Profile`), users can browse verified listings and nearby pickup pins on an interactive MapLibre map, coordinate agricultural and hauling tasks in the Farm Jobs marketplace, manage listings with AI-assisted photo descriptions, and complete structured bookings via a Handover Pass backed by PayMongo GCash refundable deposits, a 5% (minimum ₱10) service fee, return proof photos, booking chat, an on-app wallet, and Firebase Cloud Messaging (FCM) push notifications.

It is noted transparently that **no pre-development field interviews have been conducted** prior to this documentation. Instead, the initial system requirements and scope were established from observed provincial agricultural and construction rental challenges together with the panel's formal recommendation to target larger equipment and a wider geographic scope. Empirical user feedback and formal system validation will be gathered through planned User Acceptance Testing (UAT) and usability evaluation among target renters, equipment owners, and administrators in Bukidnon.

---

### II. Theoretical–Conceptual Framework

This study is theoretically anchored on the **Technology Acceptance Model (TAM)** formulated by Davis (1989). TAM posits that an individual's behavioral intention to adopt and use an information system is primarily governed by two cognitive determinants: **Perceived Usefulness (PU)**—the degree to which a user believes the system enhances transaction efficiency and asset management—and **Perceived Ease of Use (PEOU)**—the degree to which the user expects the system to be intuitive and free of effort. Within PaDaro, TAM provides the evaluative lens for assessing whether Bukidnon renters, equipment owners, and agricultural workers find the mobile application valuable and straightforward for managing high-value rentals, and whether moderators and administrators can efficiently oversee verification queues, listings, and transactions on the web portal. Complementing TAM, software quality is evaluated against **ISO/IEC 25010** quality characteristics, particularly functional suitability, reliability, security, and usability.

To operationalize the engineering, iterative refinement, and evaluation of the platform, the study adopts the **Input–Process–Output (IPO) Model** integrated with the **Prototyping Software Development Life Cycle (SDLC)** methodology.

```mermaid
flowchart LR
  subgraph INPUT["INPUT"]
    I1["Panel Scope Recommendation (Pivot from HULAM to PaDaro)"]
    I2["Provincial Equipment Rental & Farm Job Pain Points"]
    I3["Technical & Database Specs (Flutter, React, Supabase PostgreSQL 17)"]
    I4["Security & Payment Rules (RLS, Pessimistic Locking, PayMongo GCash)"]
    I5["Evaluation Criteria (TAM & ISO/IEC 25010)"]
  end

  subgraph PROCESS["PROCESS (Prototyping SDLC)"]
    P1["1. Requirements Analysis & Scope Refinement"]
    P2["2. Architecture, Database & UI/UX Design"]
    P3["3. Iterative Prototype & Module Implementation"]
    P4["4. Automated Testing & UAT Evaluation"]
    P5["5. Refinement & Operational Hardening"]
    P1 --> P2 --> P3 --> P4 --> P5
    P5 -.->|Feedback Loop| P2
  end

  subgraph OUTPUT["OUTPUT"]
    O1["Functional PaDaro Ecosystem"]
    O2["Flutter Mobile App (Explore, Jobs, Listings, Activity, Profile)"]
    O3["Role-Separated Web Portal (/moderator & /admin)"]
    O4["Hardened Supabase Backend (64 Migrations, 10 Edge Functions)"]
    O5["UAT & System Evaluation Results (TAM & ISO/IEC 25010)"]
  end

  INPUT --> PROCESS --> OUTPUT
```

*Figure 1. Theoretical–Conceptual Framework of the Study*

As illustrated in Figure 1, the **Input** block comprises the panel's recommendation to expand from HULAM to PaDaro, the identified operational pain points in provincial equipment rentals and farm labor coordination, the technical specifications across mobile, web, and cloud database layers, security and payment requirements, and the TAM and ISO/IEC 25010 evaluation standards.

The **Process** block executes the **Prototyping SDLC Model** through iterative engineering and verification cycles:

1. **Requirements Analysis and Scope Refinement:** Defining rent-only marketplace rules, multi-role access control, equipment categories, Farm Jobs workflows, and payment/deposit gates based on the expanded Bukidnon scope.
2. **Architecture, Database, and UI/UX Design:** Designing the relational PostgreSQL schema, Row Level Security policies, pessimistic locking mechanisms, five-tab mobile navigation, and Moderator/Admin web views.
3. **Iterative Prototype and Module Implementation:** Developing the Flutter client, React + Vite web portal, Deno Edge Functions, and `pg_cron` background jobs in modular increments.
4. **Automated Testing and UAT Evaluation:** Running unit, widget, SQL concurrency, Playwright, and Maestro tests, followed by planned User Acceptance Testing with selected Bukidnon stakeholders to measure Perceived Usefulness, Perceived Ease of Use, and functional suitability.
5. **Refinement and Operational Hardening:** Addressing edge cases, storage cleanup, webhook signature verification, and usability adjustments prior to deployment.

The **Output** block represents the completed, synchronized **PaDaro** ecosystem—consisting of the Flutter mobile application, the Moderator and Admin web portal, and the Supabase backend—alongside empirical evaluation results from planned UAT.

---

### III. Statement of the Problem

This study aims to design, develop, and evaluate **PaDaro: A Web and Mobile-Based Heavy Equipment, Farm Machinery, and Vehicle Rental Management System for Bukidnon**. Specifically, it seeks to answer the following questions:

1. How can the mobile application and authentication architecture be designed to support multi-method account access, government ID verification, and structured cataloging of heavy equipment, farm machinery, vehicles, and generators with photos, AI-assisted descriptions, daily rental rates, pickup coordinates, and owner-blocked dates?
2. How can equipment discovery and labor coordination be engineered within the mobile client to support category and date-range filtering, synchronized MapLibre geolocation views, and a Farm Jobs marketplace alongside non-conflicting rental request submissions?
3. How can the PostgreSQL database and backend business logic be architected to enforce least-privilege Row Level Security, prevent concurrent double-bookings through pessimistic row locking and inclusive date-range checks, and automate stale request expiry and pickup-due notifications?
4. How can end-to-end transaction lifecycles and administrative oversight be integrated through a mobile Handover Pass (PayMongo GCash refundable deposits, 5% minimum ₱10 service fees, return proof photos, booking chat, on-app wallet, and FCM push notifications) synchronized with role-separated Moderator and System Administrator web portals?
5. How does the developed PaDaro system perform when evaluated by selected Bukidnon renters, equipment owners, and system/IT administrators in terms of functional suitability, reliability, security, and usability based on ISO/IEC 25010 and TAM metrics?

---

### IV. Objectives of the Study

#### General Objective

To design, develop, and evaluate **PaDaro**, a web and mobile-based heavy equipment, farm machinery, vehicle, and generator rental management system for Bukidnon that centralizes asset discovery, enforces conflict-free bookings and verified handovers, supports Farm Jobs coordination, and provides role-separated administrative oversight.

#### Specific Objectives

Specifically, the study aims to:

1. Develop a secure Flutter mobile module supporting email/password, Email OTP, and OAuth authentication, moderator-reviewed government ID verification, and equipment listing management with photo uploads, AI-assisted photo descriptions, daily ₱ rates, MapLibre pickup pins, and owner-blocked date schedules.
2. Implement responsive discovery and coordination features in the mobile application, including category and date-range filters, a synchronized Nearby Equipment and Jobs map, a Farm Jobs marketplace with job chat, and conflict-checked rental request submissions.
3. Engineer a PostgreSQL 17 backend on Supabase featuring Row Level Security (RLS), pessimistic locking on booking approvals to eliminate overlapping reservations across active bookings and blocked dates, private Storage buckets, and `pg_cron` scheduled jobs.
4. Build an integrated transaction and oversight workflow consisting of a mobile Handover Pass (PayMongo GCash refundable deposit and 5% minimum ₱10 service fee checkout, pickup action sheets, return proof photos, booking chat, freed-date offers, renter ratings, on-app wallet with GCash/Maya withdrawals, and FCM push notifications) alongside React + Vite Moderator (`/moderator/*`) and Admin (`/admin/*`) web portals with analytics and CSV export.
5. Evaluate the functional suitability, reliability, security, and usability of the PaDaro mobile and web system through automated testing and planned User Acceptance Testing (UAT) with selected renters, equipment owners, and administrators in Bukidnon.

---

### V. Hypothesis

Because this study follows an Applied Software Engineering and Capstone design methodology centered on system architecture, implementation, concurrency safety, and user acceptance evaluation rather than experimental group comparison, no formal statistical null hypothesis is proposed.

---

### VI. Significance of the Study

The development and deployment of PaDaro is expected to benefit the following stakeholders:

- **Farmers, Traders, and Contractors (Renters):** Provides a centralized, verified digital marketplace to locate and book tractors, combine harvesters, cargo trucks, concrete mixers, and generators across Bukidnon with transparent daily rates, live availability, and structured handover tracking.
- **Equipment, Machinery, and Vehicle Owners:** Enables owners to monetize idle high-value assets safely through government-ID-verified renters, conflict-free booking approvals, refundable PayMongo GCash deposits, return proof documentation, and an on-app wallet with withdrawal tracking.
- **Agricultural Workers and Equipment Operators:** Offers a dedicated Farm Jobs marketplace to discover, apply for, and coordinate harvesting, hauling, and equipment-operation work directly within the same mobile ecosystem.
- **Platform Moderators and System Administrators:** Equips staff with role-separated web portals (`/moderator/*` and `/admin/*`) to verify government IDs, review equipment listings, monitor watchlists, manage wallet withdrawals and account deletions, and export formula-safe transaction reports.
- **The Researchers:** Allows the team to apply full-stack mobile and web engineering, database concurrency control, cloud security, and payment/notification integration to a practical provincial problem.
- **Future Researchers:** Serves as an architectural and database reference for future capstone teams building multi-sided rental marketplaces, geospatial discovery tools, or PostgreSQL concurrency-safe booking systems.

---

### VII. Scope and Delimitation

This study covers the architectural design, full-stack development, automated verification, and planned user-acceptance evaluation of the **PaDaro** web and mobile ecosystem.

The implemented system features are delimited to:

- **User Management and ID Verification:** Multi-method authentication (email/password, Email OTP via Resend, Google/Facebook OAuth), legal consent tracking, and moderator-reviewed government ID verification stored in a private bucket (`resident-ids`). Unverified users may browse listings, while renting and listing require ID approval.
- **Equipment Cataloging and AI Descriptions:** Rent-only listings for farm machinery, heavy equipment, vehicles, and generators with compressed photo uploads (`equipment-photos`), AI-assisted photo descriptions via NVIDIA Vision, daily ₱ rental rates, MapLibre pickup coordinates, and owner-blocked dates.
- **Discovery, Nearby Map, and Farm Jobs:** Category and inclusive date-range filtering, synchronized Nearby Equipment & Jobs map state, and a Farm Jobs marketplace with in-app job chat.
- **Conflict-Free Booking Engine:** Database-enforced pessimistic row locking and inclusive date-range overlap checks preventing concurrent double-bookings, supplemented by automated `pg_cron` expiry for stale requests and freed-date offers.
- **Handover Pass, Payments, and Wallet:** PayMongo GCash checkout for refundable deposits and a 5% (minimum ₱10) service fee, pickup-due reminders and action sheets, return proof photos (`return-proofs`), booking chat, renter ratings, EXP/Trust Points, and an on-app wallet supporting PayMongo GCash top-ups and admin-processed GCash/Maya withdrawals.
- **Role-Separated Web Portal:** Moderator workspace (`/moderator/*`) for ID verification, listing approval, watchlist, and Farm Jobs moderation; and System Administrator portal (`/admin/*`) for business analytics, system health telemetry, notifications, account lifecycle/deletions, withdrawals, and transaction CSV export.
- **Notifications and Account Lifecycle:** In-app notifications, queued email delivery via Resend, FCM push notifications, and self-service account deletion requests with durable Storage cleanup.

**Geographic and Operational Delimitations:**

Geographically, the initial launch and planned User Acceptance Testing (UAT) are delimited to selected renters, equipment owners, and administrators within **Bukidnon**, while the cloud architecture is designed to scale across the Philippines. Unlike the earlier HULAM concept, PaDaro operates strictly as a **rent-only marketplace** and does not support free neighbor-to-neighbor borrowing.

Digital payments in this version are limited to **PayMongo GCash** checkouts (for refundable deposits, the 5% minimum ₱10 platform service fee, and wallet top-ups) and **admin-processed GCash or Maya withdrawals**; credit-card financing, equipment insurance underwriting, and third-party heavy-haulage logistics dispatch are outside the scope of this current version. Furthermore, because no pre-development field interviews were conducted, empirical user data will be collected exclusively during the planned UAT and evaluation phase.

---

### VIII. Definition of Terms

The following terms are defined operationally as used in this study:

1. **PaDaro.** Refers to the web and mobile-based heavy equipment, farm machinery, vehicle, and generator rental management system (*"Mag-PaDaro ta."*) developed for Bukidnon and scalable nationwide.
2. **Mobile Application.** Refers to the Flutter-based client application (`com.padaro.app`) for Android and iOS used by renters, equipment owners, and farm workers to browse listings, post equipment or Farm Jobs, and manage bookings.
3. **Admin and Moderator Web Portal.** Refers to the React + Vite browser-based staff application (`admin-web/`) providing role-separated workspaces for Moderators (`/moderator/*`) and System Administrators (`/admin/*`).
4. **Heavy Equipment and Farm Machinery Rental.** Refers to the paid, temporary use of agricultural machinery, construction equipment, commercial vehicles, or generators for an agreed inclusive date range and daily ₱ rate.
5. **Equipment Owner.** Refers to an ID-verified registered user who lists equipment, sets daily rental rates and blocked dates, approves or declines requests, and manages handovers and returns.
6. **Renter.** Refers to an ID-verified registered user who searches available listings, submits rental requests, pays required deposits/fees, and returns rented equipment.
7. **Equipment Listing.** Refers to a published or pending equipment record containing photos, category, description, daily ₱ rate, pickup coordinates, and availability schedule.
8. **Government ID Verification.** Refers to the process where a user uploads a government-issued ID to private storage for Moderator approval before unlocking renting or listing privileges.
9. **Rental Request.** Refers to a formal booking submission made by a renter for a specific listing and inclusive date range, subject to owner approval and conflict checks.
10. **Pessimistic Locking.** Refers to the PostgreSQL transaction-level row locking mechanism used during booking approval to serialize concurrent requests and prevent double-booking overlapping dates.
11. **Handover Pass.** Refers to the mobile workflow tracking a confirmed booking through PayMongo GCash deposit/fee settlement, scheduled pickup, active rental, return proof photo submission, and completion.
12. **Refundable Deposit and Service Fee.** Refers to the PayMongo GCash checkout components collected for a booking, consisting of a refundable security deposit and a 5% platform service fee (minimum ₱10).
13. **Farm Jobs Marketplace.** Refers to the in-app `Jobs` module where users post, discover on the map, apply to, and chat about agricultural and hauling jobs.
14. **On-App Wallet.** Refers to the user's in-app balance ledger supporting PayMongo GCash top-ups, rental/earning credits, and admin-processed GCash or Maya withdrawals.
15. **Functional Suitability.** Refers to the degree to which PaDaro's mobile, web, and backend features operate accurately and completely according to specifications during testing.
16. **Perceived Ease of Use (PEOU).** Refers to how effortlessly users can navigate, understand, and complete rental, job, or administrative workflows in PaDaro.

---

### IX. References

Davis, F. D. (1989). Perceived usefulness, perceived ease of use, and user acceptance of information technology. *MIS Quarterly*, 13(3), 319–340. https://doi.org/10.2307/249008

International Organization for Standardization. (2011). *Systems and software engineering — Systems and software Quality Requirements and Evaluation (SQuaRE) — System and software quality models* (ISO/IEC Standard No. 25010:2011).
