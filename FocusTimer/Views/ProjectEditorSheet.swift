import SwiftData
import SwiftUI

/// Creates a project, or edits one when `project` is given.
struct ProjectEditorSheet: View {
    @Environment(SessionEngine.self) private var engine
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let project: Project?

    @State private var name = ""
    @State private var colorHex = ProjectColor.all[0].hex

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Project name", text: $name)
                        .font(.title3)
                }
                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(ProjectColor.all) { option in
                            Button {
                                colorHex = option.hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: option.hex))
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        if option.hex == colorHex {
                                            Circle().strokeBorder(.white, lineWidth: 3).padding(3)
                                            Image(systemName: "checkmark").font(.headline).foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.name)
                            .accessibilityAddTraits(option.hex == colorHex ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .navigationTitle(project == nil ? "New project" : "Edit project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear {
                if let project {
                    name = project.name
                    colorHex = project.colorHex
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        if let project {
            project.name = trimmedName
            project.colorHex = colorHex
        } else {
            modelContext.insert(Project(name: trimmedName, colorHex: colorHex))
        }
        engine.save()
        engine.taskDetailsChanged()
        dismiss()
    }
}
