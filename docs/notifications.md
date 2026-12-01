# Notification delivery

## Implementation
- Browser: explicit-tap permission request, service worker, encrypted Web Push registration, up to three devices per order, and unsubscribe for this order.
- iPhone: ActivityKit token registration and rotation, shared content state, App Clip and separate widget targets. Signed build/device acceptance still required.
- Dispatcher: long-lived Node process, warm APNs HTTP/2 session, ES256 provider token, parallel delivery, 45-second job leases, six attempts with capped exponential jitter, and per-attempt logs. Terminal failed jobs remain queryable as dead letters.
- APNs timestamps are monotonic per order; web worker ignores older known versions. Ready notifications replace by order UUID, avoiding daily number collisions.
- Device endpoint/token JSON is AES-256-GCM encrypted before database storage. Client/staff table access to device payloads is denied. Web Push destinations are allowlisted to prevent arbitrary server requests.
- Re-ping requires staff branch access and is limited to once per 15 seconds per order.
- Cafe owners choose Arabic, English, or Turkish during workspace setup. The preference localizes Web Push, APNs alerts, and the iPhone Live Activity status; existing cafes default to Arabic.
- The Preparing state sends a quiet Web Push and updates the Live Activity with a quiet banner. Ready sends the alert with sound where the platform permits it; browser vibration is used where supported.
- Provider acceptance does not prove that a phone displayed or sounded an alert. Exactly-once provider delivery is impossible across an accepted-send/crashed-worker boundary; notification tags suppress visible duplicates where supported.

## Runtime setup
`services/dispatcher/.env.example` describes server secrets. The web server needs SUPABASE_SERVICE_ROLE_KEY (modern secret key also supported), DEVICE_ENCRYPTION_KEY and NEXT_PUBLIC_VAPID_PUBLIC_KEY. The dispatcher needs the same encryption key, matching VAPID public/private keys, and a contact URL in VAPID_SUBJECT. Generate once with scripts/generate-notification-secrets.mjs; it refuses accidental overwrite.

After editing dispatcher code, run `node scripts/bundle-dispatcher.mjs` and commit the updated bundle before deploying. This produces the dependency-bundled Node worker used by apps/web/dispatcher/Dockerfile. No secret is embedded. The Docker image runs as the non-root node user.

Vercel Daemons were selected because this account supports a Hobby daemon without a separate hosting account. The source brief's Fly/Railway worker remains compatible using services/dispatcher/Dockerfile. The configured Vercel worker is one 1Gi instance in hnd1, near the supplied Tokyo database.

Hobby has finite monthly daemon quotas, including 420 GB-hours of provisioned memory. A single 1Gi worker cannot run all month on that allowance; exhausted quota stops the daemon. This is suitable for development, not an unattended month-long restaurant pilot. Do not claim production reliability until hosting capacity and monitoring are agreed.
https://vercel.com/docs/daemons/limits
https://vercel.com/docs/daemons/config-reference

## Retention and rotation
The worker calls cleanup_orders every minute, which expires overdue orders, queues terminal updates and removes terminal order/device/delivery rows after 24 hours. If the worker is stopped, cleanup does not run; use database Cron independently before a pilot.

To rotate VAPID, introduce the new key and require browsers to resubscribe; do not silently replace a private key while existing subscriptions reference the old public key. To rotate encryption, retain the old decrypt key and re-encrypt rows with a versioned envelope before retiring it (current single-key MVP needs a planned drain of active orders). Rotate APNs keys only after deploying and testing their replacement; do not revoke other apps' keys.

## Test acceptance still needed
Keep an Android browser subscribed, close the order tab, lock the phone and mark Ready from staff. Verify a visible alert and pickup link, then Collected. Repeat for Chrome/Samsung Internet, Focus/silent mode and idle network. On iPhone Safari, Web Push requires a Home Screen web app; zero-install lock-screen cards use the App Clip instead. No device latency result is claimed until measured.

## Observed desktop acceptance — 1 December 2026
A real Chrome subscription received Ready while its customer tab was closed. The first attempt was accepted by the provider in 368 ms but macOS notifications were disabled. After the user enabled them, the resend was accepted in 328 ms and the user confirmed a visible notification. This verifies one desktop background-push flow, not Android or p95 handset latency.
