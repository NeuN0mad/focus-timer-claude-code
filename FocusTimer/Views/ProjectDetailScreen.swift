import SwiftData
import SwiftUI

struct ProjectDetailScreen: View {
    @Environment(SessionEngine.self) private var engine
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    let project: Project

    @State private var newTaskTitle = ""
    @State private var editing = false
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        let color = Color(hex: project.colorHex)
        List {
            Section {
                summary(color: color)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            Section("Tasks") {
                ForEach(project.openTasks) { task in
                    TaskRow(task: task, color: color, onStart: { start(task) }, onToggleDone: { toggleDone(task) })
                        .swipeActions(edge: .trailing) {
                            Button("Delete", systemImage: "trash", role: .destructive) { delete(task) }
                        }
                        .swipeActions(edge: .leading) {
                            Button("Done", systemImage: "checkmark") { toggleDone(task) }
                                .tint(color)
                        }
                }
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(color)
                        .font(.title3)
                    TextField("Add a task", text: $newTaskTitle)
                        .focused($addFieldFocused)
                        .submitLabel(.done)
                        .onSubmit(addTask)
                }
            }
            .listRowBackground(Brand.card)

            if !project.doneTasks.isEmpty {
                Section("Done") {
                    ForEach(project.doneTasks) { task in
                        TaskRow(task: task, color: color, onStart: nil, onToggleDone: { toggleDone(task) })
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) { delete(task) }
                            }
                    }
                }
                .listRowBackground(Brand.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Brand.background.ignoresSafeArea())
        .navigationTitle(project.name)
        .toolbar {
            Button("Edit") { editing = true }
        }
        .sheet(isPresented: $editing) {
            ProjectEditorSheet(project: project)
        }
    }

    private func summary(color: Color) -> some View {
        HStack(spacing: 16) {
            StatTile(title: "Focused", value: TimeFormat.duration(project.totalFocusSeconds), color: color)
            StatTile(title: "Sessions", value: "\(project.sessions.count)", color: color)
            StatTile(title: "Open tasks", value: "\(project.openTasks.count)", color: color)
        }
        .padding(.vertical, 8)
    }

    private func start(_ task: FocusTask) {
        engine.startFocus(on: task)
        router.tab = .focus
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        modelContext.insert(FocusTask(title: title, project: project))
        newTaskTitle = ""
        engine.save()
        addFieldFocused = true
    }

    private func toggleDone(_ task: FocusTask) {
        withAnimation {
            task.isDone.toggle()
        }
        engine.save()
    }

    private func delete(_ task: FocusTask) {
        let id = task.id
        modelContext.delete(task)
        engine.tasksDeleted(ids: [id])
        engine.save()
    }
}

struct TaskRow: View {
    let task: FocusTask
    let color: Color
    let onStart: (() -> Void)?
    let onToggleDone: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggleDone) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? color : .secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(task.isDone ? "Mark as not done" : "Mark as done")

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                Text(TimeFormat.duration(task.totalFocusSeconds) + " focused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let onStart {
                Button(action: onStart) {
                    Image(systemName: "play.circle.fill")
                        .font(.title)
                        .foregroundStyle(color)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Start focus on \(task.title)")
            }
        }
        .padding(.vertical, 2)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var color: Color = Brand.lagoon

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Brand.card, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}
