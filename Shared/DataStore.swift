import Foundation
import os
import SwiftData

/// Where the SwiftData store lives. It's in the App Group so the widget extension and App Intents can read it.
/// Demo data goes in its own file, so `-demo` never touches real data.
enum DataStore {
    static let schema = Schema([Project.self, FocusTask.self, FocusSession.self])

    private static let demoFlagKey = "demoModeActive"
    private static let logger = Logger(subsystem: "com.nomad.focustimer", category: "DataStore")

    /// Set by the app at every launch: true only when launched with `-demo`.
    /// The widget extension reads it so it shows the same store as the app.
    static var isDemoActive: Bool {
        AppGroup.defaults.bool(forKey: demoFlagKey)
    }

    static func setDemoActive(_ active: Bool) {
        AppGroup.defaults.set(active, forKey: demoFlagKey)
    }

    static func storeURL(demo: Bool) -> URL {
        let base = AppGroup.containerURL ?? URL.applicationSupportDirectory
        return base.appending(path: demo ? "DeepDemo.store" : "Deep.store")
    }

    static func makeContainer(demo: Bool, inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else {
            configuration = ModelConfiguration(schema: schema, url: storeURL(demo: demo), cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: configuration)
    }

    /// Deletes the demo store so every `-demo` launch starts from the same sample data.
    static func deleteDemoStore() {
        let url = storeURL(demo: true)
        for suffix in ["", "-shm", "-wal"] {
            let file = URL(fileURLWithPath: url.path() + suffix)
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// One container per process. The app sets it at launch. Intents running in the
    /// widget extension open it on first use.
    @MainActor private static var cached: ModelContainer?

    @MainActor static func setShared(_ container: ModelContainer) {
        cached = container
    }

    @MainActor static func shared() throws -> ModelContainer {
        if let cached { return cached }
        let container = try makeContainer(demo: isDemoActive)
        cached = container
        return container
    }

    /// Opens the store, falling back to an in-memory one if it can't be opened.
    /// The user then keeps a working app for this launch, and the error is logged.
    static func makeContainerOrFallback(demo: Bool) -> ModelContainer {
        do {
            return try makeContainer(demo: demo)
        } catch {
            logger.fault("Could not open store, using memory only: \(error.localizedDescription, privacy: .public)")
        }
        do {
            return try makeContainer(demo: demo, inMemory: true)
        } catch {
            fatalError("SwiftData could not create even an in-memory store: \(error)")
        }
    }
}
