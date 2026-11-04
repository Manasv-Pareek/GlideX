import SwiftUI
import SwiftData

// MARK: - Result Type

enum CommandResult: Identifiable {
    case task(GlideTask)
    case project(Project)
    case smartList(SmartList)
    case action(label: String, icon: String, handler: () -> Void)

    var id: String {
        switch self {
        case .task(let t):      return "task-\(t.persistentModelID)"
        case .project(let p):   return "project-\(p.persistentModelID)"
        case .smartList(let l): return "smart-\(l.id)"
        case .action(let l, _, _): return "action-\(l)"
        }
    }

    var label: String {
        switch self {
        case .task(let t):      return t.title.isEmpty ? "Untitled" : t.title
        case .project(let p):   return p.name
        case .smartList(let l): return l.rawValue
        case .action(let l, _, _): return l
        }
    }

    var icon: String {
        switch self {
        case .task(let t):
            return t.isCompleted ? "checkmark.circle.fill" : "circle"
        case .project(let p):   return p.iconName
        case .smartList(let l): return l.sfSymbol
        case .action(_, let i, _): return i
        }
    }

    var color: Color {
        switch self {
        case .task:             return .primary
        case .project(let p):  return p.color
        case .smartList(let l): return l.color
        case .action:          return .accentColor
        }
    }

    var subtitle: String? {
        switch self {
        case .task(let t):
            if let due = t.dueDate { return due.formatted(date: .abbreviated, time: .omitted) }
            return t.project?.name
        case .project(let p):
            return "\(p.activeTasks.count) tasks"
        case .smartList, .action:
            return nil
        }
    }
}

// MARK: - CommandBarView

/// ⌘K command palette: search across tasks, projects, smart lists and actions.
/// Hosted inside an NSPanel managed by CommandBarController.
struct CommandBarView: View {

    @Query(sort: \GlideTask.modifiedAt, order: .reverse) private var tasks: [GlideTask]
    @Query(sort: \Project.name)                          private var projects: [Project]
    @Environment(\.modelContext) private var context

    // Callbacks injected by CommandBarController
    var onSelectTask:    (GlideTask)    -> Void = { _ in }
    var onSelectProject: (Project)      -> Void = { _ in }
    var onSelectSmart:   (SmartList)    -> Void = { _ in }
    var onDismiss:                       () -> Void = {}

    @State private var query        = ""
    @State private var highlighted  = 0
    @FocusState private var focused: Bool

    private var results: [CommandResult] {
        buildResults(query: query)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            searchField
            Divider()
            resultsList
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 20, x: 0, y: 8)
        .frame(width: 580)
        .onAppear { focused = true; highlighted = 0 }
    }

    // MARK: - Search Field

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.title3)

            TextField("Search tasks, projects, actions…", text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($focused)
                .onChange(of: query) { _, _ in highlighted = 0 }
                .onKeyPress(.upArrow)   { move(-1); return .handled }
                .onKeyPress(.downArrow) { move(+1); return .handled }
                .onKeyPress(.return)    { selectHighlighted(); return .handled }
                .onKeyPress(.escape)    { onDismiss(); return .handled }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - Results List

    @ViewBuilder
    private var resultsList: some View {
        if results.isEmpty {
            Text("No results")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(24)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(results.prefix(12).enumerated()), id: \.element.id) { idx, result in
                            ResultRow(result: result, isHighlighted: idx == highlighted)
                                .id(idx)
                                .onTapGesture { select(result) }
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: 360)
                .onChange(of: highlighted) { _, idx in
                    withAnimation { proxy.scrollTo(idx, anchor: .center) }
                }
            }
        }
    }

    // MARK: - Result Building

    private func buildResults(query q: String) -> [CommandResult] {
        var out = [CommandResult]()
        let lq  = q.lowercased()

        // Actions (always shown when query is empty or matches)
        let actions: [(String, String, () -> Void)] = [
            ("New Task",    "plus.circle",    { self.createAndSelectTask() }),
            ("New Project", "folder.badge.plus", { /* TODO: trigger sidebar add */ }),
        ]
        for (label, icon, handler) in actions where q.isEmpty || label.localizedCaseInsensitiveContains(q) {
            out.append(.action(label: label, icon: icon, handler: handler))
        }

        // Smart lists
        for list in SmartList.allCases where q.isEmpty || list.rawValue.localizedCaseInsensitiveContains(q) {
            out.append(.smartList(list))
        }

        // Projects
        for p in projects where q.isEmpty || p.name.localizedCaseInsensitiveContains(q) {
            out.append(.project(p))
        }

        // Tasks
        let matchingTasks = q.isEmpty
            ? Array(tasks.prefix(8))
            : tasks.filter { $0.title.localizedCaseInsensitiveContains(lq) }
        out.append(contentsOf: matchingTasks.prefix(20).map { .task($0) })

        return out
    }

    // MARK: - Keyboard Navigation

    private func move(_ delta: Int) {
        let max = min(results.count, 12)
        guard max > 0 else { return }
        highlighted = (highlighted + delta + max) % max
    }

    private func selectHighlighted() {
        guard highlighted < results.count else { return }
        select(results[highlighted])
    }

    private func select(_ result: CommandResult) {
        switch result {
        case .task(let t):      onSelectTask(t);    onDismiss()
        case .project(let p):   onSelectProject(p); onDismiss()
        case .smartList(let l): onSelectSmart(l);   onDismiss()
        case .action(_, _, let h): h();             onDismiss()
        }
    }

    private func createAndSelectTask() {
        let task = GlideTask(title: query.isEmpty ? "New Task" : query)
        context.insert(task)
        try? context.save()
        onSelectTask(task)
    }
}

// MARK: - Result Row

private struct ResultRow: View {
    let result: CommandResult
    let isHighlighted: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: result.icon)
                .font(.callout)
                .foregroundStyle(result.color)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(result.label)
                    .font(.callout)
                    .lineLimit(1)
                if let sub = result.subtitle {
                    Text(sub)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            isHighlighted
                ? Color.accentColor.opacity(0.15)
                : Color.clear,
            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7))
    }
}
