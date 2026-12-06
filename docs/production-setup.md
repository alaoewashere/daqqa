# Daqqa production foundation — setup

## Current status
Live app: https://daqqa-ten.vercel.app. Next.js and notification worker are deployed. All six migrations in `infra/migrations` are applied. Thirteen tests, TypeScript and production build passed. A real Chrome Web Push registration produced HTTP 201 acceptance after the tab closed (368 ms sender latency); after enabling Chrome notifications in macOS, the user confirmed the resent alert appeared with the tab closed (328 ms sender latency). Android device testing remains pending.

For an existing project, also apply `infra/migrations/20261206010816_daily_order_start.sql` to enable branch-specific daily order numbering.

The existing chatgpt.site URL remains the design reference. Native iOS source is prepared but not compiled or device-tested. See `ios-setup.md`.

## Database
Project reference: `ehobnvmsrxjxvvifdrzk`.
1. Review existing tables first; `infra/migrations/001_core.sql` is intended for a new, empty project.
2. Apply the SQL once using the connected Supabase migration tool, or Supabase SQL Editor.
3. Create the first staff user through Supabase Authentication → Users. Choose the password privately; never put it into chat or source code. No open signup page is provided.
4. Sign into Daqqa and finish café onboarding, including choosing the language for customer notifications (Arabic, English, or Turkish). The authenticated user becomes owner of the newly created tenant only. Customer pages never need sign-in.

## Local run
Use Node.js 24 and pnpm 11.25.0.
```sh
pnpm install --frozen-lockfile
cp apps/web/.env.example apps/web/.env.local
# Fill the three values described below.
pnpm dev
```
Open http://localhost:3000. For a phone test, deploy to HTTPS so the QR URL is reachable from that phone.

## Environment variables
- `NEXT_PUBLIC_SUPABASE_URL`: project's HTTPS URL.
- `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`: publishable key or legacy anon key. Never use service-role here.
- `APP_ORIGIN`: exact web origin, no path. Example http://localhost:3000 locally or https://daqqa.example.com in production. Staff mutation routes reject other origins.

The core order path does not require service-role credentials. Device registration and the dispatcher require server-only credentials; see notifications.md and the env examples. Public order lookup is a constrained database function that checks a 244-bit unguessable token, expiry and returns only safe order/branding fields. Anonymous callers have no table read/write grants. Treat QR links as private capabilities; do not add analytics or log their tokens.

## Deployment to Vercel
Import this monorepo, choose `apps/web` as Root Directory and the Next.js preset. Include files outside the root directory so the workspace contract package resolves. Use the committed pnpm lockfile. Set the environment variables above and set APP_ORIGIN to the final deployment origin. Do not deploy static dist/ as the real app. Check Vercel monorepo/Next.js instructions before completing account setup.

## Acceptance test
1. Sign in on the staff device and complete café setup.
2. Create an order, scan its QR on another phone.
3. Keep the customer page open and optionally enable foreground sound.
4. Click Start preparing, then Mark ready. Verify number and status on both devices.
5. Click Mark collected. The customer sees the terminal state; the link expires five minutes later.
6. Verify a different café account cannot read or change these orders.

## Remaining work before a pilot
- Create the first staff Auth user privately, sign in, onboard a café and test the complete lifecycle on two devices.
- Configure APNs and compile/test the native targets on a Mac and physical iPhone.
- Verify Android closed-page alerts and measure 100 samples before claiming the two-second p95 target.
- Add distributed public-route rate limiting, CSP/nonces, token-redacted monitoring and security review. Staff mutations already have a database rate bound.
- Customer polling is implemented; SSE is not. The avatar is rendered artwork, not a GLB.
- The notification worker runs retention every minute; ensure its hosting quota covers operation. Vercel Hobby daemon quota is insufficient for an uninterrupted month at 1 GiB.
- Invite/branch administration, password recovery and remaining tenant-admin screens are future work.

## Verification
```sh
pnpm test
pnpm typecheck
pnpm build
```
Database tests use PGlite PostgreSQL with Supabase auth roles stubbed. They exercise the actual migration SQL, not mocks of access logic. Hosted Supabase integration remains a separate test.

## Live advisor review
The internal counters/outbox intentionally have no client policies. The capability lookup and authenticated RPCs intentionally use SECURITY DEFINER with fixed search paths and explicit grants; review these boundaries before pilot. Migration 003 revokes client execution of the existing public.rls_auto_enable() helper. No claim of a clean security audit is made.
