# Design decisions
- Daqqa is provisional, taken from the project context; no domain or trademark claim.
- Deliver the user's requested full UI as a buildless, private, interactive prototype. The pasted production build brief remains the eventual engineering specification.
- Use local persistence to make the interactions reviewable without requesting accounts or keys.
- Clearly disclose simulated alert delivery; never claim provider acceptance.
- Custom vector identity and animated SVG companion provide lightweight, editable design assets. A licensed original 3D asset remains a future production task.
- Arabic and English, browser-language initial selection, persistent language and appearance preferences.
- Color choices are a curated dark palette paired with white controls.

## Reference-led coral identity
Use the supplied droplet reference for character shape and palette. Warm light surfaces keep the dashboard minimalist; darker terracotta is used for white-text buttons. Generated asset: `dist/daqqa-mascot.png`, via built-in image generation. Prompt: one transparent full-body coral clay-rendered droplet, curled tuft, cream eyes, cocoa pupils, a friendly wave, blank cream shirt for live cafe text; no hat, no human barista, no scenery or lettering. The logo is a matching small editable SVG. The 3D-rendered bitmap is gently animated rather than claiming an interactive mesh.

## Production M0/M1 foundation
- Next.js App Router and Supabase, as requested in the build brief; no replacement of the accepted design preview.
- Strict database functions are the only write path. Authenticated table access is read-only and RLS constrained. No service-role key is required by M1.
- Customer capability lookup uses a narrowly scoped anonymous RPC (no direct table access) through server routes. This is documented and tests confirm absence of private fields.
- Polling is the first real cross-device transport. An atomic outbox is prepared for M2; no claim that the dispatcher exists.
- Operational account changes and real user password entry remain with the owner.
- Supabase project URL and publishable key supplied in conversation are saved only in ignored local env. CLI MCP configuration was read-only; direct Supabase plugin connection was confirmed, but its actions were not exposed to the active tool registry at this checkpoint.

Supabase connector became available and daqqa_core was applied successfully. Live checks confirm all seven tables enforce RLS and anonymous callers cannot read orders or create them. No staff Auth user exists yet; private account creation and hosted sign-in remain acceptance blockers.

## Live delivery implementation
Supersedes the earlier foundation checkpoint: Supabase is connected, four migrations are applied, and the production app and long-lived Node delivery daemon run on Vercel. The daemon uses encrypted endpoints, leased database jobs and safe provider-result logging. Its region is Tokyo to match the existing database. Use https://daqqa-ten.vercel.app as the public origin; the alternate team deployment alias requires Vercel authentication. Provider acceptance is distinct from actual device display. Keep IOS_PUSH_ENABLED false until APNs and device tests pass. The iOS source uses separate widgets for the full app and App Clip. No claim of Xcode compilation is made from the Linux executor.

## 2026-12-02 — Post-collection feedback
- Preserve existing cream/coral branding. Add only a compact collected-order review card and Reviews & analytics navigation section.
- Anonymous Daqqa stars and fixed feedback tags; no customer account or free-text personal information. One immutable submission per collected order, including a skip state.
- Offer the same café Google link for all ratings and skips. Count unique order-level clicks, never imply Google reviews were posted. Owners configure branch-specific HTTPS links.
- Keep anonymous daily aggregates independent of ephemeral orders; remove the review's order reference when orders are deleted. Reviews and daily totals persist. Report the latest 30 branch-local days and latest 50 rated reviews.
- Count provider-accepted jobs, not confirmed phone delivery; pickup time is measured from Ready, not from an unobservable alert display time.
- Corrected a legacy migration 005 GRANT name typo discovered when replaying all migrations in the new integration test. No production replay of that migration is needed.
