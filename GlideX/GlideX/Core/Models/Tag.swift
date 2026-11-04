import SwiftData
import SwiftUI
import Foundation

// MARK: - Tag

/// A label that can be applied to any number of tasks (many-to-many).
@Model
final class Tag {

    // MARK: - Properties

    var name: String          = "New Tag"
    /// 6-digit hex colour string. Use `color` for a SwiftUI `Color`.
    var colorHex: String      = "34C759"
    var createdAt: Date       = Date.now

    // MARK: - Relationships

    /// Tasks that carry this tag. Inverse of `GlideTask.tags`.
    @Relationship(inverse: \GlideTask.tags)
    var tasks: [GlideTask]    = []

    // MARK: - Init

    init(name: String, colorHex: String = "34C759") {
        self.name     = name
        self.colorHex = colorHex
    }

    // MARK: - Computed

    var color: Color { Color(hex: colorHex) ?? .green }
}
