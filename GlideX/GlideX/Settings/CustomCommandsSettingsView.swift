import SwiftUI
import SwiftData

/// Settings tab for creating and managing user-defined command shortcuts.
///
/// Users define a short **trigger** phrase (e.g. "eod") and map it to any
/// valid Glide command (e.g. "move today to tomorrow"). Typing the trigger in
/// the command bar runs the underlying command instantly.
struct CustomCommandsSettingsView: View {

    @Environment(\.modelContext) private var context
    @Query(sort: \CustomCommand.sortOrder) private var commands: [CustomCommand]

    @State private var showAdd    = false
    @State private var editTarget: CustomCommand?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            // ── Header ────────────────────────────────────────────────────────
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Custom Commands")
                        .font(.headline)
                    Text("Type a trigger in the command bar to instantly run a command.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    showAdd = true
                } label: {
                    Label("Add Command", systemImage: "plus")
                }
                .controlSize(.small)
            }

            // ── List / Empty State ────────────────────────────────────────────
            if commands.isEmpty {
                emptyState
            } else {
                commandList
            }

            // ── Usage hint ───────────────────────────────────────────────────
            if !commands.isEmpty {
                Text("Tip: Triggers are case-insensitive. Type the exact trigger in the command bar and press Return.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: 480, alignment: .topLeading)
        // Add sheet
        .sheet(isPresented: $showAdd) {
            CommandEditorSheet(existingCommand: nil) { trigger, commandText, label, icon in
                let cmd = CustomCommand(trigger: trigger, commandText: commandText,
                                        label: label, icon: icon)
                cmd.sortOrder = commands.count
                context.insert(cmd)
                try? context.save()
            }
        }
        // Edit sheet
        .sheet(item: $editTarget) { cmd in
            CommandEditorSheet(existingCommand: cmd) { trigger, commandText, label, icon in
                cmd.trigger     = trigger
                cmd.commandText = commandText
                cmd.label       = label
                cmd.icon        = icon
                try? context.save()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "wand.and.sparkles")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("No custom commands yet")
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
            Text("Example: type \u{201C}eod\u{201D} to run \u{201C}move today to tomorrow\u{201D}")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    // MARK: - Command List

    private var commandList: some View {
        VStack(spacing: 0) {
            ForEach(commands) { cmd in
                commandRow(cmd)
                if cmd.id != commands.last?.id {
                    Divider().padding(.leading, 44)
                }
            }
        }
        .background(.background.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.quaternary, lineWidth: 0.5)
        )
    }

    private func commandRow(_ cmd: CustomCommand) -> some View {
        HStack(spacing: 10) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.purple.opacity(0.12))
                    .frame(width: 28, height: 28)
                Image(systemName: cmd.icon)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.purple)
            }

            // Trigger + label
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(cmd.trigger)
                        .font(.callout.monospaced().weight(.semibold))
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(cmd.label)
                        .font(.callout)
                }
                Text(cmd.commandText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            // Edit
            Button {
                editTarget = cmd
            } label: {
                Image(systemName: "pencil")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(6)
            .contentShape(Rectangle())
            .help("Edit command")

            // Delete
            Button {
                withAnimation {
                    context.delete(cmd)
                    try? context.save()
                }
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundStyle(.red.opacity(0.7))
            }
            .buttonStyle(.plain)
            .padding(6)
            .contentShape(Rectangle())
            .help("Delete command")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

// MARK: - Command Editor Sheet

/// Sheet for creating or editing a custom command.
/// Shows a live parse preview so the user knows whether their command text is valid.
struct CommandEditorSheet: View {

    /// Pass `nil` to create a new command; pass an existing one to edit.
    let existingCommand: CustomCommand?

    /// Called on save with (trigger, commandText, label, icon).
    let onSave: (String, String, String, String) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var trigger:     String = ""
    @State private var commandText: String = ""
    @State private var label:       String = ""
    @State private var icon:        String = "wand.and.sparkles"

    // MARK: - Validation

    private var parsedPreview: ParsedCommand? {
        let t = commandText.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let parsed = CommandParser.parse(t)
        return parsed.isCommand ? parsed : nil
    }

    private var isValid: Bool {
        !trigger.trimmingCharacters(in: .whitespaces).isEmpty &&
        !label.trimmingCharacters(in: .whitespaces).isEmpty &&
        parsedPreview != nil
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // Title
            Text(existingCommand == nil ? "New Custom Command" : "Edit Command")
                .font(.title3.weight(.semibold))
                .padding(.bottom, 20)

            // Trigger
            fieldRow(
                label: "Trigger",
                hint:  "What you type — e.g. eod, sprint-start, review"
            ) {
                TextField("e.g. eod", text: $trigger)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .autocorrectionDisabled()
                    .textCase(.lowercase)
                    .onChange(of: trigger) { _, new in
                        trigger = new.lowercased()
                    }
            }

            // Label
            fieldRow(
                label: "Name",
                hint:  "Shown in the command bar"
            ) {
                TextField("e.g. End of Day", text: $label)
                    .textFieldStyle(.roundedBorder)
            }

            // Command text
            fieldRow(
                label: "Command",
                hint:  "Any valid Glide command phrase"
            ) {
                TextField("e.g. move today to tomorrow", text: $commandText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }

            // Live parse preview
            parsePreviewArea
                .padding(.top, 4)
                .padding(.bottom, 20)

            // Reference card
            referenceCard

            Spacer(minLength: 16)

            // Action buttons
            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Spacer()
                Button("Save") {
                    onSave(
                        trigger.trimmingCharacters(in: .whitespaces).lowercased(),
                        commandText.trimmingCharacters(in: .whitespaces),
                        label.trimmingCharacters(in: .whitespaces),
                        icon
                    )
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .disabled(!isValid)
            }
        }
        .padding(24)
        .frame(width: 420)
        .onAppear {
            if let cmd = existingCommand {
                trigger     = cmd.trigger
                commandText = cmd.commandText
                label       = cmd.label
                icon        = cmd.icon
            }
        }
    }

    // MARK: - Parse Preview

    @ViewBuilder
    private var parsePreviewArea: some View {
        let trimmed = commandText.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            EmptyView()
        } else if parsedPreview != nil {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                Text("Valid command — will work in the command bar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
        } else {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Text("Not a recognised command. Check the examples below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
        }
    }

    // MARK: - Reference Card

    private var referenceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Command examples")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 3) {
                exampleRow("mark all done")
                exampleRow("move today to tomorrow")
                exampleRow("move overdue to next week")
                exampleRow("move #Design to friday")
                exampleRow("set #Work to high priority")
                exampleRow("clear completed")
                exampleRow("show overdue")
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }

    private func exampleRow(_ text: String) -> some View {
        Button {
            commandText = text
        } label: {
            Text(text)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Use this example")
    }

    // MARK: - Field Row

    private func fieldRow<Content: View>(
        label:   String,
        hint:    String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("·")
                    .foregroundStyle(.tertiary)
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            content()
        }
        .padding(.bottom, 14)
    }
}

// MARK: - Preview

#Preview {
    CustomCommandsSettingsView()
        .modelContainer(ModelContainer.preview)
}
