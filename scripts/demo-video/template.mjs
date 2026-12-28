/**
 * Self-contained 1920x1080 HTML/CSS renderer for PaDaro Demo Video
 */

export function buildStageHtml(assets) {
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=1920, initial-scale=1.0" />
<title>PaDaro Demo Video Stage</title>
<style>
  @font-face {
    font-family: 'PlusJakartaSans';
    src: url('${assets.fonts.jakartaBold}') format('truetype');
    font-weight: 700;
  }
  @font-face {
    font-family: 'PlusJakartaSans';
    src: url('${assets.fonts.jakartaExtraBold}') format('truetype');
    font-weight: 800;
  }
  @font-face {
    font-family: 'Inter';
    src: url('${assets.fonts.interRegular}') format('truetype');
    font-weight: 400;
  }
  @font-face {
    font-family: 'Inter';
    src: url('${assets.fonts.interMedium}') format('truetype');
    font-weight: 500;
  }
  @font-face {
    font-family: 'Inter';
    src: url('${assets.fonts.interSemiBold}') format('truetype');
    font-weight: 600;
  }
  @font-face {
    font-family: 'Inter';
    src: url('${assets.fonts.interBold}') format('truetype');
    font-weight: 700;
  }

  :root {
    --stone: #F6F5F2;
    --stone-deep: #EAE7E0;
    --white: #FFFFFF;
    --charcoal: #1F2421;
    --muted: #5C635E;
    --orange: #B84111;
    --orange-soft: #F9E9E2;
    --forest: #1E4631;
    --sage: #1E6B4B;
    --sage-soft: #E5F3EC;
    --amber: #B45309;
    --amber-soft: #FEF3C7;
    --border: #E2DFD7;
  }

  * {
    box-sizing: border-box;
    margin: 0;
    padding: 0;
  }

  body {
    width: 1920px;
    height: 1080px;
    overflow: hidden;
    background: var(--stone);
    color: var(--charcoal);
    font-family: 'Inter', -apple-system, sans-serif;
    position: relative;
  }

  /* Subtle warm radial glow in background */
  .bg-glow {
    position: absolute;
    inset: 0;
    background:
      radial-gradient(circle at 12% 18%, rgba(184, 65, 17, 0.08), transparent 42%),
      radial-gradient(circle at 88% 82%, rgba(30, 70, 49, 0.08), transparent 45%);
    pointer-events: none;
  }

  /* Top Brand Bar */
  .topbar {
    position: absolute;
    top: 42px;
    left: 72px;
    right: 72px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    z-index: 10;
  }

  .brand-pill {
    display: flex;
    align-items: center;
    gap: 14px;
    background: var(--white);
    border: 1px solid var(--border);
    border-radius: 999px;
    padding: 10px 22px 10px 14px;
    box-shadow: 0 6px 20px rgba(31, 36, 33, 0.06);
  }

  .brand-pill img {
    width: 30px;
    height: 30px;
  }

  .brand-name {
    font-family: 'PlusJakartaSans', sans-serif;
    font-weight: 800;
    font-size: 22px;
    letter-spacing: -0.02em;
    color: var(--charcoal);
  }

  .scene-counter {
    display: flex;
    align-items: center;
    gap: 12px;
    background: var(--white);
    border: 1px solid var(--border);
    border-radius: 999px;
    padding: 10px 20px;
    font-size: 16px;
    font-weight: 600;
    color: var(--muted);
  }

  .scene-counter .dot {
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: var(--orange);
  }

  /* Main Split Stage */
  .stage {
    position: absolute;
    inset: 112px 72px 116px 72px;
    display: grid;
    grid-template-columns: 1.02fr 0.98fr;
    gap: 56px;
    align-items: center;
  }

  .stage.full-desktop {
    grid-template-columns: 0.72fr 1.28fr;
    gap: 44px;
  }

  .copy-col {
    display: flex;
    flex-direction: column;
    gap: 24px;
    padding-right: 12px;
  }

  .tag-pill {
    display: inline-flex;
    align-items: center;
    gap: 10px;
    align-self: flex-start;
    background: var(--orange-soft);
    color: var(--orange);
    font-weight: 700;
    font-size: 16px;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    padding: 10px 18px;
    border-radius: 999px;
  }

  .headline {
    font-family: 'PlusJakartaSans', sans-serif;
    font-weight: 800;
    font-size: 62px;
    line-height: 1.08;
    letter-spacing: -0.03em;
    color: var(--charcoal);
  }

  .stage.full-desktop .headline {
    font-size: 52px;
  }

  .subhead {
    font-size: 25px;
    line-height: 1.45;
    color: var(--muted);
    max-width: 680px;
  }

  .callouts {
    display: flex;
    flex-wrap: wrap;
    gap: 12px;
    margin-top: 8px;
  }

  .callout-chip {
    display: inline-flex;
    align-items: center;
    gap: 10px;
    background: var(--white);
    border: 1.5px solid var(--border);
    border-radius: 14px;
    padding: 12px 18px;
    font-size: 18px;
    font-weight: 600;
    color: var(--charcoal);
    box-shadow: 0 4px 12px rgba(31, 36, 33, 0.04);
  }

  .callout-chip .check {
    width: 22px;
    height: 22px;
    border-radius: 50%;
    background: var(--sage-soft);
    color: var(--sage);
    display: inline-flex;
    align-items: center;
    justify-content: center;
    font-size: 13px;
    font-weight: 800;
  }

  /* Visual Column */
  .visual-col {
    display: flex;
    align-items: center;
    justify-content: center;
    height: 100%;
    position: relative;
  }

  /* Phone Mockup */
  .phone-frame {
    width: 404px;
    height: 816px;
    background: #171918;
    border-radius: 52px;
    padding: 14px;
    box-shadow:
      0 32px 70px rgba(31, 36, 33, 0.24),
      0 0 0 2px rgba(255, 255, 255, 0.14) inset;
    position: relative;
    display: flex;
    flex-direction: column;
  }

  .phone-notch {
    position: absolute;
    top: 22px;
    left: 50%;
    transform: translateX(-50%);
    width: 112px;
    height: 26px;
    background: #171918;
    border-radius: 999px;
    z-index: 20;
  }

  .phone-screen {
    flex: 1;
    background: var(--stone);
    border-radius: 40px;
    overflow: hidden;
    display: flex;
    flex-direction: column;
    position: relative;
  }

  .phone-status {
    height: 44px;
    padding: 14px 24px 0;
    display: flex;
    justify-content: space-between;
    font-size: 13px;
    font-weight: 700;
    color: var(--charcoal);
    flex-shrink: 0;
  }

  .phone-body {
    flex: 1;
    padding: 14px 18px 18px;
    display: flex;
    flex-direction: column;
    gap: 12px;
    overflow: hidden;
  }

  .phone-nav {
    height: 62px;
    background: var(--white);
    border-top: 1px solid var(--border);
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    align-items: center;
    padding: 0 8px;
    flex-shrink: 0;
  }

  .nav-item {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 3px;
    font-size: 11px;
    font-weight: 600;
    color: var(--muted);
  }

  .nav-item.active {
    color: var(--orange);
  }

  .nav-dot {
    width: 20px;
    height: 4px;
    border-radius: 999px;
    background: transparent;
  }

  .nav-item.active .nav-dot {
    background: var(--orange);
  }

  /* Reusable UI Cards inside Phone */
  .app-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 4px 2px;
  }

  .app-title {
    font-family: 'PlusJakartaSans', sans-serif;
    font-weight: 800;
    font-size: 20px;
    color: var(--charcoal);
  }

  .badge-pill {
    padding: 5px 11px;
    border-radius: 999px;
    font-size: 12px;
    font-weight: 700;
  }

  .badge-orange { background: var(--orange-soft); color: var(--orange); }
  .badge-sage { background: var(--sage-soft); color: var(--sage); }
  .badge-amber { background: var(--amber-soft); color: var(--amber); }

  .card {
    background: var(--white);
    border: 1px solid var(--border);
    border-radius: 16px;
    padding: 14px;
    box-shadow: 0 4px 14px rgba(31, 36, 33, 0.04);
  }

  .btn-primary {
    background: var(--orange);
    color: var(--white);
    border-radius: 14px;
    padding: 13px 16px;
    font-weight: 700;
    font-size: 14px;
    text-align: center;
  }

  .btn-outline {
    background: var(--white);
    color: var(--charcoal);
    border: 1.5px solid var(--border);
    border-radius: 14px;
    padding: 11px 14px;
    font-weight: 600;
    font-size: 13px;
    text-align: center;
  }

  .chip-row {
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
  }

  .mini-chip {
    padding: 6px 11px;
    border-radius: 999px;
    font-size: 12px;
    font-weight: 600;
    background: var(--white);
    border: 1px solid var(--border);
    color: var(--charcoal);
  }

  .mini-chip.active {
    background: var(--orange);
    border-color: var(--orange);
    color: var(--white);
  }

  /* Desktop Browser Frame for Scene 8 */
  .browser-frame {
    width: 100%;
    max-width: 980px;
    height: 700px;
    background: var(--white);
    border: 1.5px solid var(--border);
    border-radius: 22px;
    overflow: hidden;
    box-shadow: 0 28px 65px rgba(31, 36, 33, 0.16);
    display: flex;
    flex-direction: column;
  }

  .browser-bar {
    height: 46px;
    background: #EFECE6;
    border-bottom: 1px solid var(--border);
    display: flex;
    align-items: center;
    padding: 0 18px;
    gap: 14px;
  }

  .traffic-lights {
    display: flex;
    gap: 7px;
  }

  .traffic-lights span {
    width: 11px;
    height: 11px;
    border-radius: 50%;
    background: #D5D0C5;
  }

  .url-bar {
    flex: 1;
    background: var(--white);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 6px 14px;
    font-size: 13px;
    font-weight: 600;
    color: var(--muted);
  }

  .browser-body {
    flex: 1;
    display: grid;
    grid-template-columns: 220px 1fr;
    background: var(--stone);
  }

  .web-sidebar {
    background: var(--charcoal);
    color: #EAE7E0;
    padding: 20px 14px;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  .web-nav-item {
    padding: 10px 12px;
    border-radius: 10px;
    font-size: 14px;
    font-weight: 600;
    color: #C7C3BA;
  }

  .web-nav-item.active {
    background: var(--orange);
    color: var(--white);
  }

  .web-main {
    padding: 24px;
    display: flex;
    flex-direction: column;
    gap: 16px;
  }

  /* Bottom Caption Bar */
  .caption-bar {
    position: absolute;
    bottom: 28px;
    left: 72px;
    right: 72px;
    background: rgba(31, 36, 33, 0.92);
    color: var(--white);
    border-radius: 18px;
    padding: 16px 26px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 24px;
    box-shadow: 0 14px 30px rgba(0, 0, 0, 0.16);
    z-index: 20;
  }

  .caption-badge {
    background: var(--orange);
    color: var(--white);
    font-size: 13px;
    font-weight: 800;
    letter-spacing: 0.06em;
    padding: 7px 14px;
    border-radius: 999px;
    white-space: nowrap;
  }

  .caption-text {
    flex: 1;
    font-size: 21px;
    font-weight: 500;
    line-height: 1.3;
  }

  .progress-dots {
    display: flex;
    gap: 8px;
  }

  .progress-dots span {
    width: 10px;
    height: 10px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.28);
  }

  .progress-dots span.active {
    width: 28px;
    background: var(--orange);
  }

  /* Full-screen Outro */
  .outro-overlay {
    position: absolute;
    inset: 0;
    background: linear-gradient(135deg, #1E4631 0%, #1F2421 58%, #3B1E11 100%);
    color: var(--white);
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 26px;
    z-index: 30;
    text-align: center;
  }

  .outro-logo {
    width: 112px;
    height: 112px;
    background: rgba(255, 255, 255, 0.08);
    border: 1.5px solid rgba(255, 255, 255, 0.18);
    border-radius: 28px;
    display: flex;
    align-items: center;
    justify-content: center;
  }

  .outro-logo img {
    width: 66px;
    height: 66px;
  }

  .outro-title {
    font-family: 'PlusJakartaSans', sans-serif;
    font-weight: 800;
    font-size: 74px;
    letter-spacing: -0.03em;
  }

  .outro-sub {
    font-size: 30px;
    color: #E2DFD7;
    max-width: 820px;
  }

  .outro-url {
    margin-top: 8px;
    background: var(--orange);
    color: var(--white);
    font-family: 'PlusJakartaSans', sans-serif;
    font-weight: 800;
    font-size: 24px;
    padding: 14px 32px;
    border-radius: 999px;
  }
</style>
</head>
<body>
  <div class="bg-glow"></div>

  <div class="topbar">
    <div class="brand-pill">
      <img src="${assets.images.glyphForest}" alt="PaDaro" />
      <span class="brand-name">PaDaro</span>
    </div>
    <div class="scene-counter" id="scene-counter">
      <span class="dot"></span>
      <span id="counter-text">Scene 01 / 08</span>
    </div>
  </div>

  <div class="stage" id="stage">
    <div class="copy-col" id="copy-col"></div>
    <div class="visual-col" id="visual-col"></div>
  </div>

  <div class="caption-bar" id="caption-bar">
    <span class="caption-badge" id="caption-badge">PADARO</span>
    <span class="caption-text" id="caption-text"></span>
    <div class="progress-dots" id="progress-dots"></div>
  </div>

  <div class="outro-overlay" id="outro-overlay" style="display:none;">
    <div class="outro-logo">
      <img src="${assets.images.glyphWhite}" alt="PaDaro" />
    </div>
    <div class="outro-title">Mag-PaDaro ta.</div>
    <div class="outro-sub">Equipment, machinery, vehicles, tools &amp; farm jobs — built in Bukidnon, ready for the Philippines.</div>
    <div class="outro-url">padaro.vercel.app</div>
  </div>

<script>
const ASSETS = ${JSON.stringify(assets.images)};

function phoneShell(bodyHtml, activeTab = 0) {
  const tabs = ['Explore', 'Requests', 'Owner', 'Jobs'];
  const navHtml = tabs.map((t, i) => \`
    <div class="nav-item \${i === activeTab ? 'active' : ''}">
      <div class="nav-dot"></div>
      <span>\${t}</span>
    </div>
  \`).join('');
  return \`
    <div class="phone-frame">
      <div class="phone-notch"></div>
      <div class="phone-screen">
        <div class="phone-status">
          <span>9:41</span>
          <span>5G · 100%</span>
        </div>
        <div class="phone-body">\${bodyHtml}</div>
        <div class="phone-nav">\${navHtml}</div>
      </div>
    </div>
  \`;
}

function renderVisual(beat) {
  switch (beat.kind) {
    case 'hook-problem':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Bukidnon Equipment Gap</span>
        </div>
        <div class="card" style="display:flex;gap:12px;align-items:center;">
          <img src="\${ASSETS.cutter}" style="width:74px;height:74px;object-fit:cover;border-radius:12px;" />
          <div>
            <div style="font-weight:700;font-size:15px;">Idle Machinery</div>
            <div style="font-size:12px;color:var(--muted);margin-top:4px;">Harvesters, cutters &amp; tools sitting unused between seasons.</div>
          </div>
        </div>
        <div class="card" style="display:flex;gap:12px;align-items:center;">
          <img src="\${ASSETS.wheelbarrow}" style="width:74px;height:74px;object-fit:cover;border-radius:12px;" />
          <div>
            <div style="font-weight:700;font-size:15px;">Urgent Farm Needs</div>
            <div style="font-size:12px;color:var(--muted);margin-top:4px;">Farmers &amp; traders struggle to find trusted local rentals on time.</div>
          </div>
        </div>
        <div class="card" style="background:var(--orange-soft);border-color:#F0C5B4;">
          <div style="font-weight:800;font-size:15px;color:var(--orange);">PaDaro bridges the gap</div>
          <div style="font-size:13px;color:var(--charcoal);margin-top:6px;line-height:1.4;">Verified owners list idle gear. Verified renters book open dates with transparent pricing.</div>
        </div>
      \`, 0);

    case 'splash':
      return phoneShell(\`
        <div style="flex:1;display:flex;flex-direction:column;justify-content:space-between;">
          <img src="\${ASSETS.hero}" style="width:100%;height:310px;object-fit:cover;border-radius:20px;" />
          <div class="card" style="text-align:center;padding:20px;">
            <img src="\${ASSETS.glyphForest}" style="width:44px;height:44px;margin-bottom:8px;" />
            <div style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:26px;">PaDaro</div>
            <div style="color:var(--orange);font-weight:700;font-size:14px;margin-top:2px;">Mag-PaDaro ta.</div>
            <div style="font-size:13px;color:var(--muted);margin-top:8px;">Rent equipment, machinery, vehicles, and tools across Bukidnon.</div>
          </div>
          <div class="btn-primary">Get Started</div>
        </div>
      \`, 0);

    case 'sign-in':
      return phoneShell(\`
        <div style="text-align:center;padding:12px 0;">
          <img src="\${ASSETS.glyphForest}" style="width:42px;height:42px;" />
          <div class="app-title" style="margin-top:8px;">Welcome to PaDaro</div>
          <div style="font-size:13px;color:var(--muted);margin-top:4px;">Browse listings immediately or sign in to book</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:10px;">
          <div style="font-size:12px;font-weight:700;color:var(--muted);">EMAIL</div>
          <div style="background:var(--stone);padding:11px 12px;border-radius:10px;font-size:13px;">juan.delacruz@example.com</div>
          <div class="btn-primary">Continue with Email OTP</div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
            <div class="btn-outline">Google</div>
            <div class="btn-outline">Facebook</div>
          </div>
        </div>
        <div class="card" style="background:var(--sage-soft);border-color:#BFE3D0;">
          <div style="font-weight:700;font-size:13px;color:var(--sage);">Instant Browse Enabled</div>
          <div style="font-size:12px;color:var(--charcoal);margin-top:4px;">Unverified users can explore equipment right away.</div>
        </div>
      \`, 0);

    case 'id-verify':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">ID Verification</span>
          <span class="badge-pill badge-sage">VERIFIED</span>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:10px;">
          <div style="height:150px;background:linear-gradient(135deg,#EAE7E0,#D8D3C7);border-radius:12px;display:flex;flex-direction:column;align-items:center;justify-content:center;border:1.5px dashed #B5AEA0;">
            <div style="font-weight:800;font-size:15px;">Philippine National ID</div>
            <div style="font-size:12px;color:var(--muted);margin-top:4px;">Stored privately in resident-ids bucket</div>
          </div>
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <span style="font-size:13px;font-weight:600;">Moderator Review</span>
            <span class="badge-pill badge-sage">Approved</span>
          </div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;">
          <div style="font-weight:700;font-size:14px;">Unlocked Capabilities</div>
          <div style="font-size:13px;color:var(--muted);">✓ Submit equipment rental requests</div>
          <div style="font-size:13px;color:var(--muted);">✓ Publish equipment &amp; machinery listings</div>
          <div style="font-size:13px;color:var(--muted);">✓ Post &amp; apply for Farm Jobs</div>
        </div>
      \`, 0);

    case 'explore':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Explore Gear</span>
          <span class="badge-pill badge-orange">Bukidnon</span>
        </div>
        <div style="background:var(--white);border:1px solid var(--border);border-radius:999px;padding:10px 14px;font-size:13px;color:var(--muted);">
          Search harvesters, drills, trucks...
        </div>
        <div class="chip-row">
          <span class="mini-chip active">All</span>
          <span class="mini-chip">Machinery</span>
          <span class="mini-chip">Power Tools</span>
          <span class="mini-chip">Available Today</span>
        </div>
        <img src="\${ASSETS.explore}" style="width:100%;height:420px;object-fit:cover;object-position:top;border-radius:16px;border:1px solid var(--border);" />
      \`, 0);

    case 'detail-map':
      return phoneShell(\`
        <img src="\${ASSETS.drill}" style="width:100%;height:170px;object-fit:cover;border-radius:16px;" />
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <span style="font-weight:800;font-size:17px;">Cordless Impact Drill</span>
            <span class="badge-pill badge-orange">₱350 / day</span>
          </div>
          <div style="font-size:12px;color:var(--muted);margin-top:4px;">Owner: Mateo R. · Malaybalay City</div>
        </div>
        <div class="card" style="padding:10px;">
          <div style="font-size:12px;font-weight:700;margin-bottom:6px;">MapLibre Pickup Pin</div>
          <div style="height:170px;border-radius:12px;background:linear-gradient(135deg,#DCE8DF,#C7DDD0);position:relative;overflow:hidden;border:1px solid #B6CFC0;">
            <div style="position:absolute;inset:0;background-image:linear-gradient(rgba(255,255,255,0.45) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,0.45) 1px,transparent 1px);background-size:28px 28px;"></div>
            <div style="position:absolute;top:62px;left:142px;width:36px;height:36px;border-radius:50%;background:rgba(184,65,17,0.22);display:flex;align-items:center;justify-content:center;">
              <div style="width:16px;height:16px;border-radius:50%;background:var(--orange);border:3px solid #fff;"></div>
            </div>
            <div style="position:absolute;bottom:10px;left:10px;background:#fff;padding:5px 10px;border-radius:8px;font-size:11px;font-weight:700;">8.1575° N, 125.1277° E</div>
          </div>
        </div>
        <div class="btn-primary">Select Dates to Request</div>
      \`, 0);

    case 'date-picker':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Request Dates</span>
          <span class="badge-pill badge-sage">Live Calendar</span>
        </div>
        <div class="card">
          <div style="font-weight:700;font-size:13px;margin-bottom:10px;">December 2026</div>
          <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:6px;text-align:center;font-size:12px;font-weight:600;">
            <span style="color:var(--muted);">14</span>
            <span style="background:#E6E4DD;color:#999;border-radius:8px;padding:6px 0;text-decoration:line-through;">15</span>
            <span style="background:#E6E4DD;color:#999;border-radius:8px;padding:6px 0;text-decoration:line-through;">16</span>
            <span>17</span>
            <span style="background:var(--orange);color:#fff;border-radius:8px;padding:6px 0;">18</span>
            <span style="background:var(--orange-soft);color:var(--orange);border-radius:8px;padding:6px 0;">19</span>
            <span style="background:var(--orange);color:#fff;border-radius:8px;padding:6px 0;">20</span>
          </div>
          <div style="font-size:11px;color:var(--muted);margin-top:10px;">Greyed dates (15–16) are blocked/reserved and cannot be crossed.</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;font-size:13px;">
          <div style="font-weight:700;font-size:14px;">Fee Breakdown (3 days)</div>
          <div style="display:flex;justify-content:space-between;"><span>Daily Rate (₱350 × 3)</span><b>₱1,050.00</b></div>
          <div style="display:flex;justify-content:space-between;"><span>Service Fee (5%, min ₱10)</span><b>₱52.50</b></div>
          <div style="display:flex;justify-content:space-between;"><span>Refundable Deposit</span><b>₱500.00</b></div>
          <div style="border-top:1px solid var(--border);padding-top:8px;display:flex;justify-content:space-between;font-size:15px;"><b>Total Estimate</b><b style="color:var(--orange);">₱1,602.50</b></div>
        </div>
        <div class="btn-primary">Submit Request</div>
      \`, 0);

    case 'add-listing':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">New Listing</span>
          <span class="badge-pill badge-orange">AI Draft</span>
        </div>
        <img src="\${ASSETS.drill}" style="width:100%;height:145px;object-fit:cover;border-radius:14px;" />
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
            <span style="font-size:12px;font-weight:700;color:var(--orange);">✨ AI PHOTO DESCRIPTION</span>
            <span class="badge-pill badge-sage">Generated</span>
          </div>
          <div style="font-size:12.5px;line-height:1.45;color:var(--charcoal);">
            "Heavy-duty cordless drill in clean working condition with battery pack and chuck ready for construction or farm repairs."
          </div>
        </div>
        <div class="card" style="display:flex;justify-content:space-between;align-items:center;">
          <div>
            <div style="font-size:11px;color:var(--muted);">DAILY RATE</div>
            <div style="font-weight:800;font-size:17px;">₱350 / day</div>
          </div>
          <span class="badge-pill badge-sage">Map Pin Set</span>
        </div>
        <div class="btn-primary">Publish Listing</div>
      \`, 2);

    case 'owner-approve':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Owner Requests</span>
          <span class="badge-pill badge-orange">1 Pending</span>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;">
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <b>Juan Dela Cruz</b>
            <span class="badge-pill badge-sage">ID Verified · 4.9 ★</span>
          </div>
          <div style="font-size:13px;color:var(--muted);">Cordless Impact Drill · Dec 18–20, 2026</div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:4px;">
            <div class="btn-outline">Decline</div>
            <div class="btn-primary">Approve</div>
          </div>
        </div>
        <div class="card" style="background:var(--sage-soft);border-color:#BFE3D0;">
          <div style="font-weight:800;font-size:13px;color:var(--sage);">DB-Locked Approval</div>
          <div style="font-size:12px;color:var(--charcoal);margin-top:4px;line-height:1.4;">
            PostgreSQL pessimistic locking serializes calendar writes so overlapping requests are automatically rejected.
          </div>
        </div>
        <div class="card" style="opacity:0.75;">
          <div style="display:flex;justify-content:space-between;">
            <b>Overlapping Request</b>
            <span class="badge-pill badge-amber">Blocked</span>
          </div>
          <div style="font-size:12px;color:var(--muted);margin-top:4px;">Dec 19–21 conflicts with approved dates.</div>
        </div>
      \`, 2);

    case 'paymongo':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Handover Pass</span>
          <span class="badge-pill badge-amber">Pay Deposit</span>
        </div>
        <div class="card" style="background:linear-gradient(135deg,#007DFE,#0057D9);color:#fff;border:none;">
          <div style="font-size:12px;font-weight:700;opacity:0.85;">PAYMONGO · GCASH CHECKOUT</div>
          <div style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:28px;margin:8px 0;">₱552.50</div>
          <div style="font-size:12px;opacity:0.9;">₱500.00 Refundable Deposit + ₱52.50 Service Fee</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;font-size:13px;">
          <div style="display:flex;justify-content:space-between;"><span>Webhook Verification</span><b style="color:var(--sage);">HMAC Signed</b></div>
          <div style="display:flex;justify-content:space-between;"><span>Deposit Status</span><b style="color:var(--sage);">Confirmed</b></div>
        </div>
        <div class="btn-primary">Continue to Handover Pass</div>
      \`, 1);

    case 'handover-chat':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Handover Pass</span>
          <span class="badge-pill badge-sage">Released</span>
        </div>
        <div class="card" style="font-size:12.5px;display:flex;flex-direction:column;gap:7px;">
          <div style="display:flex;justify-content:space-between;"><span>✓ Deposit Paid</span><span style="color:var(--muted);">Dec 18 · 8:30 AM</span></div>
          <div style="display:flex;justify-content:space-between;"><span>✓ Released to Renter</span><span style="color:var(--muted);">Dec 18 · 9:15 AM</span></div>
          <div style="display:flex;justify-content:space-between;"><span>• Return Due</span><span style="color:var(--orange);font-weight:700;">Dec 20 · 5:00 PM</span></div>
        </div>
        <div class="card" style="flex:1;display:flex;flex-direction:column;gap:8px;">
          <div style="font-size:12px;font-weight:700;color:var(--muted);">BOOKING CHAT</div>
          <div style="align-self:flex-start;background:var(--stone);padding:8px 12px;border-radius:12px;font-size:12.5px;">On my way to the pickup pin now!</div>
          <div style="align-self:flex-end;background:var(--orange);color:#fff;padding:8px 12px;border-radius:12px;font-size:12.5px;">Great, tool &amp; battery are ready.</div>
        </div>
      \`, 1);

    case 'return-rating':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Return &amp; Rating</span>
          <span class="badge-pill badge-sage">Returned</span>
        </div>
        <div class="card">
          <div style="font-size:12px;font-weight:700;color:var(--muted);margin-bottom:6px;">RETURN PROOF PHOTO</div>
          <img src="\${ASSETS.drill}" style="width:100%;height:145px;object-fit:cover;border-radius:12px;" />
        </div>
        <div class="card" style="text-align:center;">
          <div style="font-weight:700;font-size:14px;">Rate Borrower</div>
          <div style="font-size:26px;color:#D97706;margin:6px 0;">★ ★ ★ ★ ★</div>
          <div style="font-size:12px;color:var(--muted);">Returned on time &amp; in great condition.</div>
        </div>
        <div class="btn-primary">Submit Rating &amp; Complete</div>
      \`, 1);

    case 'farm-jobs-feed':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Farm Jobs</span>
          <span class="badge-pill badge-sage">Bukidnon</span>
        </div>
        <div class="chip-row">
          <span class="mini-chip active">Harvesting</span>
          <span class="mini-chip">Equipment operator</span>
          <span class="mini-chip">Cultivating</span>
          <span class="mini-chip">Planting</span>
          <span class="mini-chip">Weeding</span>
          <span class="mini-chip">Hauling</span>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:6px;">
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <b>Corn Harvesting Crew</b>
            <span class="badge-pill badge-orange">₱850 / ha</span>
          </div>
          <div style="font-size:12px;color:var(--muted);">Valencia City · Dec 26–29 · 4 workers needed</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:6px;">
          <div style="display:flex;justify-content:space-between;align-items:center;">
            <b>Tractor Operator</b>
            <span class="badge-pill badge-orange">₱700 / day</span>
          </div>
          <div style="font-size:12px;color:var(--muted);">Malaybalay City · Dec 27–28 · Map Pin Set</div>
        </div>
      \`, 3);

    case 'farm-jobs-apply':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Job Details</span>
          <span class="badge-pill badge-orange">₱850 / ha</span>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;">
          <div style="font-weight:800;font-size:17px;">Corn Harvesting Crew</div>
          <div style="font-size:12.5px;color:var(--muted);">Pay units supported: Per day · Per hectare · Per sack · Fixed total</div>
          <div class="btn-primary" style="margin-top:4px;">Apply for Job</div>
        </div>
        <div class="card" style="flex:1;display:flex;flex-direction:column;gap:8px;">
          <div style="font-size:12px;font-weight:700;color:var(--muted);">FARM JOB CHAT</div>
          <div style="align-self:flex-start;background:var(--stone);padding:8px 12px;border-radius:12px;font-size:12.5px;">Experienced with 3-hectare corn plots. Available Dec 26!</div>
          <div style="align-self:flex-end;background:var(--orange);color:#fff;padding:8px 12px;border-radius:12px;font-size:12.5px;">You're confirmed. Meet at the farm gate at 6 AM.</div>
        </div>
      \`, 3);

    case 'rewards':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">PaDaro Journey</span>
          <span class="badge-pill badge-orange">Level 4</span>
        </div>
        <div class="card" style="background:linear-gradient(135deg,#1E4631,#295E42);color:#fff;border:none;">
          <div style="font-size:12px;opacity:0.85;">CURRENT TIER</div>
          <div style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:22px;margin:4px 0;">PaDaro Champion</div>
          <div style="font-size:13px;font-weight:700;color:#FDE68A;">15% Deposit &amp; Fee Discount Unlocked</div>
          <div style="height:8px;background:rgba(255,255,255,0.2);border-radius:999px;margin-top:12px;overflow:hidden;">
            <div style="width:86%;height:100%;background:#F97316;"></div>
          </div>
          <div style="font-size:11px;margin-top:6px;opacity:0.9;">520 / 600 EXP · 140 Trust Points</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:8px;font-size:13px;">
          <div style="font-weight:700;">Unlocked Badges</div>
          <div>🏅 Early Returner (+Trust Points)</div>
          <div>🛡️ Verified Neighbor</div>
          <div>🚜 Harvest Helper</div>
        </div>
      \`, 0);

    case 'wallet':
      return phoneShell(\`
        <div class="app-header">
          <span class="app-title">Owner Wallet</span>
          <span class="badge-pill badge-sage">Active</span>
        </div>
        <div class="card" style="text-align:center;padding:22px;">
          <div style="font-size:12px;font-weight:700;color:var(--muted);">AVAILABLE BALANCE</div>
          <div style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:36px;margin:6px 0;">₱4,850.00</div>
          <div style="font-size:12px;color:var(--sage);font-weight:600;">Ready for instant payout request</div>
        </div>
        <div class="card" style="display:flex;flex-direction:column;gap:10px;">
          <div style="font-size:12px;font-weight:700;color:var(--muted);">WITHDRAWAL METHOD</div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
            <div class="btn-primary" style="background:#007DFE;">GCash</div>
            <div class="btn-outline" style="border-color:#1E6B4B;color:#1E6B4B;">Maya</div>
          </div>
          <div class="btn-primary">Request ₱2,000.00 Withdrawal</div>
        </div>
      \`, 2);

    case 'moderator-web':
      return \`
        <div class="browser-frame">
          <div class="browser-bar">
            <div class="traffic-lights"><span></span><span></span><span></span></div>
            <div class="url-bar">https://padaro.vercel.app/moderator/id-queue</div>
          </div>
          <div class="browser-body">
            <div class="web-sidebar">
              <div style="font-weight:800;font-size:17px;margin-bottom:12px;">PaDaro Moderator</div>
              <div class="web-nav-item active">ID Queue (4)</div>
              <div class="web-nav-item">Listing Queue (3)</div>
              <div class="web-nav-item">Watchlist</div>
            </div>
            <div class="web-main">
              <div style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:24px;">Government ID Verification Queue</div>
              <div class="card" style="display:flex;justify-content:space-between;align-items:center;">
                <div>
                  <b>Maria Santos</b>
                  <div style="font-size:13px;color:var(--muted);">PhilSys ID · Signed Private Bucket Preview</div>
                </div>
                <div style="display:flex;gap:8px;">
                  <span class="btn-outline">Reject</span>
                  <span class="btn-primary">Approve ID</span>
                </div>
              </div>
              <div class="card" style="display:flex;justify-content:space-between;align-items:center;">
                <div>
                  <b>Pedro Villanueva — Rotary Tiller</b>
                  <div style="font-size:13px;color:var(--muted);">Pending Listing Review · ₱1,200/day</div>
                </div>
                <span class="badge-pill badge-sage">Ready to Publish</span>
              </div>
            </div>
          </div>
        </div>
      \`;

    case 'admin-web':
      return \`
        <div class="browser-frame">
          <div class="browser-bar">
            <div class="traffic-lights"><span></span><span></span><span></span></div>
            <div class="url-bar">https://padaro.vercel.app/admin/overview</div>
          </div>
          <div class="browser-body">
            <div class="web-sidebar">
              <div style="font-weight:800;font-size:17px;margin-bottom:12px;">PaDaro Admin</div>
              <div class="web-nav-item active">Business Overview</div>
              <div class="web-nav-item">System Health</div>
              <div class="web-nav-item">Accounts &amp; Team</div>
              <div class="web-nav-item">Listings &amp; Jobs</div>
              <div class="web-nav-item">Transactions</div>
            </div>
            <div class="web-main">
              <div style="display:flex;justify-content:space-between;align-items:center;">
                <span style="font-family:'PlusJakartaSans',sans-serif;font-weight:800;font-size:24px;">Business Overview &amp; Ledger</span>
                <span class="btn-primary">Export CSV</span>
              </div>
              <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:14px;">
                <div class="card"><div style="font-size:12px;color:var(--muted);">GROSS BOOKINGS</div><div style="font-weight:800;font-size:26px;margin-top:4px;">₱142,800</div></div>
                <div class="card"><div style="font-size:12px;color:var(--muted);">ACTIVE RENTALS</div><div style="font-weight:800;font-size:26px;margin-top:4px;">38</div></div>
                <div class="card"><div style="font-size:12px;color:var(--muted);">VERIFIED USERS</div><div style="font-weight:800;font-size:26px;margin-top:4px;">214</div></div>
              </div>
              <div class="card" style="flex:1;display:flex;flex-direction:column;justify-content:space-between;">
                <div style="font-weight:700;font-size:14px;">Weekly Rental Volume</div>
                <div style="display:flex;align-items:flex-end;gap:16px;height:180px;padding-top:16px;">
                  <div style="flex:1;height:45%;background:var(--orange-soft);border-radius:10px 10px 0 0;"></div>
                  <div style="flex:1;height:62%;background:var(--orange-soft);border-radius:10px 10px 0 0;"></div>
                  <div style="flex:1;height:55%;background:var(--orange-soft);border-radius:10px 10px 0 0;"></div>
                  <div style="flex:1;height:78%;background:var(--orange-soft);border-radius:10px 10px 0 0;"></div>
                  <div style="flex:1;height:94%;background:var(--orange);border-radius:10px 10px 0 0;"></div>
                </div>
              </div>
            </div>
          </div>
        </div>
      \`;

    default:
      return '';
  }
}

window.renderBeat = function(scene, beatIndex) {
  const beat = scene.beats[beatIndex];
  const stage = document.getElementById('stage');
  const outro = document.getElementById('outro-overlay');
  const captionBar = document.getElementById('caption-bar');

  if (beat.kind === 'outro') {
    outro.style.display = 'flex';
    captionBar.style.display = 'none';
    return;
  }

  outro.style.display = 'none';
  captionBar.style.display = 'flex';

  const isDesktop = beat.kind === 'moderator-web' || beat.kind === 'admin-web';
  stage.className = isDesktop ? 'stage full-desktop' : 'stage';

  document.getElementById('counter-text').textContent = \`Scene \${scene.number} / 08\`;

  document.getElementById('copy-col').innerHTML = \`
    <div class="tag-pill">\${scene.tag}</div>
    <div class="headline">\${scene.title}</div>
    <div class="subhead">\${scene.subtitle}</div>
    <div class="callouts">
      \${scene.callouts.map(c => \`<div class="callout-chip"><span class="check">✓</span><span>\${c}</span></div>\`).join('')}
    </div>
  \`;

  document.getElementById('visual-col').innerHTML = renderVisual(beat);
  document.getElementById('caption-badge').textContent = beat.badge;
  document.getElementById('caption-text').textContent = beat.caption;

  document.getElementById('progress-dots').innerHTML = scene.beats
    .map((_, idx) => \`<span class="\${idx === beatIndex ? 'active' : ''}"></span>\`)
    .join('');
};
</script>
</body>
</html>`;
}
