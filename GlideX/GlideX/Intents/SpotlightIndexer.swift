import CoreSpotlight
import UniformTypeIdentifiers
import OSLog

/// Indexes Glide tasks in CoreSpotlight so they appear in macOS Spotlight search.
///
/// Call `indexAll(tasks:)` on app launch and whenever the task list changes.
/// Tasks are indexed by their `notificationID` so updates replace the existing item.
@MainActor
final class SpotlightIndexer {

    // MARK: - Singleton

    static let shared = SpotlightIndexer()
    private let log = Logger(subsystem: "com.glide.app", category: "Spotlight")
    private let domainIdentifier = "com.glide.app.tasks"

    private init() {}

    // MARK: - Index Operations

    /// Indexes (or updates) a batch of tasks. Existing items with matching IDs are replaced.
    func indexAll(tasks: [GlideTask]) {
        let items = tasks.map { makeItem(for: $0) }
        let count = tasks.count  // snapshot Int (Sendable) — avoids capturing [GlideTask]
        CSSearchableIndex.default().indexSearchableItems(items) { [weak self] error in
            if let error { self?.log.error("Spotlight batch index failed: \(error)") }
            else { self?.log.debug("Indexed \(count) tasks in Spotlight") }
        }
    }

    /// Indexes or updates a single task.
    func reindex(_ task: GlideTask) {
        let item = makeItem(for: task)
        CSSearchableIndex.default().indexSearchableItems([item]) { [weak self] error in
            if let error { self?.log.error("Spotlight reindex failed: \(error)") }
        }
    }

    /// Removes a single task from the index (e.g. when it's deleted).
    func remove(_ task: GlideTask) {
        CSSearchableIndex.default()
            .deleteSearchableItems(withIdentifiers: [task.notificationID]) { [weak self] error in
                if let error { self?.log.error("Spotlight delete failed: \(error)") }
            }
    }

    /// Removes all Glide tasks from the Spotlight index.
    func removeAll() {
        CSSearchableIndex.default()
            .deleteSearchableItems(withDomainIdentifiers: [domainIdentifier]) { [weak self] error in
                if let error { self?.log.error("Spotlight removeAll failed: \(error)") }
            }
    }

    // MARK: - Item Construction

    private func makeItem(for task: GlideTask) -> CSSearchableItem {
        let attrs = CSSearchableItemAttributeSet(contentType: .text)
        attrs.title              = task.title.isEmpty ? "Untitled Task" : task.title
        attrs.contentDescription = task.notes.isEmpty ? nil : task.notes
        attrs.keywords           = task.tags.map(\.name)

        if let due = task.dueDate {
            attrs.dueDate = due
        }

        // Mark completed tasks so Spotlight can show contextual info
        attrs.completionDate = task.completedAt

        return CSSearchableItem(
            uniqueIdentifier: task.notificationID,
            domainIdentifier: domainIdentifier,
            attributeSet: attrs
        )
    }
}
