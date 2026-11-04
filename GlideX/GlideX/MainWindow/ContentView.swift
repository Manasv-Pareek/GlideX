import SwiftUI
import SwiftData

/// Root layout of the main Glide window.
///
/// Normally a three-column `NavigationSplitView`:
///   Sidebar (projects + smart lists)  |  Task list  |  Task detail
///
/// When the Guide is selected, the content and detail columns collapse into
/// a single pane — the guide is one continuous window, not a split view.
///
/// ⌘K triggers the command palette via `CommandBarController`.
struct ContentView: View {

    @State private var sidebarSelection: SidebarItem? = .smartList(.today)
    @State private var selectedTask:     GlideTask?

    // MARK: - Body

    var body: some View {
        Group {
            if sidebarSelection == .guide {
                // Guide: sidebar + one full-width pane, no content/detail split.
                NavigationSplitView {
                    SidebarView(selection: $sidebarSelection)
                        .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 420)
                } detail: {
                    GuideView()
                }
            } else {
                NavigationSplitView {
                    SidebarView(selection: $sidebarSelection)
                        .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 420)
                } content: {
                    TaskListView(
                        selection:    sidebarSelection,
                        selectedTask: $selectedTask
                    )
                } detail: {
                    detailPane
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        // ⌘K — handled globally via .commands in GlideApp
        .onReceive(NotificationCenter.default.publisher(for: .glideShowCommandBar)) { _ in
            showCommandBar()
        }
        // Open main window notification from AppDelegate
        .onReceive(NotificationCenter.default.publisher(for: .glideOpenMainWindow)) { _ in
            NSApp.keyWindow?.makeKeyAndOrderFront(nil)
        }
        // Menu-bar activation handled in AppDelegate.setupWindowActivation(),
        // which fires synchronously on the main queue — more reliable here.
    }

    // MARK: - Detail Pane

    @ViewBuilder
    private var detailPane: some View {
        if let task = selectedTask {
            TaskDetailView(task: task)
        } else {
            ContentUnavailableView(
                "No Task Selected",
                systemImage: "checkmark.circle",
                description: Text("Select a task from the list, or press ⌘N to create one.")
            )
        }
    }

    // MARK: - Command Bar

    private func showCommandBar() {
        CommandBarController.shared.show(
            onSelectTask: { task in
                selectedTask = task
                // Try to find the task's "home" in the sidebar
                if let project = task.project {
                    sidebarSelection = .project(project)
                }
            },
            onSelectProject: { project in
                sidebarSelection = .project(project)
                selectedTask     = nil
            },
            onSelectSmart: { list in
                sidebarSelection = .smartList(list)
                selectedTask     = nil
            }
        )
    }
}

// Notification names → App/NotificationNames.swift

#Preview {
    ContentView()
        .modelContainer(ModelContainer.makePreviewWithSampleData())
        .frame(width: 1100, height: 700)
}
