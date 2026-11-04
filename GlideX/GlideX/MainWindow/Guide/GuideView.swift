import SwiftUI

// MARK: - Guide Data Model

/// A single documented feature or piece of behavior, shown inside a `GuideCategory`.
///
/// Rendered as an icon tile with a 1–3 word label — the full explanation
/// lives in `detail` and only surfaces as a hover tooltip, keeping the
/// on-screen guide skimmable rather than a wall of text.
private struct GuideFeature: Identifiable {
    let id = UUID()
    let title:    String
    let sfSymbol: String
    let detail:   String
    /// When true, an animated demo replaces the icon tile.
    var showsGestureDemo: Bool = false
}

/// A top-level, expandable section of the guide.
private struct GuideCategory: Identifiable {
    let id = UUID()
    let title:    String
    let sfSymbol: String
    let color:    Color
    let summary:  String
    let features: [GuideFeature]
}

// MARK: - Guide Content

/// Static reference content describing every user-facing feature in Glide.
///
/// Kept in sync with the actual implementation — update this alongside any
/// feature change so the in-app guide never drifts from real behavior.
private let guideCategories: [GuideCategory] = [

    GuideCategory(
        title: "Opening Glide",
        sfSymbol: "rectangle.portrait.and.arrow.right",
        color: .blue,
        summary: "Three ways to bring up the panel, plus opening the full window.",
        features: [
            GuideFeature(
                title: "Trackpad swipe",
                sfSymbol: "hand.draw",
                detail: "Swipe right with two fingers starting from the very left edge of your trackpad (roughly the leftmost 15% at the Medium sensitivity preset). Requires Accessibility permission. Adjust how easy this is to trigger in Settings → Gesture.",
                showsGestureDemo: true
            ),
            GuideFeature(
                title: "Mouse edge",
                sfSymbol: "cursorarrow.rays",
                detail: "Move the cursor to the left edge of the screen and hold it there for about a third of a second. Works with any pointing device and doesn't need Accessibility permission. Toggle it on/off in Settings → Shortcuts."
            ),
            GuideFeature(
                title: "⌃⇧Space",
                sfSymbol: "keyboard",
                detail: "Press ⌃⇧Space from anywhere to toggle the panel. Fully remappable in Settings → Shortcuts — click the shortcut field, press a new combo (must include a modifier key), or hit Reset to restore the default."
            ),
            GuideFeature(
                title: "Menu bar",
                sfSymbol: "menubar.rectangle",
                detail: "Click the Glide menu bar icon for a \"Toggle Panel\" item, plus quick badge info about what's due. Use \"Open Glide\" (⌘⇧G) to bring up the full main window instead of the panel."
            ),
            GuideFeature(
                title: "Closing it",
                sfSymbol: "escape",
                detail: "Press Esc, click anywhere outside the panel, or trigger it again. Glide returns focus to whatever app was frontmost before the panel opened."
            )
        ]
    ),

    GuideCategory(
        title: "Quick Add",
        sfSymbol: "text.badge.plus",
        color: .green,
        summary: "Type a task in plain English — dates, priority, projects, and tags are parsed automatically.",
        features: [
            GuideFeature(
                title: "Dates",
                sfSymbol: "calendar",
                detail: "\"today\", \"tomorrow\", \"next week\", \"next month\", or a weekday name (\"friday\") sets the due date to that day's next occurrence."
            ),
            GuideFeature(
                title: "Priority",
                sfSymbol: "flag.fill",
                detail: "\"high\" / \"p1\" / \"!!\" for High, \"medium\" / \"p2\" / \"!\" for Medium, \"low\" / \"p3\" for Low."
            ),
            GuideFeature(
                title: "#Project @tag",
                sfSymbol: "tag.fill",
                detail: "\"#ProjectName\" assigns an existing project by name; \"@tagname\" applies a tag, creating it on the fly if it doesn't exist yet."
            ),
            GuideFeature(
                title: "Example",
                sfSymbol: "text.quote",
                detail: "\"Review PRs tomorrow high #Work @urgent\" creates a task titled \"Review PRs\", due tomorrow, High priority, in the Work project, tagged urgent. Any leftover words become the title."
            ),
            GuideFeature(
                title: "⌘D · ⌘⇧P",
                sfSymbol: "command",
                detail: "With the quick-add field focused and empty, press ⌘D for a due-date popover (with Today/Tomorrow/Weekend/Next Week chips, a calendar, and an optional time range) or ⌘⇧P for the priority popover."
            ),
            GuideFeature(
                title: "Notes & sync",
                sfSymbol: "note.text",
                detail: "Tap the \"…\" button (or swipe down on the input field on a trackpad) to reveal Notes, Location, and toggles to also add the task to Calendar or Reminders."
            )
        ]
    ),

    GuideCategory(
        title: "Commands",
        sfSymbol: "terminal.fill",
        color: .purple,
        summary: "Type an action instead of a task to bulk-edit or filter what the panel shows.",
        features: [
            GuideFeature(
                title: "How it works",
                sfSymbol: "questionmark.circle.fill",
                detail: "If the first word is a recognized command verb and you type at least two words, Glide switches to command mode and shows a live preview of what will happen before you run it."
            ),
            GuideFeature(
                title: "Complete",
                sfSymbol: "checkmark.circle.fill",
                detail: "mark, complete, done, finish, close — e.g. \"mark all done\" or \"mark @urgent done\"."
            ),
            GuideFeature(
                title: "Reschedule",
                sfSymbol: "calendar.badge.clock",
                detail: "move, reschedule, push, snooze, defer — e.g. \"move overdue to next week\" or \"move #Design to friday\"."
            ),
            GuideFeature(
                title: "Set priority",
                sfSymbol: "flag.fill",
                detail: "set, make, change, prioritize — e.g. \"set #Work to high priority\"."
            ),
            GuideFeature(
                title: "Clear",
                sfSymbol: "trash.fill",
                detail: "clear, delete, remove, purge (followed by \"completed\") — e.g. \"clear completed\"."
            ),
            GuideFeature(
                title: "Filter",
                sfSymbol: "line.3.horizontal.decrease.circle.fill",
                detail: "show, find, filter, list, view — e.g. \"show overdue\". Target a project (#Name), tag (@name), priority, or a smart list keyword (today, overdue, unplanned, scheduled, pinned, all)."
            )
        ]
    ),

    GuideCategory(
        title: "Custom Commands",
        sfSymbol: "wand.and.stars",
        color: .indigo,
        summary: "Save your own shortcuts for command phrases you use often.",
        features: [
            GuideFeature(
                title: "Create",
                sfSymbol: "plus.circle.fill",
                detail: "In Settings → Commands, define a short trigger word (e.g. \"eod\"), a label, an icon, and the full command phrase it should run (e.g. \"move today to tomorrow\"). A live preview confirms whether the phrase is valid before you save."
            ),
            GuideFeature(
                title: "Run",
                sfSymbol: "bolt.fill",
                detail: "Type the trigger into the command bar and press Return to run the expanded command. When the field is empty and focused, your saved commands also appear as tappable suggestion chips (up to 6)."
            )
        ]
    ),

    GuideCategory(
        title: "Focus Pin",
        sfSymbol: "pin.fill",
        color: .pink,
        summary: "Keep up to three important tasks visible in a small floating widget, even outside the Glide panel.",
        features: [
            GuideFeature(
                title: "Pin a task",
                sfSymbol: "pin.fill",
                detail: "Right-click a task and choose \"Pin to Focus\", or toggle Pinned in the task's detail view. Pinning shows the Focus Pin widget automatically; unpinning all tasks hides it."
            ),
            GuideFeature(
                title: "The widget",
                sfSymbol: "rectangle.on.rectangle",
                detail: "Floats above every window, including the Glide panel, near the lower-left of your screen — drag it wherever you like. Each row has a checkbox to complete (and unpin) the task, plus a dedicated unpin button."
            )
        ]
    ),

    GuideCategory(
        title: "Calendar",
        sfSymbol: "calendar",
        color: .orange,
        summary: "Glide reads your calendar to show today's events, surface join links, and handle RSVPs.",
        features: [
            GuideFeature(
                title: "Connect",
                sfSymbol: "link",
                detail: "Grant Calendar (and optionally Reminders) access from Settings → General, or from the access-grant prompts shown wherever calendar features appear. Events refresh automatically whenever Calendar.app changes."
            ),
            GuideFeature(
                title: "See events",
                sfSymbol: "eye.fill",
                detail: "Today's events appear in a dedicated section of the panel, and are interleaved chronologically with tasks in the main window's Today and Scheduled views. Events are read-only; dismissing one only hides it in Glide."
            ),
            GuideFeature(
                title: "Create",
                sfSymbol: "calendar.badge.plus",
                detail: "From the quick-add bar's sync toggles, or from a task's \"Sync & Export\" section, add a task to Calendar or Reminders with one tap."
            ),
            GuideFeature(
                title: "Join links",
                sfSymbol: "video.fill",
                detail: "Glide detects Zoom, Google Meet, Microsoft Teams, Webex, and GoToMeeting links in an event's URL or notes and shows a \"Join\" button once the meeting is starting within 30 minutes."
            ),
            GuideFeature(
                title: "RSVP",
                sfSymbol: "checkmark.seal.fill",
                detail: "Events in the next 7 days where you're a pending Google Calendar attendee appear in a \"Needs Response\" section with inline Accept / Maybe / Decline buttons."
            )
        ]
    ),

    GuideCategory(
        title: "Gmail",
        sfSymbol: "envelope.fill",
        color: .red,
        summary: "Turn starred emails into tasks without leaving Glide.",
        features: [
            GuideFeature(
                title: "Connect",
                sfSymbol: "at",
                detail: "Sign in with Google from Settings → Accounts. Glide only reads the subject, sender, and thread ID of starred emails to display them — no email content is stored."
            ),
            GuideFeature(
                title: "Import",
                sfSymbol: "tray.and.arrow.down.fill",
                detail: "Starred threads appear in a Gmail section of the panel. Tap a row to open the thread in your browser, or tap \"+\" to import it as a task — the subject becomes the title, and phrases like \"by Friday\" or \"high priority\" in the email snippet are parsed automatically, same as quick add. Importing removes the star in Gmail so it won't show up again."
            )
        ]
    ),

    GuideCategory(
        title: "Notifications",
        sfSymbol: "bell.badge.fill",
        color: .yellow,
        summary: "Reminders for due tasks, plus a menu bar icon that adapts through the day.",
        features: [
            GuideFeature(
                title: "Reminders",
                sfSymbol: "bell.fill",
                detail: "Every task with a future due date gets a local notification. From the notification, tap \"Mark Complete\" or \"Snooze 1 Hour\", or tap the banner itself to open Glide. Manage permission or clear all pending reminders in Settings → Notifications."
            ),
            GuideFeature(
                title: "Menu bar badge",
                sfSymbol: "app.badge.fill",
                detail: "The icon and its dropdown summary change with the time of day — a fuller count in the morning, overdue/high-priority focus midday, a remaining-today nudge in the afternoon, and a tomorrow preview in the evening. It switches to a calendar badge when a meeting is imminent, or a red exclamation mark whenever something is overdue."
            )
        ]
    ),

    GuideCategory(
        title: "Main Window",
        sfSymbol: "sidebar.left",
        color: .teal,
        summary: "The full three-column view — sidebar, task list, and task detail — opened with ⌘⇧G.",
        features: [
            GuideFeature(
                title: "Sidebar",
                sfSymbol: "sidebar.left",
                detail: "Five built-in smart lists (Today, Overdue, Unplanned, High Priority, Completed) as colored cards, plus your Inbox and Projects below. Each project can have its own name, SF Symbol icon, and color."
            ),
            GuideFeature(
                title: "Task list",
                sfSymbol: "list.bullet",
                detail: "Filter with the search field, or use the \"Sort & Filter\" menu to sort by due date, priority, title, or creation date and toggle completed tasks. Tasks are grouped into Overdue, Today, Scheduled, Unplanned, and Completed, with calendar events shown alongside. Completed tasks are automatically cleared after 7 days. Press ⌘N to add a new task."
            ),
            GuideFeature(
                title: "Task detail",
                sfSymbol: "doc.text.fill",
                detail: "Edit title, notes, location, due date/time range, priority, project, tags, and pin status — changes save automatically. Add subtasks inline, set up a repeating schedule, or sync the task to Calendar/Reminders from the \"Sync & Export\" section."
            ),
            GuideFeature(
                title: "Subtasks",
                sfSymbol: "checklist",
                detail: "Add a checklist of subtasks under any task. Completing the parent task doesn't require completing subtasks first, and deleting a task removes its subtasks too."
            ),
            GuideFeature(
                title: "Repeat",
                sfSymbol: "repeat",
                detail: "Turn on Repeat in a task's detail view to set a Daily/Weekly/Monthly/Yearly schedule with an interval and optional end date — shown as a small repeat badge on the task row."
            ),
            GuideFeature(
                title: "⌘K palette",
                sfSymbol: "command.square.fill",
                detail: "Press ⌘K anywhere in the main window for a fast, fuzzy search across tasks, projects, and smart lists. Arrow keys navigate, Return selects, Esc dismisses."
            )
        ]
    ),

    GuideCategory(
        title: "Siri & Spotlight",
        sfSymbol: "mic.fill",
        color: .mint,
        summary: "Add tasks by voice, or find them system-wide.",
        features: [
            GuideFeature(
                title: "Siri",
                sfSymbol: "mic.fill",
                detail: "Say \"Add a task in Glide\", \"Create a task in Glide\", or \"Add to my Glide list\" — Siri will ask for the title, and you can set a due date and priority as part of the shortcut."
            ),
            GuideFeature(
                title: "Spotlight",
                sfSymbol: "magnifyingglass",
                detail: "Every task is indexed in macOS Spotlight by title, notes, tags, and due date, so you can search for it system-wide with ⌘Space."
            )
        ]
    ),

    GuideCategory(
        title: "Shortcuts",
        sfSymbol: "keyboard",
        color: .brown,
        summary: "The shortcuts baked into Glide.",
        features: [
            GuideFeature(title: "⌃⇧Space", sfSymbol: "keyboard",       detail: "Toggle the trackpad-edge panel (remappable in Settings → Shortcuts)."),
            GuideFeature(title: "⌘⇧G",     sfSymbol: "macwindow",           detail: "Open Glide's main window."),
            GuideFeature(title: "⌘K",      sfSymbol: "command.square.fill", detail: "Open the command palette in the main window."),
            GuideFeature(title: "⌘N",      sfSymbol: "plus.square.fill",    detail: "Create a new task in the main window's task list."),
            GuideFeature(title: "⌘D",      sfSymbol: "calendar",            detail: "Open the due-date popover in the quick-add bar."),
            GuideFeature(title: "⌘⇧P",     sfSymbol: "flag.fill",           detail: "Open the priority popover in the quick-add bar."),
            GuideFeature(title: "Esc",     sfSymbol: "escape",              detail: "Dismiss the panel, the command palette, or cancel shortcut recording."),
            GuideFeature(title: "⌘,",      sfSymbol: "gearshape.fill",      detail: "Open Settings."),
            GuideFeature(title: "⌘Q",      sfSymbol: "power",               detail: "Quit Glide.")
        ]
    ),

    GuideCategory(
        title: "Settings & Privacy",
        sfSymbol: "gearshape.fill",
        color: .gray,
        summary: "Where to configure Glide, and what permissions it asks for and why.",
        features: [
            GuideFeature(
                title: "Tabs",
                sfSymbol: "slider.horizontal.3",
                detail: "General (launch at login, appearance, calendar connection), Gesture (trackpad sensitivity), Shortcuts (global hotkey and mouse-edge toggle), Notifications, Accounts (Gmail), and Commands (custom commands) — open with ⌘,."
            ),
            GuideFeature(
                title: "Accessibility",
                sfSymbol: "accessibility",
                detail: "Needed only for the trackpad-edge swipe and the global keyboard shortcut, both of which read low-level input events. The mouse-edge-hover trigger works without it. Glide reads gesture and key events locally to detect the trigger — nothing is collected or transmitted."
            ),
            GuideFeature(
                title: "Calendar",
                sfSymbol: "calendar.badge.checkmark",
                detail: "Requested the first time you use a calendar feature; needed to show events and to create events/reminders from tasks."
            ),
            GuideFeature(
                title: "Gmail",
                sfSymbol: "lock.shield.fill",
                detail: "Read and modify access is used only to show starred emails and let you import them as tasks; email content itself is never stored."
            )
        ]
    )
]

// MARK: - GuideView

/// Full-window feature guide, shown when `.guide` is selected in the sidebar.
///
/// Presented as an infographic — a board of colored category tiles, each
/// with a one-line description and a grid of feature icon chips. Cards are
/// packed into balanced columns (like a Pinterest board) instead of a rigid
/// grid, so a tall card never leaves an awkward gap next to a short one.
///
/// Categories behave like tabs: only one can be open at a time, and the
/// open one gets a light blue highlight. Opening a second closes the first.
struct GuideView: View {

    @State private var expandedCategoryID: UUID? = guideCategories.first?.id
    @State private var searchText = ""

    private let columnWidth: CGFloat = 300

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                if filteredCategories.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .padding(.top, 80)
                } else {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(balancedColumns(width: proxy.size.width).enumerated()), id: \.offset) { _, column in
                            VStack(spacing: 14) {
                                ForEach(column) { category in
                                    CategoryPoster(
                                        category: category,
                                        features: filteredFeatures(in: category),
                                        isExpanded: Binding(
                                            get: { !searchText.isEmpty || expandedCategoryID == category.id },
                                            set: { isOn in
                                                guard searchText.isEmpty else { return }
                                                // Opening this tab closes whichever one was open before it.
                                                expandedCategoryID = isOn ? category.id : nil
                                            }
                                        )
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .navigationTitle("Guide")
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search")
        .animation(.easeInOut(duration: 0.15), value: searchText)
    }

    // MARK: - Column Balancing

    /// Greedily assigns each category to whichever column currently has the
    /// smallest estimated content height, producing a packed, even-looking
    /// board instead of a grid with locked row heights.
    private func balancedColumns(width: CGFloat) -> [[GuideCategory]] {
        let columnCount = max(1, Int(width / columnWidth))
        var columns = Array(repeating: [GuideCategory](), count: columnCount)
        var heights = Array(repeating: 0, count: columnCount)

        for category in filteredCategories {
            let shortest = heights.indices.min { heights[$0] < heights[$1] } ?? 0
            columns[shortest].append(category)
            heights[shortest] += estimatedWeight(of: category)
        }
        return columns
    }

    private func estimatedWeight(of category: GuideCategory) -> Int {
        let chipCount = filteredFeatures(in: category).count
        let chipRows  = Int(ceil(Double(chipCount) / 3.0))
        return 90 + chipRows * 82
    }

    // MARK: - Filtering

    private func categoryMatches(_ category: GuideCategory) -> Bool {
        guard !searchText.isEmpty else { return true }
        if category.title.localizedCaseInsensitiveContains(searchText) ||
            category.summary.localizedCaseInsensitiveContains(searchText) {
            return true
        }
        return category.features.contains {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.detail.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredCategories: [GuideCategory] {
        guideCategories.filter(categoryMatches)
    }

    private func filteredFeatures(in category: GuideCategory) -> [GuideFeature] {
        guard !searchText.isEmpty else { return category.features }
        // If the category itself matched on title/summary, show every feature.
        if category.title.localizedCaseInsensitiveContains(searchText) ||
            category.summary.localizedCaseInsensitiveContains(searchText) {
            return category.features
        }
        return category.features.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.detail.localizedCaseInsensitiveContains(searchText)
        }
    }
}

// MARK: - Category Poster

/// A single infographic tile for one `GuideCategory`: a translucent glass
/// card with a bold icon + title + one-line description that expands into
/// a grid of feature icon chips. Chips are muted by default — tapping one
/// makes it pop and opens an info card with the full explanation, so
/// nothing needs to be guessed from an icon alone.
///
/// Every card shares one translucent grey tint (rather than a color per
/// category) for a calmer, more uniform board.
private struct CategoryPoster: View {
    let category: GuideCategory
    let features: [GuideFeature]
    @Binding var isExpanded: Bool

    @State private var selectedFeatureID: UUID?

    /// The single translucent grey used everywhere in the guide — icon
    /// badges, borders, selected chips, and info cards.
    private var tint: Color { .gray }

    /// Light blue highlight for whichever tab is currently open.
    private var openTint: Color { .blue }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if isExpanded {
                content
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isExpanded ? openTint.opacity(0.12) : tint.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isExpanded ? openTint.opacity(0.5) : tint.opacity(0.25), lineWidth: isExpanded ? 1.5 : 1)
        )
        .animation(.easeOut(duration: 0.2), value: isExpanded)
    }

    private var header: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: category.sfSymbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(
                        (isExpanded ? openTint : tint).opacity(isExpanded ? 0.55 : 0.4),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder((isExpanded ? openTint : tint).opacity(0.3), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title)
                        .font(.title3.bold())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(category.summary)
                        .font(.subheadline)
                        .foregroundStyle(Color.primary.opacity(0.7))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.caption.bold())
                    .foregroundStyle(isExpanded ? openTint : Color.secondary)
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
                    .padding(.top, 3)
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var content: some View {
        let selected = features.first { $0.id == selectedFeatureID }

        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 82, maximum: 100), spacing: 6)], spacing: 10) {
                ForEach(features) { feature in
                    FeatureChip(
                        feature: feature,
                        tint: tint,
                        isSelected: feature.id == selectedFeatureID,
                        action: { toggle(feature) }
                    )
                }
            }
            if let selected {
                InfoCard(feature: selected)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .padding(EdgeInsets(top: 0, leading: 12, bottom: 12, trailing: 12))
        .animation(.spring(response: 0.32, dampingFraction: 0.75), value: selectedFeatureID)
    }

    private func toggle(_ feature: GuideFeature) {
        selectedFeatureID = (selectedFeatureID == feature.id) ? nil : feature.id
    }
}

// MARK: - Feature Chip

/// One icon + a 1–3 word label, muted grey until tapped. Tapping pops it
/// into a light blue — a lighter shade of the same blue used to mark the
/// open category tab, so the hierarchy reads as "tab open, chip open
/// within it" — and tells the parent to show its info card. A gesture
/// feature (like the trackpad swipe) uses the same icon-sized badge, just
/// with a small looping animation instead of a static glyph.
private struct FeatureChip: View {
    let feature:    GuideFeature
    let tint:       Color
    let isSelected: Bool
    let action:     () -> Void

    @State private var isHovering = false

    /// Lighter shade of the category's open-tab blue, used for a selected chip.
    private var selectedTint: Color { .blue }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isSelected ? selectedTint.opacity(0.45) : tint.opacity(isHovering ? 0.28 : 0.16))
                    if feature.showsGestureDemo {
                        SwipeGlyph(symbol: feature.sfSymbol, tint: isSelected ? selectedTint : tint, isSelected: isSelected)
                    } else {
                        Image(systemName: feature.sfSymbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isSelected ? .white : tint)
                    }
                }
                .frame(width: 42, height: 42)
                .scaleEffect(isSelected ? 1.12 : (isHovering ? 1.06 : 1.0))
                .shadow(color: isSelected ? selectedTint.opacity(0.35) : .clear, radius: 6)
                Text(feature.title)
                    .font(.footnote.weight(isSelected ? .bold : .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.85))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovering)
    }
}

// MARK: - Swipe Glyph

/// A tiny looping animation for gesture-based features: the icon glides
/// left-to-right and fades near the end, hinting at the swipe motion —
/// scaled to fit inside the same icon badge every other chip uses.
private struct SwipeGlyph: View {
    let symbol:     String
    let tint:       Color
    let isSelected: Bool

    private enum Phase: CaseIterable, Equatable { case start, sliding, arrived }

    var body: some View {
        PhaseAnimator(Phase.allCases) { phase in
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(isSelected ? .white : tint)
                .offset(x: xOffset(phase))
                .opacity(opacity(phase))
        } animation: { phase in
            switch phase {
            case .start:   return .easeOut(duration: 0.01)
            case .sliding: return .easeInOut(duration: 0.55)
            case .arrived: return .easeIn(duration: 0.35)
            }
        }
        .accessibilityHidden(true)
    }

    private func xOffset(_ phase: Phase) -> CGFloat {
        switch phase {
        case .start:             return -7
        case .sliding, .arrived: return 7
        }
    }

    private func opacity(_ phase: Phase) -> Double {
        phase == .arrived ? 0.35 : 1
    }
}

// MARK: - Info Card

/// The readable explanation for whichever feature was last tapped in this
/// category. Uses the same light blue as the selected chip, so it visibly
/// belongs to it — a lighter "tab under a tab" nested inside the open card.
private struct InfoCard: View {
    let feature: GuideFeature

    private let tint: Color = .blue

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: feature.sfSymbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(tint.opacity(0.5), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Text(feature.detail)
                    .font(.callout)
                    .foregroundStyle(Color.primary.opacity(0.8))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tint.opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }
}

#Preview {
    GuideView()
        .frame(width: 700, height: 800)
}
