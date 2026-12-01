import SwiftData
import SwiftUI

struct ProjectsScreen: View {
    @Environment(SessionEngine.self) private var engine
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Project.createdAt) private var projects: [Project]
    @State private var showingNewProject = false

    var body: some View {
        NavigationStack {
            List {
                if projects.contains(where: \.isSample) {
                    SampleDataBanner()
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())
                }
                ForEach(projects) { project in
                    NavigationLink(value: project) {
                        ProjectRow(project: project)
                    }
                    .listRowBackground(Brand.card)
                }
                .onDelete(perform: delete)
            }
            .scrollContentBackground(.hidden)
            .background(Brand.background.ignoresSafeArea())
            .overlay {
                if projects.isEmpty {
                    ContentUnavailableView {
                        Label("No projects yet", systemImage: "square.stack.3d.up")
                    } description: {
                        Text("Group your tasks into projects to see where your focus goes.")
                    } actions: {
                        Button("New project") { showingNewProject = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Projects")
            .navigationDestination(for: Project.self) { project in
                ProjectDetailScreen(project: project)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New project", systemImage: "plus") { showingNewProject = true }
                }
            }
            .sheet(isPresented: $showingNewProject) {
                ProjectEditorSheet(project: nil)
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        var removedTasks = Set<UUID>()
        for index in offsets {
            let project = projects[index]
            removedTasks.formUnion(project.tasks.map(\.id))
            modelContext.delete(project)
        }
        engine.tasksDeleted(ids: removedTasks)
        engine.save()
    }
}

struct ProjectRow: View {
    let project: Project

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: project.colorHex))
                .frame(width: 6, height: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(project.name)
                    .font(.headline)
                Text(project.openTasks.count == 1 ? "1 open task" : "\(project.openTasks.count) open tasks")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(TimeFormat.duration(project.totalFocusSeconds))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color(hex: project.colorHex))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(TimeFormat.spokenDuration(project.totalFocusSeconds)) focused")
    }
}

/// Shown wherever demo data appears, so it's never mistaken for real history.
struct SampleDataBanner: View {
    var body: some View {
        Label("Sample data. Launched with -demo. Your real data is untouched.", systemImage: "flask.fill")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color(hex: "FFB547"))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "FFB547").opacity(0.12), in: .rect(cornerRadius: 12))
            .padding(.vertical, 4)
    }
}
