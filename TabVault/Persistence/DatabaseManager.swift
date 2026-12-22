import Foundation
import GRDB

class DatabaseManager {
    static let shared = DatabaseManager()
    let dbPool: DatabasePool

    private convenience init() {
        do {
            let fileManager = FileManager.default
            let appSupportURL = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            try self.init(directoryURL: appSupportURL.appendingPathComponent("com.usama.TabVault", isDirectory: true))
        } catch {
            // Fatal error is the standard approach here, as the app fundamentally cannot function without its local database.
            fatalError("Failed to initialize database: \(error)")
        }
    }

    init(directoryURL: URL) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        dbPool = try DatabasePool(path: directoryURL.appendingPathComponent("tabvault.sqlite").path)
        try backUpBeforeUpgrade(in: directoryURL)
        try migrator.migrate(dbPool)
    }

    /// Copies an existing vault to its own file before a schema change, so an upgrade can never cost the user their links.
    /// If the copy fails, this throws and the upgrade does not run.
    private func backUpBeforeUpgrade(in directoryURL: URL) throws {
        let applied = try dbPool.read { try migrator.appliedIdentifiers($0) }
        guard !applied.isEmpty, let next = migrator.migrations.first(where: { !applied.contains($0) }) else { return }

        let backupURL = directoryURL.appendingPathComponent("tabvault-before-\(next).sqlite")
        guard !FileManager.default.fileExists(atPath: backupURL.path) else { return }

        // Copy to a temporary name first: a file with the final name is always a complete backup.
        let partialURL = backupURL.appendingPathExtension("partial")
        try? FileManager.default.removeItem(at: partialURL)
        let backup = try DatabaseQueue(path: partialURL.path)
        try dbPool.backup(to: backup)
        try backup.close()
        try FileManager.default.moveItem(at: partialURL, to: backupURL)
    }
    
    func renameWorkspace(id: Int64, newName: String) throws {
        try dbPool.write { db in
            try db.execute(sql: "UPDATE workspace SET name = ? WHERE id = ?", arguments: [newName, id])
        }
    }

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        
        migrator.registerMigration("v1") { db in
            try db.create(table: "workspace") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("name", .text).notNull().unique()
                t.column("createdAt", .datetime).notNull().defaults(sql: "CURRENT_TIMESTAMP")
                t.column("updatedAt", .datetime).notNull().defaults(sql: "CURRENT_TIMESTAMP")
            }
            
            try db.create(table: "tab") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("workspaceId", .integer).notNull().references("workspace", onDelete: .cascade)
                t.column("url", .text).notNull()
                t.column("title", .text).notNull().defaults(to: "")
                t.column("browser", .text).notNull().check { $0 == "safari" || $0 == "brave" || $0 == "chrome" }
                t.column("status", .text).notNull().defaults(to: "parked").check { $0 == "parked" || $0 == "resumed" }
                t.column("createdAt", .datetime).notNull().defaults(sql: "CURRENT_TIMESTAMP")
                t.column("lastVisitedAt", .datetime)
            }
            
            try db.execute(sql: "INSERT INTO workspace (name) VALUES (?)", arguments: ["Unsorted"])
        }
        
        // Only adds columns. Existing links keep all their data and their current order.
        migrator.registerMigration("v2") { db in
            try db.alter(table: "tab") { t in
                t.add(column: "sortOrder", .integer).notNull().defaults(to: 0)
                t.add(column: "isArchived", .boolean).notNull().defaults(to: false)
                t.add(column: "customTitle", .text)
            }
            try db.execute(sql: "UPDATE tab SET sortOrder = id")
        }
        
        return migrator
    }
}
