# Glide — Phase 1 Xcode Setup

## 1. Create the Xcode Project

1. Open Xcode → **File > New > Project**
2. Choose **macOS → App**
3. Fill in:
   - **Product Name:** `Glide`
   - **Bundle Identifier:** `com.yourname.Glide` (match your Apple Developer account)
   - **Interface:** `SwiftUI`
   - **Language:** `Swift`
   - **Storage:** `None` (SwiftData added in Phase 4)
4. Save the project **inside** this folder so the `.xcodeproj` sits alongside the `Glide/` source directory.

---

## 2. Wire Up the Source Files

Xcode scaffolds its own `ContentView.swift` and `Assets.xcassets`. Replace/add files:

1. **Delete** the generated `ContentView.swift` and the default `<AppName>App.swift`.
2. Drag the following folders into the Xcode project navigator (choose **"Create groups"**, not references):
   ```
   Glide/App/
   Glide/Core/
   Glide/Panel/          ← empty, used in Phase 3 & 5
   Glide/MainWindow/     ← empty, used in Phase 6
   Glide/Resources/
   ```
3. In the **project navigator**, replace the generated `Info.plist` with `Glide/Resources/Info.plist`:
   - Select the Glide target → **Info** tab → verify keys appear.

---

## 3. Target Settings

Select the **Glide** target → **Build Settings**:

| Setting | Value |
|---|---|
| Deployment Target | macOS 14.0 |
| Swift Language Version | Swift 5 |
| Marketing Version | 0.1.0 |
| Current Project Version | 1 |

Select the **Glide** target → **Signing & Capabilities**:

1. Set your **Team** (Apple Developer account).
2. Click **+ Capability** → add **App Sandbox**.
3. Click **+ Capability** → add **iCloud** → check **CloudKit** (used in Phase 4).
4. Under **Signing** → set **Provisioning Profile** to automatic.
5. Point **Entitlements File** to `Glide.entitlements`:
   - Build Settings → search "entitlements" → set path to `$(PROJECT_DIR)/Glide.entitlements`
6. Replace `iCloud.com.yourname.Glide` in `Glide.entitlements` with your actual CloudKit container ID (Xcode will create it when you enable iCloud above).

---

## 4. Info.plist — LSUIElement

The most important key for the background-agent behavior:

```
LSUIElement = YES
```

This is already in `Glide/Resources/Info.plist`. Confirm it appears in the **Info** tab of the target under **Custom macOS Application Target Properties**.

---

## 5. Build & Run

- **⌘B** to build. There should be zero errors.
- **⌘R** to run. Expected behaviour:
  - **No Dock icon** appears.
  - A **checkmark.circle menu bar icon** appears in the top-right.
  - If Accessibility permission hasn't been granted, macOS shows the system prompt **and** Glide shows its own onboarding window.
  - After granting permission in System Settings → Privacy & Security → Accessibility, the onboarding window detects it within ~1 second and dismisses itself.
  - The menu bar icon has **Open Glide**, **Settings…**, and **Quit Glide** items.

---

## 6. Folder Architecture Reference

```
Glide/
├── Glide.xcodeproj
├── Glide.entitlements
├── SETUP.md
└── Glide/
    ├── App/
    │   ├── GlideApp.swift                   ← @main entry point
    │   └── AppDelegate.swift                ← menu bar + accessibility gate
    ├── Core/
    │   ├── Permissions/
    │   │   ├── AccessibilityPermissionView.swift
    │   │   └── AccessibilityPermissionWindowController.swift
    │   ├── GestureEngine/                   ← Phase 2
    │   └── Models/                          ← Phase 4
    ├── Panel/                               ← Phase 3, 5
    ├── MainWindow/                          ← Phase 6
    └── Resources/
        └── Info.plist
```

---

## 7. Next Phase

**Phase 2 — Gesture Engine:** `CGEventTap` setup at `.cgSessionEventTap`, detecting
two-finger right swipe originating within 80 pt of the left screen edge, with velocity
thresholds and a cooldown timer. `GestureEngine.shared.start()` is already stubbed in
`AppDelegate.startGestureEngineWhenReady()`.
