import SwiftData
import SwiftUI

struct TaskPickerSheet: View {
    @Environment(SessionEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Project.createdAt) private var projects: [Project]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    pickRow(title: "No task", subtitle: "Just focus", colorHex: nil, isSelected: engine.state.task == nil) {
                        engine.setTask(nil)
                        dismiss()
                    }
                }
                ForEach(projects.filter { !$0.openTasks.isEmpty }) { project in
                    Section(project.name) {
                        ForEach(project.openTasks) { task in
                            pickRow(
                                title: task.title,
                                subtitle: TimeFormat.duration(task.totalFocusSeconds) + " focused",
                                colorHex: project.colorHex,
                                isSelected: engine.state.task?.id == task.id
                            ) {
                                engine.setTask(task)
                                dismiss()
                            }
                        }
                    }
                }
            }
            .overlay {
                if projects.allSatisfy({ $0.openTasks.isEmpty }) {
                    ContentUnavailableView(
                        "No tasks yet",
                        systemImage: "checklist",
                        description: Text("Add tasks to a project in the Projects tab.")
                    )
                    .padding(.top, 120)
                }
            }
            .navigationTitle("Focus on")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func pickRow(title: String, subtitle: String, colorHex: String?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(colorHex.map { Color(hex: $0) } ?? Color.secondary.opacity(0.4))
                    .frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(Brand.lagoon).fontWeight(.semibold)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
