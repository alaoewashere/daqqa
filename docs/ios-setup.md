# Daqqa Live Activity implementation and iPhone acceptance

The repository now contains a Dynamic Island and Lock Screen Live Activity for validated order QR links. It uses the existing App Clip and WidgetKit targets, mascot asset, App Clip URL handling, device registration endpoint, and APNs dispatcher. Compact/minimal and expanded layouts are localized in Arabic, English, and Turkish. The running timer begins when the device starts tracking; Ready leaves it running; Delivered freezes it at the order's server handoff time.

This feature is on a non-production branch. It has not been built with Xcode or tested on a physical iPhone in the cloud workspace. Dynamic Island presentation still requires a supported iPhone; other iPhones use the Lock Screen Live Activity. Keep the existing web order page and Web Push path available as fallbacks.

## Existing project configuration

Do not change these signing values:
- Apple team: `PNRU9TBN6A`.
- App: `com.alihussen.daqqa`.
- App Clip: `com.alihussen.daqqa.Clip`.
- Full-app widget: `com.alihussen.daqqa.Widget`.
- App Clip widget: `com.alihussen.daqqa.Clip.Widget`.

`apps/ios/project.yml` already sets `NSSupportsLiveActivities`, the Associated Domains for `daqqa-ten.vercel.app`, the parent app/Clip relation, and On Demand Install Capable for the Clip and its widget. Confirm these same identifiers and capabilities are enabled/provisioned in the Apple portal; do not create replacement identifiers.

## Build and test from the Mac

1. Fetch and check out the feature branch:
   ```sh
   git clone https://github.com/alaoewashere/daqqa.git
   cd daqqa
   git fetch origin
   git checkout feature/dynamic-island-live-activity
   ```
2. Install Xcode, finish first-run setup, sign in under Xcode → Settings → Accounts, and install XcodeGen if needed: `brew install xcodegen`.
3. Run `apps/ios/prepare-mac.command`. Keep automatic signing and all identifiers from `apps/ios/project.yml`.
4. Run the `Daqqa` scheme unit tests in an iPhone Simulator, then build and run the `DaqqaClip` scheme on a connected iPhone.
5. In iPhone Settings → Developer → Local Experiences, create a Local Experience for a real `https://daqqa-ten.vercel.app/o/<token>` QR URL using `com.alihussen.daqqa.Clip`. Use a test order you can safely move through Preparing → Ready → Collected.
6. Scan with the iPhone Camera. Confirm the Clip opens, then check compact, long-press expanded, and Lock Screen views. Confirm the correct order number and order-specific URL.
7. With the phone locked and the Clip closed, have staff mark that order Ready, then Collected. Verify the orange current step and Ready alert, that the timer keeps running at Ready, and that Delivered freezes to the handoff time and leaves the Dynamic Island.
8. Scan a second fresh order. Verify it gets its own activity/token and that the first activity continues to show only its own order. Also test an already-collected QR: it must not create a new activity.
9. Repeat in Arabic, English, and Turkish. Check an iPhone without Dynamic Island for the Lock Screen layout and verify the web order page remains usable when Live Activities are disabled or APNs is unavailable.

A Simulator can verify Swift compilation and layout but cannot prove App Clip camera invocation, APNs delivery, token rotation, lock-screen delivery, or physical Dynamic Island behavior. Report Simulator-only results as such.

## Apply the database migration before testing

The customer order API needs lifecycle timestamps to freeze the timer. Apply `infra/migrations/007_live_activity_timestamps.sql` to the test Supabase project first. It adds Preparing, Ready, Collected, and ended timestamps to the existing public token lookup. Apply and verify this migration in production only as part of an explicitly approved production release.

## Configure development APNs

1. In Apple Developer → Certificates, Identifiers & Profiles → Identifiers, open the existing app and Clip IDs. Confirm Associated Domains and Push Notifications are enabled, and the Clip is linked to the app. Provision the existing widget identifiers above; enable On Demand Install Capable for the Clip widget extension.
2. In Apple Developer → Keys, create an APNs key and download its `.p8` file once. Keep it private; do not paste it into chat or commit it.
3. Add these values to the encrypted environment of the notification dispatcher (not the web app's public variables):
   - `APNS_PRIVATE_KEY`: complete private key contents.
   - `APNS_KEY_ID`: key identifier.
   - `APPLE_TEAM_ID=PNRU9TBN6A`.
   - `APPLE_BUNDLE_ID=com.alihussen.daqqa`.
   - `APNS_ENV=sandbox` for the Xcode development build.
4. Set `IOS_PUSH_ENABLED=true` only in the test environment after the sender is configured. The subscribe endpoint intentionally rejects iOS registration while this flag is off.
5. Confirm dispatcher logs show accepted provider status without exposing tokens, payloads, or private credentials. The App Clip and full app use separate APNs topics; the dispatcher selects the Clip topic from the registered target.

For production, APNs must use `APNS_ENV=production` with a signed, provisioned, uploaded build. Do not turn on production iOS push until an actual production-signed iPhone test succeeds.

## Public App Clip QR launch

The website serves the Associated Domains file, but public App Clip invocation still needs an App Store Connect app record, an uploaded signed build containing the Clip, a configured App Clip experience for the order URL prefix, and Apple review. In App Store Connect, create/configure the App Clip experience for `https://daqqa-ten.vercel.app/o/`, choose the existing Clip bundle ID, complete the experience card metadata, attach it to the uploaded build, and submit the app/Clip build for review. Use a Local Experience for device testing before public review.

## What is implemented vs. still unverified

- Implemented in the branch: order-specific ActivityKit attributes and URL; mascot compact/minimal/expanded layouts; elapsed system timer; localized three-step tracker; Lock Screen view; distinct APNs token registration per activity; Ready alert update; server-time end/freeze; compatibility decoding for older active cards; additive API migration; web tracking fallback.
- Still needs the Mac/iPhone/Apple account: Xcode build/signing, provisioning check, migration applied to test DB, APNs key and encrypted dispatcher variables, physical scan/lock/Ready/Collected test, and public App Clip experience setup/review.
- No production merge, database migration, or deployment has been performed by this change.

Apple documentation:
- https://developer.apple.com/documentation/appclip/offering-live-activities-with-your-app-clip
- https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications
- https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md
