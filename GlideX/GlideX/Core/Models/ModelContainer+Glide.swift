import SwiftData
import Foundation

extension ModelContainer {

    // MARK: - Shared Schema

    static let glideSchema = Schema([
        GlideTask.self,
        Project.self,
        Tag.self,
        RecurrenceRule.self,
        CustomCommand.self,
    ])

    // MARK: - Production Container (CloudKit)

    /// The shared container used throughout the app.
    ///
    /// CloudKit sync via `ModelConfiguration(cloudKitDatabase: .automatic)` requires:
    /// 1. The iCloud capability + CloudKit container added in Xcode Signing & Capabilities.
    /// 2. The container ID in `Glide.entitlements` matching what's provisioned in the portal.
    ///
    /// If CloudKit isn't provisioned yet (e.g. during early local development), the
    /// initialiser falls back to a local-only store so the app still launches.
    static let glide: ModelContainer = {
        do {
            let config = ModelConfiguration(
                schema: glideSchema,
                cloudKitDatabase: .automatic
            )
            return try ModelContainer(for: glideSchema, configurations: config)
        } catch {
            // CloudKit container not provisioned yet — fall back to local storage.
            // Remove this fallback once the iCloud container is set up.
            do {
                let localConfig = ModelConfiguration(
                    schema: glideSchema,
                    cloudKitDatabase: .none
                )
                return try ModelContainer(for: glideSchema, configurations: localConfig)
            } catch {
                fatalError("Cannot create ModelContainer — schema may be invalid: \(error)")
            }
        }
    }()

    // MARK: - Preview / Test Container (in-memory)

    /// Isolated in-memory container for SwiftUI Previews and unit tests.
    /// Never persists data between launches.
    static var preview: ModelContainer {
        let config = ModelConfiguration(
            schema: glideSchema,
            isStoredInMemoryOnly: true
        )
        // swiftlint:disable:next force_try
        return try! ModelContainer(for: glideSchema, configurations: config)
    }

    // MARK: - Sample Data

    /// Populates a preview container with representative data for canvas previews.
    @discardableResult
    static func makePreviewWithSampleData() -> ModelContainer {
        let container = preview
        let ctx = container.mainContext

        // Projects
        let work    = Project(name: "Work",    colorHex: "007AFF", iconName: "briefcase.fill")
        let personal = Project(name: "Personal", colorHex: "34C759", iconName: "house.fill")
        ctx.insert(work)
        ctx.insert(personal)

        // Tags
        let urgent = Tag(name: "Urgent",  colorHex: "FF3B30")
        let review = Tag(name: "Review",  colorHex: "FF9500")
        ctx.insert(urgent)
        ctx.insert(review)

        // Tasks
        let t1 = GlideTask(title: "Ship Phase 4 PR",
                           dueDate: Calendar.current.startOfDay(for: .now),
                           priority: .high,
                           project: work)
        t1.tags = [urgent]

        let t2 = GlideTask(title: "Review design mocks",
                           dueDate: Calendar.current.date(byAdding: .day, value: 1, to: .now),
                           priority: .medium,
                           project: work)
        t2.tags = [review]

        let t3 = GlideTask(title: "Buy groceries",
                           dueDate: Calendar.current.date(byAdding: .day, value: -1, to: .now), // overdue
                           priority: .low,
                           project: personal)

        let t4 = GlideTask(title: "Read SwiftData WWDC notes", priority: .none, project: personal)

        [t1, t2, t3, t4].forEach { ctx.insert($0) }

        // Subtask
        let sub = GlideTask(title: "Write unit tests", priority: .medium)
        sub.parent = t1
        ctx.insert(sub)

        // Recurrence rule on t4
        let rule = RecurrenceRule(frequency: .weekly, interval: 1)
        ctx.insert(rule)
        t4.recurrenceRule = rule

        try? ctx.save()
        return container
    }
}
