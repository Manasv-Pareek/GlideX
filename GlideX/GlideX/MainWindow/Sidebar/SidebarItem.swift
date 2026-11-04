import Foundation

/// Represents a selection in the sidebar's List.
///
/// `@Model` classes are `Hashable` via `persistentModelID`, so `case project(Project)`
/// is safe to use as a `NavigationSplitView` selection value.
enum SidebarItem: Hashable {
    /// One of the three built-in smart filtered views.
    case smartList(SmartList)
    /// Tasks with no assigned project (the Inbox).
    case inbox
    /// Tasks belonging to a specific project.
    case project(Project)
    /// The in-app feature guide.
    case guide
}
