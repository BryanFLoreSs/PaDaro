/**
 * PaDaro Demo Video Storyboard Data
 * Derived from docs/demo-video-storyboard.md
 */

export const SCENES = [
  {
    id: 'scene-01',
    number: '01',
    tag: 'The Hook',
    title: 'Put Idle Equipment to Work',
    subtitle: 'Connecting Bukidnon equipment owners with farmers, contractors, and traders.',
    narration:
      'Across Bukidnon, valuable machinery and tools sit idle while farmers, contractors, and traders struggle to find reliable rentals when they need them most. Meet PaDaro, the equipment and farm services marketplace built to put idle gear to work.',
    callouts: ['Mag-PaDaro ta.', 'Equipment & Machinery', 'Vehicles & Tools'],
    layout: 'phone',
    beats: [
      {
        kind: 'hook-problem',
        badge: 'THE GAP',
        caption: 'Idle equipment on one side. Urgent harvest & project deadlines on the other.',
      },
      {
        kind: 'splash',
        badge: 'PADARO MOBILE',
        caption: 'Mag-PaDaro ta. Equipment, machinery, vehicles, and tools in one place.',
      },
    ],
  },
  {
    id: 'scene-02',
    number: '02',
    tag: 'Verified Trust',
    title: 'Browse Instantly. Rent Safely.',
    subtitle: 'Fast sign-in and moderator-reviewed government ID verification.',
    narration:
      'Anyone can browse listings right away. To rent or list equipment, users verify with a government ID reviewed by a moderator, ensuring every booking starts with real-world accountability.',
    callouts: ['Email, Google & Facebook', 'Browse Instantly', 'Moderator-Reviewed IDs'],
    layout: 'phone',
    beats: [
      {
        kind: 'sign-in',
        badge: 'STEP 1 · SIGN IN',
        caption: 'Sign in with Email OTP, Google, or Facebook — and browse immediately.',
      },
      {
        kind: 'id-verify',
        badge: 'STEP 2 · VERIFICATION',
        caption: 'Upload a government ID to unlock renting, listing, and farm jobs.',
      },
    ],
  },
  {
    id: 'scene-03',
    number: '03',
    tag: 'Explore & Book',
    title: 'Find Gear & Book Open Dates',
    subtitle: 'Category filters, map pickup pins, live availability, and transparent fees.',
    narration:
      'Finding the right gear takes seconds. Filter by category or open dates, check the exact pickup pin on the map, and pick from live availability. Unavailable dates are blocked automatically. Review the transparent fee breakdown and send your request.',
    callouts: ['Live Availability Calendar', 'Map Pickup Pin', '5% Service Fee (Min ₱10)'],
    layout: 'phone',
    beats: [
      {
        kind: 'explore',
        badge: 'EXPLORE CATALOG',
        caption: 'Search & filter by category, rental rate, and available dates.',
      },
      {
        kind: 'detail-map',
        badge: 'PICKUP LOCATION',
        caption: 'Inspect equipment photos, daily rates, and the exact map pickup pin.',
      },
      {
        kind: 'date-picker',
        badge: 'SMART CALENDAR',
        caption: 'Blocked & reserved dates are disabled. Review the transparent fee breakdown.',
      },
    ],
  },
  {
    id: 'scene-04',
    number: '04',
    tag: 'Owner Workflow',
    title: 'AI Listing Drafts & Safe Approvals',
    subtitle: 'Snap a photo to draft descriptions and lock approved dates automatically.',
    narration:
      'Listing idle equipment is just as fast, even drafting descriptions straight from a photo. When a booking request arrives, approving it locks those dates at the database level, making double bookings impossible.',
    callouts: ['AI Photo Description', 'Owner Blocked Dates', 'Zero Double-Bookings'],
    layout: 'phone',
    beats: [
      {
        kind: 'add-listing',
        badge: 'MY LISTINGS · AI DRAFT',
        caption: 'Upload a photo and let AI draft the equipment description in seconds.',
      },
      {
        kind: 'owner-approve',
        badge: 'AUTO-LOCKED APPROVAL',
        caption: 'Approve requests safely — overlapping approvals are blocked automatically.',
      },
    ],
  },
  {
    id: 'scene-05',
    number: '05',
    tag: 'Handover & Return',
    title: 'Guided Handover Pass & GCash',
    subtitle: 'PayMongo refundable deposits, booking chat, return photos, and ratings.',
    narration:
      'Once approved, the Handover Pass guides both sides step by step. Pay the refundable GCash deposit via PayMongo, coordinate pickup in booking chat, track due dates, upload return proof photos, and rate the renter.',
    callouts: ['PayMongo GCash Deposit', 'In-App Booking Chat', 'Return Proof & Ratings'],
    layout: 'phone',
    beats: [
      {
        kind: 'paymongo',
        badge: 'PAYMONGO CHECKOUT',
        caption: 'Pay the refundable GCash security deposit & service fee securely.',
      },
      {
        kind: 'handover-chat',
        badge: 'HANDOVER PASS & CHAT',
        caption: 'Track release & due dates while coordinating pickup in booking chat.',
      },
      {
        kind: 'return-rating',
        badge: 'RETURN PROOF & RATING',
        caption: 'Attach return condition photos and rate the renter after handoff.',
      },
    ],
  },
  {
    id: 'scene-06',
    number: '06',
    tag: 'Farm Jobs',
    title: 'Hire Local Farm Workers',
    subtitle: 'Six agricultural task categories with flexible pay units and direct job chat.',
    narration:
      'PaDaro goes beyond equipment. Through the Farm Jobs marketplace, farm owners can post seasonal work, from equipment operators to harvesting and hauling, and connect directly with local workers.',
    callouts: ['6 Task Categories', 'Per Day / Ha / Sack / Fixed', 'Direct Job Chat'],
    layout: 'phone',
    beats: [
      {
        kind: 'farm-jobs-feed',
        badge: 'FARM JOBS MARKETPLACE',
        caption: 'Browse Equipment Operator, Cultivating, Harvesting, Planting, Weeding & Hauling.',
      },
      {
        kind: 'farm-jobs-apply',
        badge: 'APPLY & JOB CHAT',
        caption: 'Clear pay units (per day, hectare, sack, or fixed) with direct worker chat.',
      },
    ],
  },
  {
    id: 'scene-07',
    number: '07',
    tag: 'Rewards & Wallet',
    title: 'Earn Discounts & Cash Out',
    subtitle: 'EXP, Trust Points up to 15% off, and GCash or Maya wallet payouts.',
    narration:
      'Reliable renters earn EXP, Trust Points, and up to 15 percent fee discounts, while owners can withdraw their rental earnings directly to GCash or Maya.',
    callouts: ['PaDaro Champion (15% Off)', 'Trust Points & Badges', 'GCash & Maya Payouts'],
    layout: 'phone',
    beats: [
      {
        kind: 'rewards',
        badge: 'EXP & TRUST POINTS',
        caption: 'Unlock quests, badges, and up to 15% fee discounts at PaDaro Champion.',
      },
      {
        kind: 'wallet',
        badge: 'WALLET & WITHDRAWALS',
        caption: 'Track rental earnings and withdraw straight to GCash or Maya.',
      },
    ],
  },
  {
    id: 'scene-08',
    number: '08',
    tag: 'Operations & Outro',
    title: 'Role-Based Admin & Moderator Portals',
    subtitle: 'Dedicated web tools for ID verification, listing reviews, analytics, and CSV export.',
    narration:
      'Behind the scenes, role-separated Moderator and Admin web portals manage ID and listing reviews, real-time analytics, and transaction exports. Built in Bukidnon, ready for the Philippines. Mag-PaDaro ta.',
    callouts: ['Moderator Queues', 'Admin Analytics & CSV', 'padaro.vercel.app'],
    layout: 'mixed',
    beats: [
      {
        kind: 'moderator-web',
        badge: 'WEB PORTAL · /moderator',
        caption: 'Moderators review government IDs, new listings, and account watchlists.',
      },
      {
        kind: 'admin-web',
        badge: 'WEB PORTAL · /admin',
        caption: 'Admins monitor KPIs, system health, and export CSV transaction ledgers.',
      },
      {
        kind: 'outro',
        badge: 'MAG-PADARO TA.',
        caption: 'Built in Bukidnon. Ready for the Philippines. — padaro.vercel.app',
      },
    ],
  },
];
