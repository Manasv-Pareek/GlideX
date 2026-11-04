import SwiftData
import Foundation

/// A user-defined command alias stored in SwiftData.
///
/// When the user types `trigger` in the command bar, Glide expands it to
/// `commandText` and runs it through `CommandParser` — so any valid command
/// phrase can be saved as a personal shortcut.
///
/// **Example:**
/// ```
/// trigger:     "eod"
/// commandText: "move today to tomorrow"
/// label:       "End of Day"
/// ```
@Model
final class CustomCommand {

    var trigger:     String = ""   // What the user types in the bar
    var commandText: String = ""   // The command phrase to expand to
    var label:       String = ""   // Display name shown in the UI
    var icon:        String = "wand.and.sparkles"
    var sortOrder:   Int    = 0
    var createdAt:   Date   = Date.now

    init(
        trigger:     String,
        commandText: String,
        label:       String,
        icon:        String = "wand.and.sparkles"
    ) {
        self.trigger     = trigger
        self.commandText = commandText
        self.label       = label
        self.icon        = icon
        self.sortOrder   = 0
        self.createdAt   = .now
    }
}
