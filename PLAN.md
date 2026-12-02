# Daqqa production build
## Milestones
- UI reference: complete, published coral prototype remains available in dist/.
- M0 (current): pnpm/Next.js/TypeScript foundation, Supabase auth, tenant schema/RLS, owner onboarding, deployment instructions and database isolation tests.
- M1 (current): real transactional order lifecycle, unique QR URLs, customer SSR and polling updates, staff console.
- M2: durable dispatch outbox consumer, Web Push, real Android tests, delivery logs/re-ping.
- M3: remaining admin screens, complete bilingual coverage and a real 3D GLB.
- M4: native App Clip, Live Activity, APNs and real iPhone verification.
- M5: distributed public-route limits, load tests, retention scheduling, observability and pilot guide.

## Risks / assumptions
- User is creating a dedicated Supabase project. Never put secrets in commits or chat.
- Production Next.js source is apps/web; the existing static Sites preview is a separate design reference, not a deployment of the Next.js backend.
- First integration uses polling for cross-device updates; SSE and provider notifications are separate acceptance criteria.
- Database functions enforce tenant access and atomic transitions. Orders contain no customer identity.
- Production hosting requires Vercel or another Node-compatible Next.js host; the static Sites manifest cannot run Next.js server routes.
- No claims of real-device push latency or completed M0/M1 acceptance until connected projects and two-device checks pass.

Live progress: daqqa_core applied to the supplied Supabase project; RLS and restricted grants verified. First Auth account and Next.js hosting remain pending.

## Working implementation: background delivery and iOS
1. Add encrypted device registration, durable delivery jobs, lease/retry semantics and staff delivery visibility.
2. Implement service worker subscriptions, notification permissions, Web Push sender and persistent HTTP/2 APNs sender.
3. Build SwiftUI full app/App Clip/Live Activity sources with shared wire types and associated-domain routing.
4. Test payloads, device limits, job claims, replay and lifecycle. Deploy once hosting credentials are available.
5. Run signed device acceptance before describing background delivery as verified.
Risks: Linux executor cannot run Xcode; Apple account reachable in Chrome, Vercel sign-in pending. Provider acceptance is distinct from device receipt; silent mode/Focus applies.

## Post-collection reviews and analytics (2026-12-02)
- [x] Anonymous review persistence with RLS, one review per collected order, daily aggregate retention.
- [x] Three-language stars/tags flow, equal mascot response, optional Google review invitation.
- [x] Branch dashboard with six metrics, daily chart, recent reviews and owner Google URL setting.
- [x] Typecheck, production build, database isolation/idempotency/retention tests.
- [ ] Verify deployed customer flow on physical iPhone and Android after owner adds Google link.
Assumptions: Google referrals mean link clicks; notification metric means provider acceptance. No historical data fabrication. Existing order-link expiry remains unchanged.
