import Foundation
import OSLog
import SwiftData

/// The on-device database of one signed-in user: saved server data and the outbox of offline changes.
/// Each user gets their own file, so nothing carries over between accounts, and signing out deletes it.
@MainActor
final class LocalDatabase {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    private static let schema = Schema([CachedSnapshot.self, PendingMutation.self])
    private static let log = Logger(subsystem: "hu.dncs.Tracker", category: "LocalDatabase")

    private init(container: ModelContainer) {
        self.container = container
    }

    /// Opens the user's database, creating it on first use. A file that can't be opened (for example after a
    /// schema change) is deleted and created again: it only holds copies of server data and unsent changes.
    static func open(userId: UUID) throws -> LocalDatabase {
        let url = try fileURL(userId: userId)
        do {
            return try LocalDatabase(container: makeContainer(url: url))
        } catch {
            log.error("Recreating the local database: \(error.localizedDescription)")
            deleteFiles(at: url)
            return try LocalDatabase(container: makeContainer(url: url))
        }
    }

    /// A database that lives only in memory, for previews and tests.
    static func inMemory() throws -> LocalDatabase {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return LocalDatabase(container: try ModelContainer(for: schema, configurations: configuration))
    }

    /// Deletes the user's database from the device.
    static func delete(userId: UUID) {
        guard let url = try? fileURL(userId: userId) else { return }
        deleteFiles(at: url)
    }

    func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            Self.log.error("Saving the local database failed: \(error.localizedDescription)")
        }
    }

    private static func makeContainer(url: URL) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, url: url)
        return try ModelContainer(for: schema, configurations: configuration)
    }

    private static func fileURL(userId: UUID) throws -> URL {
        let folder = try FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "Offline", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "\(userId.uuidString.lowercased()).store")
    }

    /// SQLite keeps a write-ahead log next to the store; all of it goes.
    private static func deleteFiles(at url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
        }
    }
}
