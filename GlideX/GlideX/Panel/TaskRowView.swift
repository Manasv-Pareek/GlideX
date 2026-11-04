import SwiftUI
import SwiftData

/// A single task row inside the panel's list.
///
/// Features:
/// - Animated `CheckboxButton` that completes/reopens the task
/// - Swipe-right gesture to complete (or undo completion)
/// - Overdue label in red with warning icon
/// - Priority dot (coloured circle) on the trailing edge
/// - Hover-reveal pin/unpin button
/// - Recurrence icon when a rule is attached
struct TaskRowView: View {

    @Bindable var task: GlideTask
    @Environment(\.modelContext) private var context

    @State private var isHovered    = false
    @State private var swipeOffset: CGFloat = 0

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .leading) {
            swipeReveal
            rowContent
                .offset(x: swipeOffset > 0 ? swipeOffset : 0)
                .gesture(swipeGesture)
        }
        .clipped()
    }

    // MARK: - Row content

    private var rowContent: some View {
        HStack(spacing: 10) {
            // onToggle fires after the binding is already flipped, so
            // task.isCompleted already holds the new value here.
            CheckboxButton(isChecked: $task.isCompleted, priority: task.priority) {
                task.completedAt = task.isCompleted ? .now : nil
                task.modifiedAt  = .now
                if task.isCompleted { task.isPinned = false }
                try? context.save()
            }

            titleStack

            Spacer(minLength: 0)

            trailingDecorations
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(rowBackground)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    // MARK: - Swipe

    /// Background that slides in from the left as the user drags.
    @ViewBuilder
    private var swipeReveal: some View {
        if swipeOffset > 0 {
            HStack(spacing: 0) {
                Image(systemName: swipeOffset > 55 ? swipeConfirmedIcon : swipeIcon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56)
                    .scaleEffect(min(1.0, swipeOffset / 44))
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: swipeOffset > 55)
                Spacer()
            }
            .frame(maxHeight: .infinity)
            .background(swipeColor.opacity(min(1.0, swipeOffset / 55)))
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                // Only activate on predominantly horizontal rightward drags
                let dx = value.translation.width
                let dy = value.translation.height
                guard dx > 0, abs(dx) > abs(dy) else { return }
                swipeOffset = min(110, dx)
            }
            .onEnded { _ in
                let triggered = swipeOffset > 55
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    swipeOffset = 0
                }
                guard triggered else { return }
                // Toggle completion atomically
                let nowComplete = !task.isCompleted
                task.isCompleted = nowComplete
                task.completedAt = nowComplete ? .now : nil
                task.modifiedAt  = .now
                if nowComplete { task.isPinned = false }
                try? context.save()
            }
    }

    /// Colour of the swipe action background.
    private var swipeColor: Color {
        task.isCompleted
            ? Color(hex: "378ADD") ?? .blue    // undo = blue
            : Color(hex: "34C759") ?? .green   // complete = green
    }

    /// Icon shown while dragging.
    private var swipeIcon: String {
        task.isCompleted ? "arrow.uturn.left" : "checkmark"
    }

    /// Icon shown once the drag has crossed the trigger threshold.
    private var swipeConfirmedIcon: String {
        task.isCompleted ? "arrow.uturn.left.circle.fill" : "checkmark.circle.fill"
    }

    // MARK: - Subviews

    private var titleStack: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(task.title.isEmpty ? "Untitled" : task.title)
                .font(.callout)
                .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                .strikethrough(task.isCompleted, color: .secondary)
                .lineLimit(2)

            if let due = task.dueDate {
                dueDateLabel(for: due)
            }

            // Inline actions surface only for stale incomplete tasks
            if !task.isCompleted && task.overdueLevel == .stale {
                staleActionBar
            }
        }
    }

    private func dueDateLabel(for date: Date) -> some View {
        HStack(spacing: 3) {
            switch task.overdueLevel {
            case .none:
                // Neutral — no icon needed
                Text(relativeDateString(for: date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

            case .aging:
                // 1–2 days late: orange triangle
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                Text(relativeDateString(for: date))
                    .font(.caption2)
                    .foregroundStyle(.orange)

            case .stale:
                // 3+ days late: red triangle + days-overdue count
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(.red)
                Text("Stale · \(task.daysOverdue)d")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.red)
            }
        }
    }

    /// Two compact capsule buttons shown below the title for stale tasks.
    private var staleActionBar: some View {
        HStack(spacing: 6) {
            Button {
                task.dueDate    = Calendar.current.startOfDay(for: .now)
                task.modifiedAt = .now
                try? context.save()
            } label: {
                Text("Reschedule")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Move due date to today")

            Button(role: .destructive) {
                NotificationManager.shared.cancelReminder(for: task)
                SpotlightIndexer.shared.remove(task)
                context.delete(task)
                try? context.save()
            } label: {
                Text("Delete")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.red.opacity(0.10), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Delete this task")
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private var trailingDecorations: some View {
        HStack(spacing: 6) {
            if task.priority != .none, !task.isCompleted {
                Circle()
                    .fill(Color(hex: task.priority.color) ?? .accentColor)
                    .frame(width: 7, height: 7)
            }

            if task.recurrenceRule != nil {
                Image(systemName: "repeat")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
            }

            // Gmail source badge — tapping opens the original thread in the browser
            if let threadId = task.gmailThreadId {
                Button {
                    if let url = GmailAPIClient.threadURL(threadId) {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Image(systemName: "envelope.fill")
                        .font(.caption2)
                        .foregroundStyle(.red.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help("Open in Gmail")
            }

            if isHovered, !task.isCompleted {
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        task.isPinned.toggle()
                    }
                } label: {
                    Image(systemName: task.isPinned ? "pin.fill" : "pin")
                        .font(.caption)
                        .foregroundStyle(task.isPinned ? Color.orange : Color.secondary)
                }
                .buttonStyle(.plain)
                .help(task.isPinned ? "Unpin task" : "Pin task")
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isHovered)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isHovered {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        } else {
            Color.clear
        }
    }

    // MARK: - Helpers

    private func relativeDateString(for date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date)     { return "Today" }
        if cal.isDateInTomorrow(date)  { return "Tomorrow" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: date)
    }
}
