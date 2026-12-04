# Daqqa iPhone build and device acceptance

The repository contains SwiftUI app, App Clip and separate Live Activity widget targets. It has NOT been compiled in Xcode or tested on an iPhone yet; the active executor is Linux. Browser access to an Apple account is not Mac terminal access.

## Registered in the Apple portal
- Team: PNRU9TBN6A.
- App: com.alihussen.daqqa (Associated Domains, Push Notifications).
- App Clip: com.alihussen.daqqa.Clip, linked to the app (same capabilities).
- Widget bundle IDs still need provisioning: com.alihussen.daqqa.Widget and com.alihussen.daqqa.Clip.Widget. The Clip widget requires On Demand Install Capable for App Clip Extensions.

## Build on the Mac
1. Install Xcode and finish its first-run setup. Add the Apple account under Xcode Settings → Accounts.
2. Install XcodeGen from its official Homebrew package if absent: `brew install xcodegen`.
3. Set DAQQA_ORIGIN and DAQQA_DOMAIN in apps/ios/project.yml to the final deployed HTTPS origin/hostname.
4. Run apps/ios/prepare-mac.command (or `cd apps/ios && xcodegen generate`). Select DaqqaClip, connect the iPhone, and build with automatic signing.
5. Run Daqqa scheme tests on an iPhone simulator. These test Swift payload parsing; they do not prove APNs delivery.
6. Add a Local Experience in the iPhone Developer settings pointing at a real `/o/<token>` URL and the Clip bundle ID. Verify scan → Clip → Live Activity.

## APNs credentials
Create a scoped APNs token key in Apple Developer → Keys, selecting only the Daqqa topics when the portal offers topic restriction. The human must complete new private credential creation/download. Never paste the .p8 in chat, commit it, or put it in public env variables.

Store the .p8 contents as encrypted APNS_PRIVATE_KEY and its key ID as APNS_KEY_ID on the notification host; APPLE_TEAM_ID and APPLE_BUNDLE_ID must match above. Use APNS_ENV=sandbox for Xcode development builds and production for TestFlight/App Store. Only set IOS_PUSH_ENABLED=true after the sender is configured and a device push succeeds.

The Clip and full app use different APNs topics; dispatcher derives `.Clip.push-type.liveactivity` versus `.push-type.liveactivity` from the registration target. Token rotation updates the same device registration.

## Public invocation
The website serves `/.well-known/apple-app-site-association` as JSON without a redirect. App Clip public QR invocation additionally requires an App Store Connect app, uploaded signed build, App Clip experience/card and Apple review. AASA alone does not create an App Clip experience. Use the final domain before printing permanent QR codes. Add the App Store app ID to the page's Smart App Banner after it exists.

## Acceptance matrix
- Device: scan QR, allow Live Activities, lock screen, staff Preparing → Ready → Collected.
- Confirm Ready updates and alerts with screen locked; confirm Collected dismisses.
- Repeat with silent mode/Focus and explain suppression (no bypass promise).
- Disable notifications/network and verify helpful fallback.
- Test Arabic/English, Dynamic Type, dark mode, Dynamic Island and an iPhone without Dynamic Island.
- Test token rotation and expired order URLs.
- Record 100 timing samples and p95 device latency before accepting the two-second target.

Official references:
- https://developer.apple.com/documentation/appclip/offering-live-activities-with-your-app-clip
- https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications
- https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md
