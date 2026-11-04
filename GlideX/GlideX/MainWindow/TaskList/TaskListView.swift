import SwiftUI
import SwiftData
import EventKit

// MARK: - Sort Field

enum TaskSortField: String, CaseIterable, Identifiable {
    case dueDate   = "Due Date"
    case priority  = "Priority"
    case title     = "Title"
    case created   = "Date Created"
    var id: String { rawValue }
}

// MARK: - TaskListView

/// Middle column of the NavigationSplitView.
///
/// Switches between inner "content" views based on the sidebar selection.
/// Each inner view owns its own `@Query` so SwiftData can optimise the fetch.
/// Sort and filter state lives here and is passed down.
struct TaskListView: View {

    let selection: SidebarItem?
    @Binding var selectedTask: GlideTask?

    @State private var sortField     = TaskSortField.dueDate
    @State private var showCompleted = true
    @State private var searchText    = ""

    // MARK: - Body

    var body: some View {
        Group {
            switch selection {
            case .smartList(let list):
                SmartListContent(
                    list: list,
                    selectedTask: $selectedTask,
                    showCompleted: showCompleted,
                    searchText: searchText
                )
                .id(list)

            case .inbox:
                InboxOrProjectContent(
                    project: nil,
                    selectedTask: $selectedTask,
                    sortField: sortField,
                    showCompleted: showCompleted,
                    searchText: searchText
                )

            case .project(let project):
                InboxOrProjectContent(
                    project: project,
                    selectedTask: $selectedTask,
                    sortField: sortField,
                    showCompleted: showCompleted,
                    searchText: searchText
                )
                .id(project.persistentModelID)

            case .guide:
                // Handled one level up in ContentView, which swaps this
                // whole column out for GuideView. Kept here only so the
                // switch stays exhaustive.
                noSelectionView

            case nil:
                noSelectionView
            }
        }
        .searchable(text: $searchText, prompt: "Filter tasks")
        .toolbar { listToolbar }
    }

    // MARK: - Empty State

    private var noSelectionView: some View {
        ContentUnavailableView(
            "Select a list",
            systemImage: "sidebar.left",
            description: Text("Choose a smart list or project from the sidebar.")
        )
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var listToolbar: some ToolbarContent {
        ToolbarItem {
            Menu {
                Picker("Sort by", selection: $sortField) {
                    ForEach(TaskSortField.allCases) { field in
                        Text(field.rawValue).tag(field)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Toggle("Show Completed", isOn: $showCompleted)
            } label: {
                Label("Sort & Filter", systemImage: "line.3.horizontal.decrease.circle")
            }
            .help("Sort and filter")
        }
    }
}

// MARK: - Smart List Content

private struct SmartListContent: View {

    let list:          SmartList
    @Binding var selectedTask: GlideTask?
    let showCompleted: Bool
    let searchText:    String

    @Query private var tasks: [GlideTask]

    init(list: SmartList, selectedTask: Binding<GlideTask?>,
         showCompleted: Bool, searchText: String) {
        self.list          = list
        self._selectedTask = selectedTask
        self.showCompleted = showCompleted
        self.searchText    = searchText
        self._tasks        = Query(list.fetchDescriptor(), animation: .default)
    }

    private var filtered: [GlideTask] {
        tasks.filter { task in
            searchText.isEmpty || task.title.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        TaskTable(
            tasks: filtered,
            selectedTask: $selectedTask,
            title: list.rawValue,
            showCompleted: list == .completed ? true : showCompleted,
            isCompletedList: list == .completed
        )
    }
}

// MARK: - Inbox / Project Content

private struct InboxOrProjectContent: View {

    let project:       Project?
    @Binding var selectedTask: GlideTask?
    let sortField:     TaskSortField
    let showCompleted: Bool
    let searchText:    String

    @Query private var allTasks: [GlideTask]

    init(project: Project?, selectedTask: Binding<GlideTask?>,
         sortField: TaskSortField, showCompleted: Bool, searchText: String) {
        self.project       = project
        self._selectedTask = selectedTask
        self.sortField     = sortField
        self.showCompleted = showCompleted
        self.searchText    = searchText
        self._allTasks = Query(
            FetchDescriptor<GlideTask>(
                sortBy: [SortDescriptor(\GlideTask.dueDate, order: .forward)]
            ),
            animation: .default
        )
    }

    private var tasks: [GlideTask] {
        let pid = project?.persistentModelID
        return allTasks
            .filter { task in
                let matchesProject = pid == nil
                    ? task.project == nil
                    : task.project?.persistentModelID == pid
                let matchesSearch = searchText.isEmpty
                    || task.title.localizedCaseInsensitiveContains(searchText)
                return matchesProject && matchesSearch
            }
            .sorted(by: sortComparator)
    }

    private var sortComparator: (GlideTask, GlideTask) -> Bool {
        switch sortField {
        case .dueDate:
            return { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        case .priority:
            return { $0.priorityRawValue > $1.priorityRawValue }
        case .title:
            return { $0.title.localizedCompare($1.title) == .orderedAscending }
        case .created:
            return { $0.createdAt < $1.createdAt }
        }
    }

    var body: some View {
        TaskTable(
            tasks: tasks,
            selectedTask: $selectedTask,
            title: project?.name ?? "Inbox",
            showCompleted: showCompleted
        )
    }
}

// MARK: - Task Table

/// Shared list renderer.
///
/// Splits GlideTasks into Overdue · Today · Scheduled · Unplanned · Completed.
/// Calendar events from `CalendarManager` are injected chronologically into
/// the Today and Scheduled sections (visually distinct, read-only).
private struct TaskTable: View {

    let tasks:           [GlideTask]
    @Binding var selectedTask: GlideTask?
    let title:           String
    let showCompleted:   Bool
    var isCompletedList: Bool = false

    @Environment(\.modelContext) private var context

    // Drives re-render whenever CalendarManager publishes new events
    @ObservedObject private var calendar = CalendarManager.shared

    // MARK: - Task Sections

    private var overdueTasks: [GlideTask] {
        tasks.filter { $0.isOverdue }
    }

    private var todayTasks: [GlideTask] {
        tasks.filter { $0.isDueToday && !$0.isCompleted }
    }

    private var scheduledTasks: [GlideTask] {
        let tomorrow = Calendar.current.date(
            byAdding: .day, value: 1,
            to: Calendar.current.startOfDay(for: .now)
        )!
        return tasks.filter { task in
            guard !task.isCompleted, let due = task.dueDate else { return false }
            return due >= tomorrow
        }
    }

    private var unplannedTasks: [GlideTask] {
        tasks.filter { !$0.isCompleted && $0.dueDate == nil }
    }

    private var completedTasks: [GlideTask] {
        if isCompletedList {
            // The @Query already fetches only completed tasks; show all of them.
            return tasks
        }
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
        return tasks
            .filter { task in
                guard task.isCompleted, let at = task.completedAt else { return false }
                return at > cutoff
            }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    // MARK: - Calendar Sections

    private var todayCalendarEvents: [EKEvent] { calendar.events(on: .now) }
    private var scheduledCalendarEvents: [EKEvent] { calendar.futureEvents() }

    // MARK: - Visibility

    private var hasVisibleContent: Bool {
        !overdueTasks.isEmpty      || !todayTasks.isEmpty          ||
        !scheduledTasks.isEmpty    || !unplannedTasks.isEmpty      ||
        !todayCalendarEvents.isEmpty || !scheduledCalendarEvents.isEmpty ||
        ((showCompleted || isCompletedList) && !completedTasks.isEmpty)
    }

    private var hasTodayContent: Bool {
        !todayTasks.isEmpty || !todayCalendarEvents.isEmpty
    }

    private var hasScheduledContent: Bool {
        !scheduledTasks.isEmpty || !scheduledCalendarEvents.isEmpty
    }

    // MARK: - Purge

    private func purgeExpiredCompletions() {
        let cutoff  = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
        let expired = tasks.filter { task in
            guard task.isCompleted, let at = task.completedAt else { return false }
            return at <= cutoff
        }
        guard !expired.isEmpty else { return }
        expired.forEach { context.delete($0) }
        try? context.save()
    }

    // MARK: - Body

    var body: some View {
        Group {
            if !hasVisibleContent {
                if isCompletedList {
                    ContentUnavailableView(
                        "No Completed Tasks",
                        systemImage: "checkmark.circle",
                        description: Text("Tasks you complete will appear here.")
                    )
                } else {
                    ContentUnavailableView(
                        "No Tasks",
                        systemImage: "checkmark.circle",
                        description: Text("Add a task using the quick-add bar or ⌘N.")
                    )
                }
            } else {
                List(selection: $selectedTask) {

                    // ── Overdue ────────────────────────────────────────
                    if !overdueTasks.isEmpty {
                        Section {
                            ForEach(overdueTasks, id: \.persistentModelID) { task in
                                TaskListRow(task: task).tag(task)
                            }
                        } header: {
                            ListSectionHeader(
                                title: "Overdue",
                                icon: "exclamationmark.triangle.fill",
                                color: .red
                            )
                        }
                    }

                    // ── Today (tasks + calendar events) ────────────────
                    if hasTodayContent {
                        Section {
                            ForEach(todayTasks, id: \.persistentModelID) { task in
                                TaskListRow(task: task).tag(task)
                            }
                            ForEach(todayCalendarEvents, id: \.eventIdentifier) { event in
                                CalendarTaskRow(event: event, showDate: false)
                            }
                        } header: {
                            ListSectionHeader(
                                title: "Today",
                                icon: "sun.max.fill",
                                color: .blue
                            )
                        }
                    }

                    // ── Scheduled (tasks + calendar events) ────────────
                    if hasScheduledContent {
                        Section {
                            ForEach(scheduledTasks, id: \.persistentModelID) { task in
                                TaskListRow(task: task).tag(task)
                            }
                            ForEach(scheduledCalendarEvents, id: \.eventIdentifier) { event in
                                CalendarTaskRow(event: event, showDate: true)
                            }
                        } header: {
                            ListSectionHeader(
                                title: "Scheduled",
                                icon: "calendar",
                                color: .purple
                            )
                        }
                    }

                    // ── Unplanned ──────────────────────────────────────
                    if !unplannedTasks.isEmpty {
                        Section {
                            ForEach(unplannedTasks, id: \.persistentModelID) { task in
                                TaskListRow(task: task).tag(task)
                            }
                        } header: {
                            ListSectionHeader(
                                title: "Unplanned",
                                icon: "circle.dashed",
                                color: .secondary
                            )
                        }
                    }

                    // ── Completed ──────────────────────────────────────
                    if (showCompleted || isCompletedList), !completedTasks.isEmpty {
                        Section {
                            ForEach(completedTasks, id: \.persistentModelID) { task in
                                TaskListRow(task: task).tag(task)
                            }
                        } header: {
                            ListSectionHeader(
                                title: "Completed",
                                icon: "checkmark.circle.fill",
                                color: .green
                            )
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .navigationTitle(title)
        .onAppear { purgeExpiredCompletions() }
        .task {
            // Kick off calendar access + initial fetch
            await CalendarManager.shared.requestAccessIfNeeded()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    let task = GlideTask(title: "New Task")
                    context.insert(task)
                    try? context.save()
                    selectedTask = task
                } label: {
                    Image(systemName: "plus")
                }
                .help("New Task (⌘N)")
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

// MARK: - List Section Header

/// Reminders-style section header: colored icon + bold mixed-case title.
/// Passes `.textCase(nil)` to prevent the List from uppercasing the label.
private struct ListSectionHeader: View {
    let title: String
    let icon:  String
    let color: Color

    var body: some View {
        Label {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(color)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(color)
        }
        .textCase(nil)
        .padding(.vertical, 2)
    }
}

// MARK: - Calendar Task Row

/// Read-only row representing a calendar event inside a task List section.
///
/// Visually distinct from `TaskListRow`: no checkbox, calendar-colour left strip,
/// and a lock/calendar badge to signal it comes from Calendar.app.
/// For time-bounded events, start–end times are shown; `showDate` adds the day
/// label for events in the Scheduled section (not today).
private struct CalendarTaskRow: View {
    let event:    EKEvent
    let showDate: Bool   // true for Scheduled; false for Today
    @State private var isChecked = false

    private var calendarColor: Color { Color(cgColor: event.calendar.cgColor) }

    private var timeLabel: String {
        let tf = DateFormatter()
        tf.dateStyle = .none
        tf.timeStyle = .short

        let df = DateFormatter()
        df.dateFormat = "EEE, MMM d"

        let timeRange = "\(tf.string(from: event.startDate)) – \(tf.string(from: event.endDate))"
        return showDate ? "\(df.string(from: event.startDate)) · \(timeRange)" : timeRange
    }

    var body: some View {
        HStack(spacing: 10) {
            // Checkbox — calendar-coloured when checked
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { isChecked = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    CalendarManager.shared.dismiss(event.eventIdentifier ?? "")
                }
            } label: {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChecked ? calendarColor : Color(nsColor: .tertiaryLabelColor))
                    .font(.system(size: 16))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)

            // Thin colour strip identifying calendar source
            RoundedRectangle(cornerRadius: 2)
                .fill(calendarColor)
                .frame(width: 3, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title ?? "Untitled Event")
                    .font(.body)
                    .lineLimit(1)
                    .strikethrough(isChecked, color: .secondary)
                    .foregroundStyle(isChecked ? .secondary : .primary)

                HStack(spacing: 6) {
                    Text(timeLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)

                    Text(event.calendar.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Small calendar badge
            Image(systemName: "calendar")
                .font(.caption)
                .foregroundStyle(calendarColor.opacity(0.7))
        }
        .padding(.vertical, 4)
        .opacity(isChecked ? 0.5 : 1.0)
        .animation(.easeInOut(duration: 0.18), value: isChecked)
        .contentShape(Rectangle())
        .onTapGesture {
            // Tap on the row (not the checkbox) opens Calendar.app
            if let url = URL(string: "calshow:\(event.startDate.timeIntervalSinceReferenceDate)") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}

// MARK: - Task List Row

/// Compact row for GlideTasks in the main window.
private struct TaskListRow: View {

    @Bindable var task: GlideTask
    @Environment(\.modelContext) private var context

    /// Accent colour driven by overdue urgency tier.
    private var overdueColor: Color {
        switch task.overdueLevel {
        case .none:   return .secondary
        case .aging:  return .orange
        case .stale:  return .red
        }
    }

    /// Left-edge strip color: priority color when set, clear otherwise.
    private var priorityStripColor: Color {
        guard task.priority != .none, !task.isCompleted else { return .clear }
        return Color(hex: task.priority.color) ?? .accentColor
    }

    var body: some View {
        HStack(spacing: 10) {
            // Priority left-edge strip (same pattern as CalendarTaskRow)
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(priorityStripColor)
                .frame(width: 3)
                .padding(.vertical, 6)

            CheckboxButton(isChecked: $task.isCompleted, priority: task.priority) {
                task.completedAt = task.isCompleted ? .now : nil
                task.modifiedAt  = .now
                if task.isCompleted { task.isPinned = false }
                try? context.save()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title.isEmpty ? "Untitled" : task.title)
                    .font(.body)
                    .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                    .strikethrough(task.isCompleted, color: .secondary)

                HStack(spacing: 8) {
                    if let due = task.dueDate {
                        Label {
                            Text(due, style: .date)
                                .font(.caption2)
                                .foregroundStyle(overdueColor)
                        } icon: {
                            Image(systemName: "calendar")
                                .font(.caption2)
                                .foregroundStyle(overdueColor)
                        }
                    }

                    // STALE pill — shown when 3+ days overdue
                    if task.overdueLevel == .stale && !task.isCompleted {
                        Text("STALE")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.red.opacity(0.10), in: Capsule())
                    }

                    if !task.location.isEmpty {
                        Label {
                            Text(task.location)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: "location")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let project = task.project {
                        Text(project.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(task.tags.prefix(2)) { tag in
                        Text(tag.name)
                            .font(.caption2)
                            .foregroundStyle(tag.color)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(tag.color.opacity(0.12), in: Capsule())
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
        .contextMenu {
            if !task.isCompleted {
                Button {
                    task.isCompleted = true
                    task.completedAt = .now
                    task.modifiedAt  = .now
                    task.isPinned    = false
                    try? context.save()
                } label: {
                    Label("Mark Complete", systemImage: "checkmark.circle.fill")
                }
            } else {
                Button {
                    task.isCompleted = false
                    task.completedAt = nil
                    task.modifiedAt  = .now
                    try? context.save()
                } label: {
                    Label("Mark Incomplete", systemImage: "arrow.uturn.left.circle")
                }
            }

            // Reschedule option — visible for all overdue tasks
            if task.isOverdue && !task.isCompleted {
                Button {
                    task.dueDate    = Calendar.current.startOfDay(for: .now)
                    task.modifiedAt = .now
                    try? context.save()
                } label: {
                    Label("Reschedule to Today", systemImage: "calendar.badge.clock")
                }
            }

            Divider()

            Button {
                task.isPinned   = !task.isPinned
                task.modifiedAt = .now
                try? context.save()
            } label: {
                Label(task.isPinned ? "Unpin" : "Pin to Focus",
                      systemImage: task.isPinned ? "pin.slash" : "pin")
            }

            Divider()

            Button(role: .destructive) {
                NotificationManager.shared.cancelReminder(for: task)
                SpotlightIndexer.shared.remove(task)
                context.delete(task)
                try? context.save()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
