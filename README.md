# Daqqa — production foundation and design reference

Live application: https://daqqa-ten.vercel.app. Production source is in `apps/web`; background push worker in `services/dispatcher`; native iOS sources in `apps/ios`. Start with [production setup](docs/production-setup.md). Database schema and access-control tests are in `infra`. The published `dist` prototype below is retained unchanged as the design reference.

# Daqqa — Digital Pager UI
An interactive, bilingual restaurant digital pager design prototype. Original vector bell logo, teal/ivory/sage identity, animated SVG cafe companion, seven connected screens, Arabic RTL, English, dark/light mode and responsive layouts.

## Run
Serve `dist/` using any static web server. No build or credentials required. `node --check dist/app.js` checks application syntax.

## Included
- Live orders, search, status filtering, create order and QR handoff.
- Received → preparing → ready → collected, cancellation and five-second undo.
- Customer preview, ready moment, explanatory notification opt-in.
- Pickup display and full-screen layout.
- Order history with CSV export.
- Cafe names, color palette, dynamic shirt text, live preview, settings and help.
- Local persistence and same-origin cross-tab updates via browser storage events.
- Downloadable original SVG logo from Cafe branding.

## Static prototype boundaries
The following limitations describe `dist/` only, not the production app. This is the UI reference. No Supabase, authentication, multi-device backend, SSE, dispatcher, APNs, real Web Push, native iOS App Clip or Live Activity is implemented. Notifications and device connections are preview states. QR codes encode functional preview URLs but cannot synchronize orders between different browsers. Counter numbering and order expiry are demo-only. The mascot is animated SVG, not a 3D GLB. Staff roles and the profile are illustrative.

## Verification
JavaScript syntax check; browser verification of dashboard, create-order handoff, customer ready state, live shirt preview, brand save and Arabic RTL. QR library added and verified separately. Responsive CSS includes 480/730/950/1200px breakpoints. No claim of real-device notification, performance or accessibility certification.

## Human next steps
Approve the design direction and provisional Daqqa name. For production, supply the hosting/database project, Apple Developer setup, bundle ID, domain and push credentials through secret storage. Follow the original build brief for the production milestones and real-device acceptance tests.

## Assets
Original SVG logo and companion. Self-hosted Cairo Arabic subset extracted from the provided reference under SIL OFL (dist/FONT-LICENSE.txt). Vendored qrcode-generator 2.0.4, Kazuhiko Arase, MIT; copyright/license retained at the top of dist/qrcode.js.

## Coral identity update
The visual identity now follows the supplied coral droplet reference: coral, terracotta, peach, cocoa and cream. `dist/logo.svg` is an editable droplet mark. `dist/daqqa-mascot.png` is transparent 3D-rendered artwork generated from the supplied reference, embedded in an SVG wrapper for live cafe-shirt text. CSS provides breathing, tap-to-wave and ready celebration with reduced-motion support. This is rendered artwork, not a GLB or rotatable 3D mesh. Existing local orders are preserved and the old palette migrates once. Browser checked Arabic dashboard, new mascot rendering, live Arabic shirt text, mascot interaction and theme/language switching.

## Production checkpoint — 1 December 2026
- Next.js deployed to Vercel with Supabase Auth, isolated café onboarding, orders, QR handoff, customer status polling, and Arabic/English/Turkish UI and notifications.
- Café onboarding stores a notification-language preference. Preparing sends a quiet update; Ready sends the alert notification.
- Six database migrations applied with RLS; encrypted device registration, transactional delivery jobs, retries, attempt logs, re-ping and worker-driven retention.
- Web Push service worker deployed. A real Chrome subscription received provider acceptance (HTTP 201, 368 ms sender latency) after its customer tab closed. After enabling Chrome notifications in macOS, the user confirmed the resent alert appeared with the tab closed (HTTP 201, 328 ms sender latency). This is not a p95 device-latency measurement.
- Apple App and Clip IDs registered; AASA served publicly; SwiftUI App Clip/Live Activity source prepared. Xcode compilation, APNs key setup and iPhone testing are still required.
- First staff account and full staff-console acceptance, Android device matrix, distributed public rate limits, real GLB avatar and remaining pilot hardening are pending.
- See [notification operations](docs/notifications.md) and [iPhone setup](docs/ios-setup.md). Do not commit local environment files or APNs keys.

Run `pnpm test`, `pnpm typecheck`, `pnpm build`. Rebuild the deployment worker with `node scripts/bundle-dispatcher.mjs` after changing dispatcher or delivery-package source.

### Customer reviews and branch analytics
After **Collected**, the customer can leave an anonymous 1–5-star Daqqa review and optional feedback tags, or skip. A gentle mascot reaction treats every rating equally and respects reduced motion. If configured, the café's Google review invitation follows every rating and Skip; no Google review is posted automatically.

Owners: open **Reviews & analytics** below **Recent completed**, choose the branch, and save its HTTPS Google review link. Until a link is saved, customers see a thank-you after their Daqqa review. Arabic, English and Turkish are supported throughout.

The dashboard shows the last 30 branch-local calendar days: orders, preparation (Preparing → Ready), pickup (Ready → Collected), provider acceptance per delivery job, average Daqqa rating, unique order-level Google link visits, daily orders, and the latest 50 reviews. Provider acceptance is not confirmed device delivery; a Google click is not proof of a posted review. Unknown averages display a dash. Old deleted orders cannot be reconstructed; totals start with currently retained orders and new activity.

Migration `infra/migrations/20261202184442_reviews_analytics.sql` adds RLS-protected anonymous daily totals and reviews. Review submissions require a valid collected-order token within 24 hours and are immutable/idempotent. Existing five-minute page access and 24-hour order deletion are unchanged. Already-open collected pages can submit during the 24-hour review window. Reviews lose their order reference on cleanup; rating/tags and aggregate totals persist without customer names, contact details or tokens. The server-only review RPC is not callable by anonymous or authenticated clients directly. Existing server Supabase credentials are reused; no new secrets.

Validation: `pnpm test`, `pnpm typecheck`, `pnpm build`. Real iPhone and Android review flows still require device verification after deployment. Human setup: save each branch's own Google review link, then test a fresh collected order. No worker bundle rebuild is required for this feature.
