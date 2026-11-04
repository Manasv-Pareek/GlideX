# Glide

A native macOS smart to-do list that lives one swipe away. Two-finger swipe from the left edge of the trackpad and a task panel slides in over whatever you're doing — add, complete, and reschedule tasks without switching apps.

Built with Swift, SwiftUI, and SwiftData.

## Features

- **Edge panel** — open with a left-edge trackpad swipe, a mouse edge flick, `⌃⇧Space`, or the menu bar icon
- **Quick Add with natural language** — `Submit report Friday high #School @urgent` sets the date, priority, project, and tag
- **Smart groups** — Pinned, Overdue, Today, and Upcoming update automatically
- **Commands and custom commands** — complete, reschedule, prioritise, or filter tasks by typing; define your own shortcuts
- **Focus Pin** — pin one task as a floating widget
- **Calendar** — today's events, meeting join links, and RSVP in the panel
- **Gmail** — import emails as tasks (OAuth, read/modify scopes)
- **Main window** — sidebar, task list, task detail, subtasks, recurrence, and a `⌘K` command bar
- **Siri and Spotlight** — App Intents for adding tasks; tasks are indexed in Spotlight
- **Reminders and menu bar badge** for due tasks
- **Auto-updates** via Sparkle

## Repository layout

```
Glide/
├── GlideX/                     macOS app (Xcode project)
│   ├── GlideX.xcodeproj
│   ├── GlideX/
│   │   ├── App/                entry point, AppDelegate, Sparkle updater
│   │   ├── Core/               models, gesture/hotkey engines, calendar, Gmail, notifications
│   │   ├── Panel/              the edge panel UI and command parsing
│   │   ├── MainWindow/         sidebar, task list, detail, command bar, guide
│   │   ├── Settings/           settings tabs
│   │   ├── Onboarding/         first-run and Accessibility permission flow
│   │   ├── Intents/            App Intents and Spotlight indexing
│   │   └── Resources/          Info.plist, helpers
│   ├── Scripts/make_dmg.sh     build, sign, and package a DMG
│   ├── appcast.xml             Sparkle update feed
│   └── DISTRIBUTION.md         signing, notarization, and release guide
├── landing/                    marketing site (Next.js + Tailwind, deployed on Vercel)
├── docs/                       architecture notes, project overview, legacy setup notes
└── .github/                    CI workflows, issue and PR templates
```

## Requirements

- macOS 26.5 or later (deployment target)
- Xcode 26 or later
- An Apple Developer team for signing (the project uses automatic signing)
- Node.js 18+ for the landing page

## Getting started

1. Clone the repository.
2. Create the Gmail secret file (it is gitignored):
   ```bash
   cp GlideX/GlideX/Core/Gmail/GmailClientSecret.swift.example \
      GlideX/GlideX/Core/Gmail/GmailClientSecret.swift
   ```
   Then paste the real OAuth client secret from Google Cloud Console.
3. Open `GlideX/GlideX.xcodeproj` in Xcode. Swift Package Manager resolves Sparkle automatically.
4. Select your team under **Signing & Capabilities**, then build and run (`⌘R`).
5. On first launch, grant Accessibility permission when prompted. The gesture engine needs it to read trackpad events.

### Landing page

```bash
cd landing
npm install
npm run dev      # http://localhost:3000
```

## Releasing

See [`GlideX/DISTRIBUTION.md`](GlideX/DISTRIBUTION.md). In short:

```bash
cd GlideX
./Scripts/make_dmg.sh            # local test build
./Scripts/make_dmg.sh --signed   # Developer ID signed + notarized
```

Then update `appcast.xml` with Sparkle's `generate_appcast` and redeploy the landing site.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Distribution guide](GlideX/DISTRIBUTION.md)
- [Project overview (PDF)](docs/Glide_Project_Overview.pdf)
- [Changelog](CHANGELOG.md)

## License

Proprietary. All rights reserved. See [LICENSE](LICENSE).
