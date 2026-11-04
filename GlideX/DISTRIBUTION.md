# Glide — Distribution Guide

Everything needed to ship Glide: Developer ID direct download and Mac App Store.

---

## Prerequisites

| What | Where |
|---|---|
| Apple Developer Program | https://developer.apple.com ($99/year) |
| Xcode 15+ | Mac App Store |
| `create-dmg` | `brew install create-dmg` |
| `notarytool` | Bundled with Xcode ≥ 13 |

---

## 1 · Xcode Project Setup

### 1a · Sparkle Package (auto-updates)

1. File → Add Package Dependencies…
2. Enter `https://github.com/sparkle-project/Sparkle`
3. Add **Sparkle** to the **GlideX** target
4. `SparkleUpdater.swift` (already in the project) wraps it

### 1b · Info.plist keys to add

Open GlideX target → Info tab → add:

| Key | Type | Value |
|---|---|---|
| `SUFeedURL` | String | `https://getglide.app/appcast.xml` |
| `SUEnableAutomaticChecks` | Boolean | YES |
| `NSCalendarsUsageDescription` | String | Glide shows today's calendar events in your task panel. |
| `NSUserNotificationUsageDescription` | String | Glide sends deadline reminders for your tasks. |

> `LSUIElement` and `NSAccessibilityUsageDescription` should already be present from Phase 1.

### 1c · Entitlements (Developer ID build)

Use `GlideX.entitlements` with **App Sandbox OFF** for the Developer ID build.
The Accessibility + CGEventTap requirement is incompatible with the sandbox.

For the App Store build, see §4 below.

---

## 2 · Code Signing

### 2a · Create certificates

1. Xcode → Settings → Accounts → Manage Certificates → `+`
2. Create **Developer ID Application** (for direct download DMG)
3. Create **Mac App Distribution** + **Mac Installer Distribution** (for App Store)

### 2b · Configure the target

| Setting | Developer ID build | App Store build |
|---|---|---|
| Signing Certificate | `Developer ID Application` | `Mac App Distribution` |
| Provisioning Profile | None (automatic) | Mac App Store profile |
| App Sandbox | OFF | ON (see §4) |

---

## 3 · Direct Download (Developer ID + DMG)

### 3a · Build the DMG

```bash
# From GlideX/ directory
export DEVELOPER_ID="Developer ID Application: Your Name (XXXXXXXXXX)"
export TEAM_ID="XXXXXXXXXX"
export APPLE_ID="your@email.com"
export APPLE_APP_PASSWORD="xxxx-xxxx-xxxx-xxxx"   # App-specific password

./Scripts/make_dmg.sh --signed
```

The script will:
1. `xcodebuild archive` → `GlideX.xcarchive`
2. `xcodebuild -exportArchive` → `Glide.app`
3. `create-dmg` → `Glide-1.0.0.dmg`
4. `notarytool submit` → notarize
5. `stapler staple` → attach notarization ticket

### 3b · Publish

1. Upload `Glide-1.0.0.dmg` to your hosting server (e.g. Vercel `/public/releases/`)
2. Run Sparkle's `generate_appcast` to produce the `<enclosure>` signature:

```bash
# Download generate_appcast from the Sparkle release assets on GitHub
./bin/generate_appcast ./build/  # folder containing the DMG
```

3. Copy the generated `<item>` block into `appcast.xml`, update the `url` field, and deploy.

### 3c · App-specific password (for notarytool)

1. Go to https://appleid.apple.com → Sign-In and Security → App-Specific Passwords
2. Generate one labeled "Glide Notarization"
3. Store it in your shell profile or a `.env` file (never commit it)

---

## 4 · Mac App Store

### 4a · Sandbox adjustments

The App Store build **must** have App Sandbox enabled. CGEventTap requires the
`com.apple.security.temporary-exception.mach-lookup.global-name` entitlement.

Add to your App Store entitlements file:

```xml
<key>com.apple.security.app-sandbox</key>
<true/>
<key>com.apple.security.automation.apple-events</key>
<true/>
<!-- Accessibility for CGEventTap -->
<key>com.apple.security.temporary-exception.mach-lookup.global-name</key>
<array>
  <string>com.apple.coreservices.appleevents</string>
</array>
```

> Include a screen recording in the App Review notes showing the gesture use case and why Accessibility access is needed. Apple permits CGEventTap in sandboxed apps when the purpose is clearly demonstrated.

### 4b · Archive and upload

```bash
xcodebuild \
  -scheme GlideX \
  -configuration Release \
  -archivePath build/GlideX-AppStore.xcarchive \
  archive

xcodebuild \
  -exportArchive \
  -archivePath build/GlideX-AppStore.xcarchive \
  -exportPath build/appstore-export \
  -exportOptionsPlist Scripts/ExportOptions-AppStore.plist
```

`Scripts/ExportOptions-AppStore.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
  <key>method</key>
  <string>app-store-connect</string>
  <key>teamID</key>
  <string>XXXXXXXXXX</string>
</dict>
</plist>
```

### 4c · Upload to App Store Connect

```bash
xcrun altool --upload-app \
  --type macos \
  --file build/appstore-export/GlideX.pkg \
  --apple-id YOUR_APPLE_ID \
  --password YOUR_APP_SPECIFIC_PASSWORD
```

Or use **Xcode Organizer** (Window → Organizer → Distribute App → App Store Connect).

### 4d · App Store Connect checklist

- [ ] App name: **Glide**
- [ ] Bundle ID: `com.manasvpareek.Glide`
- [ ] Category: Productivity
- [ ] Age rating: 4+
- [ ] Screenshots: macOS 1440×900 (required)
- [ ] Privacy policy URL (required for notification permission usage)
- [ ] Review notes: explain CGEventTap gesture UX, include a demo video
- [ ] `SUFeedURL` key removed (App Store handles updates — remove Sparkle from the App Store build target)

---

## 5 · Versioning Scheme

| Field | Xcode Key | Convention |
|---|---|---|
| User-visible | `CFBundleShortVersionString` | `MAJOR.MINOR.PATCH` (e.g. `1.0.0`) |
| Build number | `CFBundleVersion` | Monotonically increasing integer (e.g. `42`) |

Bump `CFBundleVersion` on every upload to App Store Connect.
Bump `CFBundleShortVersionString` on every user-visible release.

Automate with:
```bash
xcrun agvtool next-version -all          # increments build number
xcrun agvtool new-marketing-version 1.1.0  # sets short version
```

---

## 6 · Release Checklist

```
[ ] Bump version + build number (agvtool)
[ ] Update CHANGELOG
[ ] Run ./Scripts/make_dmg.sh --signed
[ ] Run generate_appcast → update appcast.xml
[ ] Deploy landing/ to Vercel (git push → auto-deploy)
[ ] Upload to App Store Connect
[ ] Tag release in git: git tag v1.0.0 && git push --tags
```
