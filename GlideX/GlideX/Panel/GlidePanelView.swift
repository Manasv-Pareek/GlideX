import SwiftUI
import SwiftData

/// Root SwiftUI view hosted inside GlidePanel via NSHostingView.
///
/// Uses a single `@Query` for all tasks and slices them in-memory
/// into groups. This avoids the stale-predicate problem that occurs when
/// `#Predicate` captures a date at view-init time — groups always reflect
/// the *current* calendar day because they are recomputed on each render.
///
/// Sections (top → bottom):
///   Pinned    — manually pinned tasks
///   Overdue   — past-due tasks
///   Today     — tasks due today
///   Scheduled — tasks with a future due date (any distance)
///   Unplanned — tasks with no due date (backlog)
///   Calendar  — today's calendar events
///   Completed — finished within the last 7 days
struct GlidePanelView: View {

    // Fetch all tasks sorted; filter completed ones in-memory to avoid
    // #Predicate macro complexity that causes compiler type-check timeouts.
    @Query(sort: [
        SortDescriptor(\GlideTask.dueDate,   order: .forward),
        SortDescriptor(\GlideTask.sortOrder, order: .forward),
        SortDescriptor(\GlideTask.createdAt, order: .forward)
    ])
    private var allTasks: [GlideTask]

    @Environment(\.modelContext) private var context

    /// Active filter applied by the "show" command. Nil = show all sections normally.
    @State private var panelFilter: CommandFilter? = nil

    init() {}  // explicit init needed because private @Query makes memberwise init private

    private var incompleteTasks: [GlideTask] { allTasks.filter { !$0.isCompleted } }

    /// When a "show" command is active, returns only tasks matching the filter.
    /// Otherwise returns the full input unchanged.
    private func filtered(_ tasks: [GlideTask]) -> [GlideTask] {
        guard let filter = panelFilter else { return tasks }
        return CommandEngine.matching(tasks: tasks, filter: filter)
    }

    // MARK: - Grouped Slices

    private var pinnedTasks: [GlideTask] {
        filtered(incompleteTasks.filter(\.isPinned))
    }

    private var overdueTasks: [GlideTask] {
        filtered(incompleteTasks.filter { $0.isOverdue && !$0.isPinned })
    }

    private var todayTasks: [GlideTask] {
        filtered(incompleteTasks.filter { $0.isDueToday && !$0.isPinned })
    }

    /// All future tasks (after today, any distance). Sorted by date ascending.
    private var scheduledTasks: [GlideTask] {
        let cal      = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: .now))!
        return filtered(
            incompleteTasks
                .filter { task in
                    guard let due = task.dueDate else { return false }
                    return due >= tomorrow && !task.isPinned
                }
                .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        )
    }

    /// Tasks with no due date — unscheduled backlog. Sorted oldest-created first.
    private var unplannedTasks: [GlideTask] {
        filtered(
            incompleteTasks
                .filter { $0.dueDate == nil && !$0.isPinned }
                .sorted { $0.createdAt < $1.createdAt }
        )
    }

    /// Tasks completed within the last 7 days, newest first.
    private var completedTasks: [GlideTask] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
        // Completed tasks shown only when no filter is active (filter-mode shows
        // incomplete tasks by definition).
        guard panelFilter == nil else { return [] }
        return allTasks
            .filter { task in
                guard task.isCompleted, let completedAt = task.completedAt else { return false }
                return completedAt > cutoff
            }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    private var hasAnySection: Bool {
        !pinnedTasks.isEmpty    || !overdueTasks.isEmpty   ||
        !todayTasks.isEmpty     || !scheduledTasks.isEmpty ||
        !unplannedTasks.isEmpty || !completedTasks.isEmpty
    }

    // MARK: - Purge

    /// Permanently deletes tasks whose `completedAt` is older than 7 days.
    /// Called once each time the panel appears.
    private func purgeExpiredCompletions() {
        let cutoff  = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
        let expired = allTasks.filter { task in
            guard task.isCompleted, let completedAt = task.completedAt else { return false }
            return completedAt <= cutoff
        }
        guard !expired.isEmpty else { return }
        expired.forEach { context.delete($0) }
        try? context.save()
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            backgroundShape
            contentStack
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        // Purge completed tasks older than 7 days each time the panel appears
        .onAppear { purgeExpiredCompletions() }
        .onChange(of: pinnedTasks.count) { old, new in
            if new > old { FocusPinController.shared.show() }
        }
        // Phase 7: update badge + Spotlight whenever the task list changes.
        // Observe count rather than the full array to avoid double-firing from
        // SwiftData's two-phase initial load (in-memory cache → persistent store).
        .onChange(of: incompleteTasks.count) { _, _ in
            let tasks   = incompleteTasks
            let today   = tasks.filter { $0.isDueToday }.count
            let overdue = tasks.filter { $0.isOverdue }.count
            NotificationCenter.default.post(
                name: .glideTaskCountChanged,
                object: nil,
                userInfo: ["today": today, "overdue": overdue]
            )
            SpotlightIndexer.shared.indexAll(tasks: tasks)
        }
        // Phase 7: notification action "Mark Complete" handler
        .onReceive(NotificationCenter.default.publisher(for: .glideMarkTaskComplete)) { note in
            guard let id = note.userInfo?["notificationID"] as? String,
                  let task = incompleteTasks.first(where: { $0.notificationID == id })
            else { return }
            task.complete()
            try? context.save()
        }
        // Command surface: "show" command applies a filter to the panel
        .onReceive(NotificationCenter.default.publisher(for: .glideFilterPanel)) { note in
            guard let box = note.userInfo?["filter"] as? PanelFilterBox else { return }
            withAnimation(.spring(response: 0.32)) { panelFilter = box.filter }
        }
        .onReceive(NotificationCenter.default.publisher(for: .glideClearFilter)) { _ in
            withAnimation(.spring(response: 0.28)) { panelFilter = nil }
        }
    }

    private var backgroundShape: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(.regularMaterial)
            .ignoresSafeArea()
    }

    private var contentStack: some View {
        VStack(spacing: 0) {
            PanelHeaderView()
            Divider()
            if let filter = panelFilter {
                filterBanner(filter)
            }
            if hasAnySection {
                taskList
            } else {
                emptyState
            }
            QuickAddBar()
        }
    }

    /// Shown when a "show" command is active. Displays the active filter and a clear button.
    private func filterBanner(_ filter: CommandFilter) -> some View {
        HStack(spacing: 6) {
            Image(systemName: filter.icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.purple)
            Text("Filtered: \(filter.label)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.purple)
            Spacer(minLength: 0)
            Button {
                withAnimation(.spring(response: 0.28)) { panelFilter = nil }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.purple.opacity(0.08))
    }

    // MARK: - Task List

    private var taskList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                taskSections
            }
        }
    }

    @ViewBuilder
    private var taskSections: some View {
        if !pinnedTasks.isEmpty {
            TaskGroupSection(title: "Pinned",   tasks: pinnedTasks,   accentColor: .orange)
        }
        if !overdueTasks.isEmpty {
            TaskGroupSection(title: "Overdue",  tasks: overdueTasks,  accentColor: .red)
        }
        if !todayTasks.isEmpty {
            TaskGroupSection(title: "Today",    tasks: todayTasks,    accentColor: .blue)
        }
        if !scheduledTasks.isEmpty {
            TaskGroupSection(title: "Scheduled", tasks: scheduledTasks,
                             accentColor: .purple, initiallyExpanded: true)
        }
        if !unplannedTasks.isEmpty {
            TaskGroupSection(title: "Unplanned", tasks: unplannedTasks,
                             accentColor: .secondary, initiallyExpanded: true)
        }
        // Events needing RSVP (hides itself when none pending)
        RSVPSection()
        // Phase 7: today's calendar events (hides itself when empty)
        CalendarEventsSection()
        // Gmail starred emails (hides itself when signed out or empty)
        if panelFilter == nil {
            GmailInboxSection()
        }

        if !completedTasks.isEmpty {
            TaskGroupSection(
                title: "Completed",
                tasks: completedTasks,
                accentColor: .secondary,
                initiallyExpanded: false
            )
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 36))
                .foregroundStyle(.blue.opacity(0.7))
            Text("You're all caught up")
                .font(.headline)
            Text("Add a task below to get started.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}

#Preview {
    GlidePanelView()
        .modelContainer(ModelContainer.makePreviewWithSampleData())
        .frame(width: GlidePanel.width, height: 700)
}
