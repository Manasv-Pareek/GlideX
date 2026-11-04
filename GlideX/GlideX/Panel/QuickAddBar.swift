import SwiftUI
import SwiftData
import Combine

/// Unified command + task-add bar anchored at the bottom of the swipe panel.
///
/// **Modes (auto-detected per keystroke):**
/// - *Task-add* — default; NLP parses title, date, priority, project, tags.
/// - *Command* — activated when the first word is a recognised command verb
///   (mark, move, reschedule, set, clear, show…) followed by at least one
///   more word. Shows a preview chip with affected-count before execution.
///
/// **Command examples:**
/// ```
/// mark all done
/// move overdue to next week
/// move #Design to friday
/// set #Work to high priority
/// mark @urgent done
/// clear completed
/// show overdue
/// ```
struct QuickAddBar: View {

    @Environment(\.modelContext) private var context

    // All tasks needed for command preview counts
    @Query private var allTasks:        [GlideTask]
    @Query private var projects:        [Project]
    @Query private var tags:            [Tag]
    @Query(sort: \CustomCommand.sortOrder)
    private var customCommands: [CustomCommand]

    // ── Input ──────────────────────────────────────────────────────────────
    @State private var text          = ""
    @FocusState private var focused: Bool

    // ── Task-add detail panel ──────────────────────────────────────────────
    @State private var showDetails      = false
    @State private var detailDueDate:   Date?   = nil
    @State private var detailStartTime: Date?   = nil
    @State private var detailEndTime:   Date?   = nil
    @State private var detailPriority:  Priority? = nil
    @State private var detailNotes      = ""
    @State private var detailLocation   = ""
    @State private var addToCalendar    = false
    @State private var addToReminders   = false

    // ── Quick-action popovers (tappable chips / icon buttons) ───────────────
    @State private var showDatePopover     = false
    @State private var showPriorityPopover = false

    // ── Placeholder cycling (teaches NLP syntax when idle) ───────────────────
    @State private var placeholderTick = 0
    private let placeholderExamples = [
        "Add a task or type a command…",
        "Buy milk tomorrow 5pm #errands",
        "Finish deck high priority @work",
        "Call Sam next monday #calls",
        "mark all done",
        "move overdue to next week"
    ]

    // ── Command feedback ───────────────────────────────────────────────────
    @State private var commandResult:   CommandActionResult? = nil
    @State private var resultTimer:     Timer?               = nil

    @ObservedObject private var calManager = CalendarManager.shared

    // MARK: - Computed State

    /// If the input exactly matches a custom command trigger, returns that command.
    private var matchedCustomCommand: CustomCommand? {
        let lower = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !lower.isEmpty else { return nil }
        return customCommands.first { $0.trigger.lowercased() == lower }
    }

    /// The text fed to CommandParser.
    /// Custom command triggers expand to their full commandText before parsing.
    private var expandedText: String {
        matchedCustomCommand?.commandText ?? text
    }

    /// Parses input (or its custom-command expansion) on every keystroke.
    private var parsedCommand: ParsedCommand {
        CommandParser.parse(expandedText)
    }

    private var isCommandMode: Bool {
        !text.isEmpty && parsedCommand.isCommand
    }

    /// Live NLP parse used only in task-add mode.
    private var nlpParsed: ParsedTaskInput {
        NaturalLanguageParser.parse(text)
    }

    private var commandPreview: CommandPreview? {
        guard isCommandMode else { return nil }
        return CommandEngine.preview(parsedCommand, tasks: allTasks)
    }

    // Explicit date picker wins; fall back to NLP.
    private var effectiveDueDate: Date? {
        guard let date = detailDueDate ?? nlpParsed.dueDate else { return nil }
        guard let start = detailStartTime else { return date }
        let cal   = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        let t     = cal.dateComponents([.hour, .minute], from: start)
        comps.hour = t.hour; comps.minute = t.minute
        return cal.date(from: comps) ?? date
    }

    private var effectiveEndTime: Date? {
        guard let date = detailDueDate ?? nlpParsed.dueDate,
              let end  = detailEndTime else { return nil }
        let cal   = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        let t     = cal.dateComponents([.hour, .minute], from: end)
        comps.hour = t.hour; comps.minute = t.minute
        return cal.date(from: comps) ?? date
    }

    // Explicit priority picker wins; fall back to NLP.
    private var effectivePriority: Priority {
        detailPriority ?? nlpParsed.priority
    }

    /// Rotates through example commands while idle to teach the NLP syntax passively.
    private var currentPlaceholder: String {
        if isCommandMode { return "Type a command…" }
        if focused || !text.isEmpty { return "Add a task or type a command…" }
        return placeholderExamples[placeholderTick % placeholderExamples.count]
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            Divider()

            // Feedback / preview area (mutually exclusive)
            if let result = commandResult {
                resultBanner(result)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if isCommandMode, let preview = commandPreview {
                commandPreviewChip(preview)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if focused && text.isEmpty && !customCommands.isEmpty {
                customCommandSuggestions
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if focused && !text.isEmpty && !showDetails {
                taskParsePreview
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Detail panel (task-add mode only)
            if showDetails && !isCommandMode {
                expandedDetails
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            inputRow
        }
        .background(.regularMaterial)
        .animation(.easeInOut(duration: 0.18),
                   value: focused && !text.isEmpty && !showDetails && !isCommandMode)
        .animation(.easeInOut(duration: 0.15), value: focused && text.isEmpty)
        .animation(.spring(response: 0.32, dampingFraction: 0.80), value: showDetails)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isCommandMode)
        .animation(.easeInOut(duration: 0.18), value: commandResult?.message)
        .onReceive(Timer.publish(every: 2.6, on: .main, in: .common).autoconnect()) { _ in
            guard !focused, text.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.25)) { placeholderTick += 1 }
        }
        // Tell the panel controller to pause its click-outside-dismiss check while
        // either popover (date or priority) is open — those render in windows
        // outside `panel.frame` and would otherwise register as an outside click.
        .onChange(of: showDatePopover)     { _, _ in syncAuxiliaryPresentationFlag() }
        .onChange(of: showPriorityPopover) { _, _ in syncAuxiliaryPresentationFlag() }
    }

    private func syncAuxiliaryPresentationFlag() {
        GlidePanelController.shared.isAuxiliaryPresentationOpen = showDatePopover || showPriorityPopover
    }

    // MARK: - Input Row

    private var inputRow: some View {
        HStack(spacing: 10) {
            // Mode icon: bolt in command mode, plus in task-add mode
            Image(systemName: isCommandMode ? "bolt.fill" : "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(
                    isCommandMode
                        ? (commandPreview?.color ?? .accentColor)
                        : (text.isEmpty ? Color.secondary.opacity(0.4) : .accentColor)
                )
                .scaleEffect(focused && !isCommandMode && text.isEmpty ? 1.1 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: focused)
                .animation(.easeInOut(duration: 0.15), value: isCommandMode)

            TextField(currentPlaceholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($focused)
                .onSubmit(submit)
                // Hidden shortcut triggers — ⌘D (due date), ⌘⇧P (priority).
                // Layered behind the field (not an HStack sibling) so they can't
                // introduce stray spacing or intercept clicks.
                .background(
                    Group {
                        if !isCommandMode {
                            Button("") { showDatePopover = true }
                                .keyboardShortcut("d", modifiers: .command)
                            Button("") { showPriorityPopover = true }
                                .keyboardShortcut("p", modifiers: [.command, .shift])
                        }
                    }
                    .opacity(0)
                    .allowsHitTesting(false)
                )

            if !isCommandMode, focused, text.isEmpty {
                Text("⌘D · ⌘⇧P")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .transition(.opacity)
            }

            // Quick-action icons — hidden in command mode
            if !isCommandMode {
                Button { showDatePopover = true } label: {
                    Image(systemName: effectiveDueDate != nil ? "calendar.circle.fill" : "calendar")
                        .font(.callout)
                        .foregroundStyle(effectiveDueDate != nil ? Color.blue : Color.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help("Due date (⌘D)")
                .popover(isPresented: $showDatePopover, arrowEdge: .bottom) { dueDatePopoverContent }

                Button { showPriorityPopover = true } label: {
                    Image(systemName: effectivePriority != .none ? "flag.fill" : "flag")
                        .font(.callout)
                        .foregroundStyle(effectivePriority != .none
                                         ? (Color(hex: effectivePriority.color) ?? .orange)
                                         : Color.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help("Priority (⌘⇧P)")
                .popover(isPresented: $showPriorityPopover, arrowEdge: .bottom) { priorityPopoverContent }

                Button {
                    withAnimation { showDetails.toggle() }
                } label: {
                    Image(systemName: showDetails ? "ellipsis.circle.fill" : "ellipsis.circle")
                        .font(.callout)
                        .foregroundStyle(showDetails ? Color.accentColor : Color.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help(showDetails ? "Collapse details" : "Notes, location & sync")
            }

            if !text.isEmpty {
                Button { clearInput() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)

                // "Run" in command mode, "Add" in task-add mode
                if isCommandMode {
                    if let preview = commandPreview, preview.canExecute {
                        Button("Run", action: runCommand)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .tint(preview.color)
                    }
                } else {
                    Button("Add", action: addTask)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(focused ? 0.05 : 0.03))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    focused ? Color.accentColor.opacity(0.5) : Color.secondary.opacity(0.15),
                    lineWidth: focused ? 1.5 : 1
                )
        )
        .shadow(color: focused ? Color.accentColor.opacity(0.15) : .clear, radius: 8, y: 2)
        // Two-finger swipe down on the pill reveals notes/location/sync details —
        // an on-brand alternative to clicking the ellipsis, echoing the app's
        // left-edge trackpad gesture panel elsewhere in Glide.
        .onTrackpadSwipeDown {
            guard !isCommandMode, !showDetails else { return }
            withAnimation { showDetails = true }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .animation(.easeInOut(duration: 0.18), value: focused)
    }

    // MARK: - Command Preview Chip

    private func commandPreviewChip(_ preview: CommandPreview) -> some View {
        HStack(spacing: 6) {
            // When a custom command triggered this, show its name + an arrow before the summary
            if let cmd = matchedCustomCommand {
                Image(systemName: cmd.icon)
                    .font(.caption.weight(.semibold))
                Text(cmd.label)
                    .font(.caption.weight(.semibold))
                Image(systemName: "arrow.right")
                    .font(.caption2)
                    .opacity(0.55)
                Text(preview.summary)
                    .font(.caption)
            } else {
                Image(systemName: preview.icon)
                    .font(.caption.weight(.semibold))
                Text(preview.summary)
                    .font(.caption.weight(.semibold))
            }
            Spacer(minLength: 0)
            if !preview.detail.isEmpty {
                Text(preview.detail)
                    .font(.caption2)
                    .foregroundStyle(preview.color.opacity(0.7))
            }
        }
        .foregroundStyle(preview.canExecute ? preview.color : .secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(
            (preview.canExecute ? preview.color : Color.secondary).opacity(0.08),
            in: Rectangle()
        )
    }

    // MARK: - Custom Command Suggestions (empty bar)

    private var customCommandSuggestions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(customCommands.prefix(6)) { cmd in
                    Button {
                        text = cmd.trigger
                    } label: {
                        Label(cmd.label, systemImage: cmd.icon)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.purple)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.purple.opacity(0.10), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(cmd.commandText)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Result Banner

    private func resultBanner(_ result: CommandActionResult) -> some View {
        HStack(spacing: 6) {
            Image(systemName: result.icon)
                .font(.caption.weight(.semibold))
            Text(result.message)
                .font(.caption.weight(.medium))
            Spacer(minLength: 0)
        }
        .foregroundStyle(result.color)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(result.color.opacity(0.08), in: Rectangle())
    }

    // MARK: - Task Parse Preview (chips)

    private var taskParsePreview: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if let date = effectiveDueDate {
                    Button { showDatePopover = true } label: {
                        PreviewChip(icon: "calendar",
                                    label: relativeDate(date),
                                    color: .blue)
                    }
                    .buttonStyle(.plain)
                    .help("Edit due date")
                }
                if effectivePriority != .none {
                    Button { showPriorityPopover = true } label: {
                        PreviewChip(icon:  effectivePriority.sfSymbol,
                                    label: effectivePriority.label,
                                    color: Color(hex: effectivePriority.color) ?? .orange)
                    }
                    .buttonStyle(.plain)
                    .help("Edit priority")
                }
                if let proj = nlpParsed.projectName {
                    Button { removeToken(prefix: "#", value: proj) } label: {
                        PreviewChip(icon: "folder", label: proj, color: .secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove project")
                }
                ForEach(nlpParsed.tagNames, id: \.self) { tag in
                    Button { removeToken(prefix: "@", value: tag) } label: {
                        PreviewChip(icon: "tag", label: tag, color: .purple)
                    }
                    .buttonStyle(.plain)
                    .help("Remove tag")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Due Date Popover

    private var dueDatePopoverContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            quickDateChips

            PrettyCalendarView(
                selection: Binding(
                    get: { detailDueDate ?? nlpParsed.dueDate ?? Calendar.current.startOfDay(for: .now) },
                    set: { detailDueDate = $0 }
                )
            )

            Divider()

            timeRangeSection

            Divider()

            HStack {
                Button("Clear") {
                    detailDueDate = nil; detailStartTime = nil; detailEndTime = nil
                    showDatePopover = false
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()

                Button("Done") { showDatePopover = false }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    /// "Today / Tomorrow / Weekend / Next Week" quick-select row above the calendar.
    private var quickDateChips: some View {
        HStack(spacing: 6) {
            quickDateChip("Today",    icon: "sun.max.fill",   date: .now)
            quickDateChip("Tomorrow", icon: "sunrise.fill",   date: Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now)
            quickDateChip("Weekend",  icon: "beach.umbrella.fill", date: nextWeekendDate())
            quickDateChip("Next Wk",  icon: "arrow.forward.circle.fill", date: Calendar.current.date(byAdding: .weekOfYear, value: 1, to: .now) ?? .now)
        }
    }

    private func quickDateChip(_ label: String, icon: String, date: Date) -> some View {
        let current  = detailDueDate ?? nlpParsed.dueDate
        let isActive = current.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false

        return Button {
            withAnimation { detailDueDate = Calendar.current.startOfDay(for: date) }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(isActive ? .white : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isActive ? Color.accentColor : Color.secondary.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
    }

    private func nextWeekendDate() -> Date {
        let cal = Calendar.current
        var date = cal.startOfDay(for: .now)
        // Saturday == 7 in Gregorian weekday numbering.
        while cal.component(.weekday, from: date) != 7 {
            guard let next = cal.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return date
    }

    // MARK: - Time Range Section

    private var timeRangeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "clock.fill")
                    .font(.caption2)
                    .foregroundStyle(detailStartTime != nil ? Color.accentColor : .secondary)
                Text("TIME")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer(minLength: 0)
                if detailStartTime != nil {
                    Button {
                        withAnimation { detailStartTime = nil; detailEndTime = nil }
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if detailStartTime != nil {
                HStack(spacing: 8) {
                    timeField(Binding(
                        get: { detailStartTime ?? .now },
                        set: { detailStartTime = $0 }
                    ))

                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)

                    timeField(Binding(
                        get: { detailEndTime ?? (detailStartTime.flatMap {
                            Calendar.current.date(byAdding: .hour, value: 1, to: $0)
                        } ?? .now) },
                        set: { detailEndTime = $0 }
                    ))

                    Spacer(minLength: 0)
                }

                HStack(spacing: 6) {
                    durationChip("30m", minutes: 30)
                    durationChip("1h",  minutes: 60)
                    durationChip("2h",  minutes: 120)
                    Spacer(minLength: 0)
                }
            } else {
                Button {
                    let cal  = Calendar.current
                    let base = detailDueDate ?? nlpParsed.dueDate ?? .now
                    withAnimation {
                        detailStartTime = cal.date(bySettingHour: 9,  minute: 0, second: 0, of: base)
                        detailEndTime   = cal.date(bySettingHour: 10, minute: 0, second: 0, of: base)
                    }
                } label: {
                    Label("Add time range", systemImage: "plus.circle")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                                )
                                .foregroundStyle(Color.secondary.opacity(0.3))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func timeField(_ selection: Binding<Date>) -> some View {
        DatePicker("", selection: selection, displayedComponents: .hourAndMinute)
            .labelsHidden()
            .datePickerStyle(.stepperField)
            .font(.system(size: 12))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func durationChip(_ label: String, minutes: Int) -> some View {
        Button {
            guard let start = detailStartTime else { return }
            withAnimation {
                detailEndTime = Calendar.current.date(byAdding: .minute, value: minutes, to: start)
            }
        } label: {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.secondary.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Priority Popover

    private var priorityPopoverContent: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Priority.allCases) { p in
                Button {
                    detailPriority = p
                    showPriorityPopover = false
                } label: {
                    HStack {
                        Image(systemName: p.sfSymbol)
                            .foregroundStyle(Color(hex: p.color) ?? .secondary)
                            .frame(width: 18)
                        Text(p.label)
                        Spacer(minLength: 12)
                        if effectivePriority == p {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .frame(width: 170)
    }

    // MARK: - Expanded Details (task-add mode only)

    private var expandedDetails: some View {
        VStack(alignment: .leading, spacing: 14) {

            // ── Notes & Location ───────────────────────────────────────────
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("DETAILS")

                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 10) {
                        iconBadge("note.text", color: .accentColor, filled: !detailNotes.isEmpty)
                        TextField("Add notes…", text: $detailNotes, axis: .vertical)
                            .textFieldStyle(.plain).font(.callout).lineLimit(1...4)
                            .padding(.top, 5)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    Divider().padding(.leading, 42).opacity(0.5)

                    HStack(spacing: 10) {
                        iconBadge("location.fill", color: .green, filled: !detailLocation.isEmpty)
                        TextField("Add a location…", text: $detailLocation)
                            .textFieldStyle(.plain).font(.callout)
                        if !detailLocation.isEmpty {
                            Button { detailLocation = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.tertiary)
                                    .font(.caption)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )
            }

            // ── Sync ─────────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("SYNC")

                VStack(spacing: 6) {
                    syncRow(
                        icon: "calendar",
                        color: .red,
                        title: "Calendar",
                        isOn: $addToCalendar,
                        isGranted: calManager.isGranted,
                        grantAction: { Task { await CalendarManager.shared.requestAccessIfNeeded() } }
                    )
                    syncRow(
                        icon: "checklist",
                        color: .purple,
                        title: "Reminders",
                        isOn: $addToReminders,
                        isGranted: calManager.isRemindersGranted,
                        grantAction: { Task { await CalendarManager.shared.requestRemindersAccessIfNeeded() } }
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.regularMaterial)
    }

    /// Small uppercase section header used inside the expanded-details panel.
    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)
            .tracking(0.6)
            .padding(.leading, 2)
    }

    /// Circular tinted icon badge used to give each row a distinct, glanceable identity.
    private func iconBadge(_ systemImage: String, color: Color, filled: Bool) -> some View {
        ZStack {
            Circle()
                .fill(color.opacity(filled ? 0.22 : 0.10))
                .frame(width: 24, height: 24)
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(filled ? color : Color.secondary)
        }
    }

    /// A single calendar/reminders sync row. When access hasn't been granted yet,
    /// the toggle is replaced by a clear "Grant Access" affordance instead of a
    /// switch that silently does nothing when tapped.
    private func syncRow(
        icon: String,
        color: Color,
        title: String,
        isOn: Binding<Bool>,
        isGranted: Bool,
        grantAction: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            iconBadge(icon, color: color, filled: isGranted && isOn.wrappedValue)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.callout)
                if !isGranted {
                    Text("Access needed")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                }
            }

            Spacer(minLength: 8)

            if isGranted {
                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(color)
            } else {
                Button("Grant Access", action: grantAction)
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(.orange)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    // MARK: - Submit Router

    private func submit() {
        if isCommandMode {
            runCommand()
        } else {
            addTask()
        }
    }

    // MARK: - Run Command

    private func runCommand() {
        guard let preview = commandPreview, preview.canExecute else { return }
        let result = CommandEngine.execute(parsedCommand, tasks: allTasks, context: context)
        clearInput()
        showResult(result)
    }

    private func showResult(_ result: CommandActionResult) {
        withAnimation { commandResult = result }
        resultTimer?.invalidate()
        resultTimer = Timer.scheduledTimer(withTimeInterval: 2.2, repeats: false) { _ in
            DispatchQueue.main.async {
                withAnimation { commandResult = nil }
            }
        }
    }

    // MARK: - Add Task

    private func addTask() {
        let p = NaturalLanguageParser.parse(text)
        guard !p.title.isEmpty else { return }

        let task = GlideTask(
            title:    p.title,
            notes:    detailNotes,
            location: detailLocation,
            dueDate:  effectiveDueDate,
            endTime:  effectiveEndTime,
            priority: effectivePriority
        )

        if let name = p.projectName {
            task.project = projects.first {
                $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
            }
        }

        for tagName in p.tagNames {
            if let existing = tags.first(where: {
                $0.name.localizedCaseInsensitiveCompare(tagName) == .orderedSame
            }) {
                task.tags.append(existing)
            } else {
                let newTag = Tag(name: tagName)
                context.insert(newTag)
                task.tags.append(newTag)
            }
        }

        context.insert(task)
        try? context.save()

        NotificationManager.shared.scheduleReminder(for: task)
        SpotlightIndexer.shared.reindex(task)

        if addToCalendar {
            try? CalendarManager.shared.createEvent(
                title: task.title, notes: task.notes, location: task.location,
                dueDate: task.dueDate, endTime: task.endTime
            )
        }
        if addToReminders {
            try? CalendarManager.shared.createReminder(
                title: task.title, notes: task.notes, dueDate: task.dueDate
            )
        }

        clearInput()
        focused = true
    }

    // MARK: - Helpers

    private func clearInput() {
        withAnimation(.spring(response: 0.28)) {
            text                 = ""
            detailNotes          = ""
            detailLocation       = ""
            detailDueDate        = nil
            detailStartTime      = nil
            detailEndTime        = nil
            detailPriority       = nil
            addToCalendar        = false
            addToReminders       = false
            showDetails          = false
            showDatePopover      = false
            showPriorityPopover  = false
        }
    }

    private func relativeDate(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date)    { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        let f = DateFormatter(); f.dateFormat = "EEE, MMM d"
        return f.string(from: date)
    }

    /// Removes a `#Name` / `@name` token from the input text — used when a
    /// project or tag chip is tapped to remove it.
    private func removeToken(prefix: String, value: String) {
        let target  = (prefix + value).lowercased()
        let filtered = text
            .components(separatedBy: .whitespaces)
            .filter { $0.lowercased() != target }
        withAnimation { text = filtered.joined(separator: " ") }
    }
}

// MARK: - Preview Chip

private struct PreviewChip: View {
    let icon:  String
    let label: String
    let color: Color

    var body: some View {
        Label(label, systemImage: icon)
            .font(.caption2.weight(.medium))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.10), in: Capsule())
    }
}
