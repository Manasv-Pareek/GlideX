import Foundation

// Central registry of app-internal notification names.
// Defined in a plain Foundation file (no actor context) so these statics
// carry no implicit @MainActor isolation and are safe to reference from
// nonisolated contexts such as UNUserNotificationCenterDelegate methods.
extension Notification.Name {
    static let glideShowCommandBar   = Notification.Name("glide.showCommandBar")
    static let glideOpenMainWindow   = Notification.Name("glide.openMainWindow")
    static let glideTaskCountChanged = Notification.Name("glide.taskCountChanged")
    static let glideMarkTaskComplete = Notification.Name("glide.markTaskComplete")
    static let glideOpenSettings     = Notification.Name("glide.openSettings")
    // Panel command surface — "show" command filters the panel to a task subset
    static let glideFilterPanel  = Notification.Name("glide.filterPanel")
    static let glideClearFilter  = Notification.Name("glide.clearFilter")
    // Fired every time the panel becomes visible — used for data refresh
    static let glidePanelDidShow = Notification.Name("glide.panelDidShow")
}
