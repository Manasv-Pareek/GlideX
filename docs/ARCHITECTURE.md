# Architecture

Glide is a menu bar agent (`LSUIElement = YES`) with an optional main window. Everything is local-first and stored with SwiftData.

## Entry points

| File | Role |
|---|---|
| `App/GlideApp.swift` | `@main`. Declares the main window, Settings scene, and menu commands; attaches the SwiftData container. |
| `App/AppDelegate.swift` | Menu bar item, Accessibility gate, starts the gesture/hotkey/mouse-edge engines. |
| `App/SparkleUpdater.swift` | Wraps Sparkle for background update checks. |

## Opening the panel

Three independent triggers all end at `GlidePanelController`:

- `Core/GestureEngine` — a `CGEventTap` that detects a two-finger swipe starting near the left edge of the trackpad. Requires Accessibility permission.
- `Core/HotkeyEngine` — global keyboard shortcut (default `⌃⇧Space`).
- `Core/MouseEdgeMonitor` — opens the panel when the pointer is pushed against the left screen edge.

`Panel/GlidePanel` is a non-activating `NSPanel` hosting `GlidePanelView`; `ScrimWindow` dims the screen behind it.

## Data model (`Core/Models`)

`GlideTask`, `Project`, `Tag`, `SmartList`, `RecurrenceRule`, and `CustomCommand` are SwiftData `@Model` types. `ModelContainer+Glide.swift` builds the shared container used by both the panel and the main window.

## Input parsing

- `Panel/NaturalLanguageParser` — extracts dates, priority, `#project`, and `@tag` from Quick Add text.
- `Panel/CommandParser` and `CommandEngine` — parse and run commands (complete, reschedule, priority, filter) including user-defined custom commands.

## Integrations

- **Calendar** (`Core/Calendar`) — EventKit access, today's events, join-link extraction, RSVP.
- **Gmail** (`Core/Gmail`) — OAuth 2.0 with PKCE via a custom URL scheme; tokens stored in the Keychain (`KeychainHelper`). The client secret lives in the gitignored `GmailClientSecret.swift`.
- **Notifications** (`Core/Notifications`, `Core/BadgeScheduler`) — due-date reminders and the menu bar badge.
- **Siri / Spotlight** (`Intents/`) — `AddTaskIntent` and Core Spotlight indexing.

## Main window

`MainWindow/ContentView` is a three-column layout: `Sidebar` → `TaskList` → `Detail` (with subtasks and a recurrence editor). `CommandBar` provides the `⌘K` palette and `Guide` is the in-app feature guide.
