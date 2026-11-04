import SwiftUI
import SwiftData

/// A collapsible `Section` for use inside the panel's `List`.
///
/// The chevron header animates open/closed with a spring. Tasks within the
/// section support swipe-to-delete (`.onDelete`).
struct TaskGroupSection: View {

    let title:             String
    let tasks:             [GlideTask]
    var accentColor:       Color  = .primary
    var initiallyExpanded: Bool   = true

    @State private var isExpanded: Bool
    @Environment(\.modelContext) private var context

    // MARK: - Init

    init(
        title: String,
        tasks: [GlideTask],
        accentColor: Color = .primary,
        initiallyExpanded: Bool = true
    ) {
        self.title             = title
        self.tasks             = tasks
        self.accentColor       = accentColor
        self.initiallyExpanded = initiallyExpanded
        self._isExpanded       = State(initialValue: initiallyExpanded)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            header
            if isExpanded {
                ForEach(tasks) { task in
                    TaskRowView(task: task)
                }
            }
        }
    }

    // MARK: - Section Header

    private var header: some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 7) {
                // Section icon
                Image(systemName: sectionIcon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .frame(width: 16)

                // Title — mixed-case, readable
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accentColor)

                // Task count — subdued, same scale as title
                Text("·  \(tasks.count)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(accentColor.opacity(0.45))

                Spacer(minLength: 0)

                // Collapse chevron
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accentColor.opacity(0.5))
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
                    .animation(.spring(response: 0.28, dampingFraction: 0.75), value: isExpanded)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Icon per section title

    private var sectionIcon: String {
        switch title.lowercased() {
        case "pinned":    return "pin.fill"
        case "overdue":   return "exclamationmark.triangle.fill"
        case "today":     return "sun.max.fill"
        case "scheduled": return "calendar"
        case "unplanned": return "circle.dashed"
        case "completed": return "checkmark.circle.fill"
        default:          return "circle.fill"
        }
    }
}
