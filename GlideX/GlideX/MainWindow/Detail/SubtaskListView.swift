import SwiftUI
import SwiftData

/// Inline subtask manager rendered inside `TaskDetailView`'s Subtasks section.
struct SubtaskListView: View {

    @Bindable var parentTask: GlideTask
    @Environment(\.modelContext) private var context

    @State private var newSubtaskTitle = ""
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Existing subtasks
            ForEach(parentTask.subtasks) { subtask in
                @Bindable var subtask = subtask
                HStack(spacing: 8) {
                    CheckboxButton(isChecked: $subtask.isCompleted, priority: subtask.priority) {
                        subtask.completedAt = subtask.isCompleted ? .now : nil
                        subtask.modifiedAt  = .now
                        try? context.save()
                    }

                    Text(subtask.title.isEmpty ? "Untitled" : subtask.title)
                        .foregroundStyle(subtask.isCompleted ? Color.secondary : Color.primary)
                        .strikethrough(subtask.isCompleted, color: .secondary)
                        .font(.callout)

                    Spacer()

                    Button(role: .destructive) {
                        withAnimation {
                            context.delete(subtask)
                            try? context.save()
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red.opacity(0.7))
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Add subtask row
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .foregroundStyle(Color.accentColor)
                    .font(.caption)

                TextField("Add subtask", text: $newSubtaskTitle)
                    .font(.callout)
                    .focused($addFieldFocused)
                    .onSubmit(commitSubtask)
            }
        }
    }

    // MARK: - Helpers

    private func commitSubtask() {
        let title = newSubtaskTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        let sub       = GlideTask(title: title)
        sub.parent    = parentTask
        context.insert(sub)
        parentTask.subtasks.append(sub)
        try? context.save()
        newSubtaskTitle = ""
        addFieldFocused = true
    }
}
