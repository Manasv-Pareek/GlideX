import SwiftUI
import SwiftData

struct SidebarView: View {

    @Binding var selection: SidebarItem?

    @Query(sort: \Project.sortOrder) private var projects: [Project]
    @Query(filter: #Predicate<GlideTask> { !$0.isCompleted }) private var incomplete: [GlideTask]
    @Environment(\.modelContext) private var context

    @State private var addingProject  = false
    @State private var newProjectName = ""

    // MARK: - Body

    var body: some View {
        List(selection: $selection) {

            // ── Smart List Cards (2-column grid) ────────────────────────
            Section {
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible())],
                    spacing: 10
                ) {
                    ForEach(SmartList.allCases) { list in
                        SmartListCard(
                            list: list,
                            count: smartCount(list),
                            isSelected: selection == .smartList(list)
                        )
                        .onTapGesture {
                            selection = .smartList(list)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 10, bottom: 4, trailing: 10))
            .listRowSeparator(.hidden)

            // ── Projects ────────────────────────────────────────────────
            Section("Projects") {
                // Inbox
                Label {
                    HStack {
                        Text("Inbox")
                        Spacer()
                        let count = incomplete.filter { $0.project == nil }.count
                        if count > 0 {
                            Text("\(count)")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "tray.fill")
                        .foregroundStyle(.secondary)
                }
                .tag(SidebarItem.inbox)

                // User projects
                ForEach(projects.filter { !$0.isArchived }) { project in
                    Label {
                        HStack {
                            Text(project.name)
                            Spacer()
                            let count = project.activeTasks.count
                            if count > 0 {
                                Text("\(count)")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } icon: {
                        Image(systemName: project.iconName)
                            .foregroundStyle(project.color)
                    }
                    .tag(SidebarItem.project(project))
                }
                .onDelete(perform: deleteProjects)

                // Add project row
                if addingProject {
                    HStack {
                        Image(systemName: "folder.badge.plus")
                            .foregroundStyle(Color.accentColor)
                        TextField("Project name", text: $newProjectName)
                            .onSubmit(commitNewProject)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        // Guide is pinned to the true bottom of the sidebar, outside the
        // scrollable list, so it stays put no matter how many projects pile up.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                GuideRow(isSelected: selection == .guide) {
                    selection = .guide
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .background(.bar)
        }
        .navigationTitle("Glide")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    addingProject  = true
                    newProjectName = ""
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
                .help("New Project (⌘⇧N)")
            }
        }
    }

    // MARK: - Smart Count Helpers

    private func smartCount(_ list: SmartList) -> Int {
        switch list {
        case .today:
            let cal   = Calendar.current
            let start = cal.startOfDay(for: .now)
            let end   = cal.date(byAdding: .day, value: 1, to: start)!
            let dp    = Date.distantPast
            let df    = Date.distantFuture
            return incomplete.filter {
                $0.dueDate != nil &&
                ($0.dueDate ?? dp) >= start &&
                ($0.dueDate ?? df) <  end
            }.count
        case .overdue:
            let start = Calendar.current.startOfDay(for: .now)
            let dp    = Date.distantPast
            return incomplete.filter {
                $0.dueDate != nil && ($0.dueDate ?? dp) < start
            }.count
        case .unplanned:
            return incomplete.filter { $0.dueDate == nil }.count
        case .highPriority:
            return incomplete.filter { $0.priorityRawValue == Priority.high.rawValue }.count
        case .completed:
            return 0
        }
    }

    private func commitNewProject() {
        let name = newProjectName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { addingProject = false; return }
        let project = Project(
            name: name,
            sortOrder: Double(projects.count) * 1000
        )
        context.insert(project)
        try? context.save()
        selection     = .project(project)
        addingProject  = false
        newProjectName = ""
    }

    private func deleteProjects(at offsets: IndexSet) {
        let visible = projects.filter { !$0.isArchived }
        offsets.map { visible[$0] }.forEach { context.delete($0) }
        try? context.save()
    }
}

// MARK: - Smart List Card

/// A softened, translucent card — a light tint of the list's color over a
/// glass background, rather than a bold solid block. The icon and count
/// carry the color instead of the card itself.
private struct SmartListCard: View {
    let list:       SmartList
    let count:      Int
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Image(systemName: list.sfSymbol)
                    .font(.title2.bold())
                    .foregroundStyle(list.color)
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(.title.bold())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .animation(.default, value: count)
            }
            Spacer(minLength: 8)
            Text(list.rawValue)
                .font(.footnote.bold())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(minWidth: 100, maxWidth: .infinity, minHeight: 88)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(list.color.opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(list.color.opacity(0.3), lineWidth: 1)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(list.color.opacity(0.7), lineWidth: 2.5)
            }
        }
        .scaleEffect(isSelected ? 0.97 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Guide Row (pinned footer)

/// The "Guide" entry, anchored to the bottom of the sidebar via
/// `.safeAreaInset`, outside the scrollable project list. Since it lives
/// outside the `List`, it drives selection manually rather than via `.tag`.
private struct GuideRow: View {
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(.secondary)
                Text("Guide")
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(backgroundColor)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
    }

    private var backgroundColor: Color {
        if isSelected  { return Color.secondary.opacity(0.25) }
        if isHovering  { return Color.secondary.opacity(0.12) }
        return .clear
    }
}
