import SwiftUI
import SwiftData
import EventKit

/// Right column of the NavigationSplitView — full task editor.
///
/// Uses `@Bindable` to create two-way bindings directly on the SwiftData model.
/// Changes are auto-saved by SwiftData's `autosaveEnabled` context.
struct TaskDetailView: View {

    @Bindable var task: GlideTask
    @Environment(\.modelContext) private var context

    @Query(sort: \Project.name) private var projects: [Project]
    @Query(sort: \Tag.name)     private var allTags:  [Tag]

    // Local state for optional-date toggle
    @State private var hasDueDate: Bool
    @ObservedObject private var calManager = CalendarManager.shared
    @State private var exportFeedback: String? = nil

    init(task: GlideTask) {
        _task       = Bindable(wrappedValue: task)
        _hasDueDate = State(initialValue: task.dueDate != nil)
    }

    // MARK: - Body

    var body: some View {
        Form {
            // ── Title ───────────────────────────────────────────────────
            Section {
                TextField("Title", text: $task.title)
                    .font(.title3.bold())
                    .textFieldStyle(.plain)
                    .onChange(of: task.title) { _, _ in task.modifiedAt = .now }
            }

            // ── Notes & Location ───────────────────────────────────────
            Section {
                Label("Notes", systemImage: "note.text")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)

                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                        )

                    if task.notes.isEmpty {
                        Text("Add notes…")
                            .foregroundStyle(.tertiary)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $task.notes)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(4)
                        .onChange(of: task.notes) { _, _ in task.modifiedAt = .now }
                }
                .frame(minHeight: 84)

                Divider()
                    .padding(.vertical, 2)

                Label("Location", systemImage: "mappin.and.ellipse")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)

                HStack(spacing: 8) {
                    Image(systemName: "location.fill")
                        .foregroundStyle(Color.accentColor)
                        .font(.callout)
                        .frame(width: 16)

                    TextField("Add a location", text: $task.location)
                        .textFieldStyle(.plain)
                        .onChange(of: task.location) { _, _ in task.modifiedAt = .now }

                    if !task.location.isEmpty {
                        Button {
                            task.location = ""
                            task.modifiedAt = .now
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.secondary.opacity(0.08))
                )
            }

            // ── Scheduling ─────────────────────────────────────────────
            Section("When") {
                Toggle("Has due date", isOn: $hasDueDate)
                    .onChange(of: hasDueDate) { _, has in
                        task.dueDate    = has ? (task.dueDate ?? .now) : nil
                        task.modifiedAt = .now
                    }

                if hasDueDate {
                    DatePicker(
                        "Date",
                        selection: Binding(
                            get: { task.dueDate ?? .now },
                            set: { task.dueDate = $0; task.modifiedAt = .now }
                        ),
                        displayedComponents: [.date]
                    )
                    .onChange(of: task.dueDate) { _, _ in
                        NotificationManager.shared.scheduleReminder(for: task)
                        SpotlightIndexer.shared.reindex(task)
                    }

                    // ── Time range ─────────────────────────────────────────
                    if task.dueDate != nil {
                        if task.endTime != nil {
                            // Start time
                            DatePicker(
                                "Start",
                                selection: Binding(
                                    get: { task.dueDate ?? .now },
                                    set: { task.dueDate = $0; task.modifiedAt = .now }
                                ),
                                displayedComponents: [.hourAndMinute]
                            )

                            // End time
                            DatePicker(
                                "End",
                                selection: Binding(
                                    get: { task.endTime ?? .now },
                                    set: { task.endTime = $0; task.modifiedAt = .now }
                                ),
                                displayedComponents: [.hourAndMinute]
                            )

                            Button("Remove time range", role: .destructive) {
                                task.endTime    = nil
                                task.modifiedAt = .now
                                // Strip time from dueDate back to start-of-day
                                if let d = task.dueDate {
                                    task.dueDate = Calendar.current.startOfDay(for: d)
                                }
                            }
                            .font(.caption)
                        } else {
                            Button {
                                let cal = Calendar.current
                                let base = task.dueDate ?? .now
                                task.dueDate = cal.date(bySettingHour: 9, minute: 0, second: 0, of: base)
                                task.endTime = cal.date(bySettingHour: 10, minute: 0, second: 0, of: base)
                                task.modifiedAt = .now
                            } label: {
                                Label("Add time range", systemImage: "clock")
                            }
                            .font(.callout)
                        }
                    }
                }

                RecurrenceEditor(task: task)
            }

            // ── Classification ─────────────────────────────────────────
            Section("Details") {
                // Priority
                Picker("Priority", selection: $task.priorityRawValue) {
                    ForEach(Priority.allCases) { p in
                        Label(p.label, systemImage: p.sfSymbol)
                            .tag(p.rawValue)
                    }
                }
                .onChange(of: task.priorityRawValue) { _, _ in task.modifiedAt = .now }

                // Project
                Picker("Project", selection: $task.project) {
                    Text("Inbox").tag(nil as Project?)
                    ForEach(projects) { p in
                        Text(p.name).tag(p as Project?)
                    }
                }
                .onChange(of: task.project) { _, _ in task.modifiedAt = .now }

                // Pin
                Toggle("Pinned", isOn: $task.isPinned)
            }

            // ── Tags ────────────────────────────────────────────────────
            Section("Tags") {
                if allTags.isEmpty {
                    Text("No tags yet — create one in the quick-add bar with @tagname")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                } else {
                    ForEach(allTags) { tag in
                        Toggle(isOn: Binding(
                            get: { task.tags.contains(where: { $0.id == tag.id }) },
                            set: { enabled in
                                if enabled {
                                    if !task.tags.contains(where: { $0.id == tag.id }) {
                                        task.tags.append(tag)
                                    }
                                } else {
                                    task.tags.removeAll { $0.id == tag.id }
                                }
                                task.modifiedAt = .now
                            }
                        )) {
                            Label {
                                Text(tag.name)
                            } icon: {
                                Circle()
                                    .fill(tag.color)
                                    .frame(width: 10, height: 10)
                            }
                        }
                    }
                }
            }

            // ── Subtasks ────────────────────────────────────────────────
            Section("Subtasks") {
                SubtaskListView(parentTask: task)
            }

            // ── Sync & Export ───────────────────────────────────────────
            Section {
                Label("Sync & Export", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)

                SyncStatusRow(
                    icon: "calendar",
                    iconColor: .red,
                    title: "Calendar",
                    isGranted: calManager.isGranted,
                    actionTitle: "Add Event",
                    action: exportToCalendar,
                    grantAction: { Task { await CalendarManager.shared.requestAccessIfNeeded() } }
                )

                Divider()

                SyncStatusRow(
                    icon: "checklist",
                    iconColor: .blue,
                    title: "Reminders",
                    isGranted: calManager.isRemindersGranted,
                    actionTitle: "Add Reminder",
                    action: exportToReminders,
                    grantAction: { Task { await CalendarManager.shared.requestRemindersAccessIfNeeded() } }
                )

                // Inline feedback toast
                if let msg = exportFeedback {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(msg)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                    .transition(.opacity)
                }
            }

            // ── Metadata ────────────────────────────────────────────────
            Section {
                LabeledContent("Created",  value: task.createdAt, format: .dateTime)
                LabeledContent("Modified", value: task.modifiedAt, format: .dateTime)
                if let at = task.completedAt {
                    LabeledContent("Completed", value: at, format: .dateTime)
                }
            }
            .foregroundStyle(.secondary)
            .font(.caption)
        }
        .formStyle(.grouped)
        .navigationTitle(task.title.isEmpty ? "New Task" : task.title)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    // Phase 7: cancel notification + remove Spotlight index before deletion
                    NotificationManager.shared.cancelReminder(for: task)
                    SpotlightIndexer.shared.remove(task)
                    context.delete(task)
                    try? context.save()
                } label: {
                    Image(systemName: "trash")
                }
                .help("Delete task")
            }
        }
    }

    // MARK: - Export Helpers

    private func exportToCalendar() {
        do {
            try CalendarManager.shared.createEvent(
                title:    task.title,
                notes:    task.notes,
                location: task.location,
                dueDate:  task.dueDate,
                endTime:  task.endTime
            )
            showFeedback("Added to Calendar")
        } catch {
            showFeedback("Failed to add to Calendar")
        }
    }

    private func exportToReminders() {
        do {
            try CalendarManager.shared.createReminder(
                title:   task.title,
                notes:   task.notes,
                dueDate: task.dueDate
            )
            showFeedback("Added to Reminders")
        } catch {
            showFeedback("Failed to add to Reminders")
        }
    }

    private func showFeedback(_ message: String) {
        withAnimation { exportFeedback = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation { exportFeedback = nil }
        }
    }
}

// MARK: - Sync Status Row

/// A card-style row summarizing an external sync target (Calendar, Reminders, …),
/// showing connection status at a glance and the relevant action button.
private struct SyncStatusRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let isGranted: Bool
    let actionTitle: String
    let action: () -> Void
    let grantAction: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)

                HStack(spacing: 4) {
                    Circle()
                        .fill(isGranted ? Color.green : Color.orange)
                        .frame(width: 6, height: 6)
                    Text(isGranted ? "Connected" : "Access needed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if isGranted {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            } else {
                Button("Grant Access", action: grantAction)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(.orange)
            }
        }
        .padding(.vertical, 4)
    }
}
