import SwiftUI
import SwiftData

/// Content of the floating focus-pin widget.
///
/// Shows up to 3 pinned tasks in a compact frosted card.
/// Auto-hides the widget window when all pins are cleared.
struct FocusPinView: View {

    @Query(
        filter: #Predicate<GlideTask> { $0.isPinned && !$0.isCompleted },
        sort:   [SortDescriptor(\GlideTask.sortOrder)]
    )
    private var pinned: [GlideTask]

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            widgetHeader
            Divider()
            taskRows
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 4)
        .frame(width: 260)
        // Auto-hide when the last pin is cleared
        .onChange(of: pinned.isEmpty) { _, isEmpty in
            if isEmpty { FocusPinController.shared.hide() }
        }
    }

    // MARK: - Header

    private var widgetHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "pin.fill")
                .font(.caption2)
                .foregroundStyle(.orange)
            Text("Focus")
                .font(.caption.bold())
            Spacer()
            Button { FocusPinController.shared.hide() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help("Dismiss focus widget")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Task Rows

    @ViewBuilder
    private var taskRows: some View {
        if pinned.isEmpty {
            Text("No pinned tasks")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(12)
        } else {
            let limited = Array(pinned.prefix(3))
            ForEach(Array(limited.enumerated()), id: \.offset) { idx, task in
                PinWidgetRow(task: task)
                if idx < limited.count - 1 {
                    Divider()
                        .padding(.leading, 36)
                }
            }
        }
    }
}

// MARK: - Pin Widget Row

private struct PinWidgetRow: View {
    @Bindable var task: GlideTask
    @Environment(\.modelContext) private var context

    var body: some View {
        HStack(spacing: 8) {
            CheckboxButton(isChecked: $task.isCompleted, priority: task.priority) {
                task.completedAt = task.isCompleted ? .now : nil
                task.modifiedAt  = .now
                if task.isCompleted { task.isPinned = false }
                try? context.save()
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title.isEmpty ? "Untitled" : task.title)
                    .font(.caption)
                    .lineLimit(2)
                    .strikethrough(task.isCompleted, color: .secondary)

                if let due = task.dueDate {
                    Text(due, style: .date)
                        .font(.caption2)
                        .foregroundStyle(task.isOverdue ? .red : .secondary)
                }
            }

            Spacer(minLength: 0)

            // Unpin without completing
            Button {
                withAnimation { task.isPinned = false }
            } label: {
                Image(systemName: "pin.slash")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help("Unpin")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

#Preview {
    FocusPinView()
        .modelContainer(ModelContainer.makePreviewWithSampleData())
        .padding()
}
