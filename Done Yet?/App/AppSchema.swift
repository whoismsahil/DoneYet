import Foundation
import OSLog
import SwiftData

/// The single SwiftData store shared by the app and the widget extension through the App Group.
enum AppSchema {
    nonisolated static let modelContainer: ModelContainer = makeContainer()

    private nonisolated static let logger = Logger(subsystem: "DoneYet", category: "Persistence")

    private nonisolated static func makeContainer() -> ModelContainer {
        let schema = Schema([Reminder.self, CompletionRecord.self, ReminderGroup.self])

        guard let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroupConstants.identifier
        ) else {
            // Without the App Group the widget can't share data. This is a configuration error.
            logger.fault("App Group \(AppGroupConstants.identifier) is unavailable; using a local store.")
            return openOrFail(schema: schema, configuration: ModelConfiguration(schema: schema))
        }

        let storeURL = groupURL.appendingPathComponent(AppGroupConstants.swiftDataStoreName)
        let configuration = ModelConfiguration(schema: schema, url: storeURL)

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // Never delete the user's data: move the unreadable store aside and start fresh.
            logger.error("Could not open store, moving it aside: \(error.localizedDescription)")
            moveStoreAside(at: storeURL)
            return openOrFail(schema: schema, configuration: configuration)
        }
    }

    private nonisolated static func openOrFail(schema: Schema, configuration: ModelConfiguration) -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    private nonisolated static func moveStoreAside(at storeURL: URL) {
        let fileManager = FileManager.default
        let suffix = "unreadable-\(Int(Date().timeIntervalSince1970))"
        for path in [storeURL.path, storeURL.path + "-shm", storeURL.path + "-wal"] where fileManager.fileExists(atPath: path) {
            try? fileManager.moveItem(atPath: path, toPath: "\(path).\(suffix)")
        }
    }
}
