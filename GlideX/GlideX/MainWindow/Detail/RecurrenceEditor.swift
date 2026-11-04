import SwiftUI
import SwiftData

/// Inline recurrence configuration rendered inside `TaskDetailView`'s When section.
///
/// Toggling "Repeat" on creates a new `RecurrenceRule` and inserts it into the context.
/// Toggling off deletes the rule from the context.
struct RecurrenceEditor: View {

    @Bindable var task: GlideTask
    @Environment(\.modelContext) private var context

    // Local shadow state for editing (synced to/from the rule on appear/change)
    @State private var frequency   = Frequency.weekly
    @State private var interval    = 1
    @State private var hasEndDate  = false
    @State private var endDate     = Calendar.current.date(
        byAdding: .month, value: 3, to: .now
    ) ?? .now

    private var hasRule: Bool { task.recurrenceRule != nil }

    var body: some View {
        Toggle("Repeat", isOn: Binding(
            get: { hasRule },
            set: { on in on ? enableRecurrence() : disableRecurrence() }
        ))

        if hasRule {
            Picker("Frequency", selection: $frequency) {
                ForEach(Frequency.allCases) { f in
                    Text(f.label).tag(f)
                }
            }
            .onChange(of: frequency) { _, v in task.recurrenceRule?.frequency = v }

            Stepper("Every \(interval) \(frequency.unitLabel(plural: interval > 1))",
                    value: $interval, in: 1...99)
                .onChange(of: interval) { _, v in task.recurrenceRule?.interval = v }

            Toggle("End date", isOn: $hasEndDate)
                .onChange(of: hasEndDate) { _, has in
                    task.recurrenceRule?.endDate = has ? endDate : nil
                }

            if hasEndDate {
                DatePicker("Ends", selection: $endDate,
                           in: Date.now...,
                           displayedComponents: [.date])
                    .onChange(of: endDate) { _, v in task.recurrenceRule?.endDate = v }
            }
        }
    }

    // MARK: - Helpers

    private func enableRecurrence() {
        let rule = RecurrenceRule(frequency: frequency, interval: interval)
        context.insert(rule)
        task.recurrenceRule = rule
        task.modifiedAt     = .now
    }

    private func disableRecurrence() {
        if let rule = task.recurrenceRule {
            context.delete(rule)
        }
        task.recurrenceRule = nil
        task.modifiedAt     = .now
    }
}
