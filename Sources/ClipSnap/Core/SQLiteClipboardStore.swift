import Foundation
import OSLog
import SQLite3

@MainActor
package final class SQLiteClipboardStore {
    private static let logger = Logger(subsystem: "com.clipsnap.app", category: "history")
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private let database: OpaquePointer
    private let images: URL
    private let thumbnails: URL
    private let decoder = JSONDecoder()
    private var metadata: [Int64: ClipboardItem] = [:]
    private var dataVersion: Int64?

    static func applicationSupportDirectory() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ).appendingPathComponent("ClipSnap", isDirectory: true)
    }

    package init(directory: URL) throws {
        images = directory.appendingPathComponent("images", isDirectory: true)
        thumbnails = directory.appendingPathComponent("thumbs", isDirectory: true)
        for folder in [images, thumbnails] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        var connection: OpaquePointer?
        let path = directory.appendingPathComponent("history.sqlite").path
        let result = sqlite3_open_v2(path, &connection, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE, nil)
        guard result == SQLITE_OK, let connection else {
            let error = StoreError.database(connection.map { String(cString: sqlite3_errmsg($0)) } ?? "SQLite \(result)")
            sqlite3_close(connection)
            throw error
        }
        database = connection
        sqlite3_busy_timeout(database, 1_000)

        try transaction {
            try execute(Self.schema)
            try cleanOrphanedImages()
        }
    }

    deinit {
        sqlite3_close(database)
    }

    package func items() throws -> [ClipboardItem] {
        try transaction("BEGIN") {
            let version = try withStatement("PRAGMA main.data_version") { statement in
                _ = try step(statement)
                return sqlite3_column_int64(statement, 0)
            }
            // SQLite changes this value only when another connection commits.
            if version != dataVersion {
                metadata.removeAll(keepingCapacity: true)
                dataVersion = version
            }
            let cold = metadata.isEmpty
            return try withStatement("""
                SELECT rowid, created_at, pinned\(cold ? ", metadata" : "") FROM history
                ORDER BY pinned DESC, created_at DESC, rowid DESC
                """) { statement in
                var items: [ClipboardItem] = []
                items.reserveCapacity(metadata.count + 1)
                while try step(statement) == SQLITE_ROW {
                    let row = sqlite3_column_int64(statement, 0)
                    var item: ClipboardItem
                    if let cached = metadata[row] {
                        item = cached
                    } else if cold {
                        item = try decodeItem(statement, column: 3)
                        metadata[row] = item
                    } else {
                        item = try withStatement("SELECT metadata FROM history WHERE rowid = ?", [.integer(row)]) {
                            _ = try step($0)
                            return try decodeItem($0, column: 0)
                        }
                        metadata[row] = item
                    }
                    item.createdAt = Date(timeIntervalSince1970: sqlite3_column_double(statement, 1))
                    item.isPinned = sqlite3_column_int(statement, 2) != 0
                    items.append(item)
                }
                return items
            }
        }
    }

    private func decodeItem(_ statement: OpaquePointer, column: Int32) throws -> ClipboardItem {
        guard let data = Self.data(statement, column: column) else {
            throw StoreError.database("Missing clipboard item metadata")
        }
        var item = try decoder.decode(ClipboardItem.self, from: data)
        if item.kind == .image {
            item.imageFilePath = imageURL(for: item.id).path
            item.thumbnailFilePath = thumbnailURL(for: item.id).path
        }
        return item
    }

    @discardableResult
    func insert(
        _ item: ClipboardItem,
        image: ClipboardImage? = nil,
        rtf: Data? = nil,
        html: Data? = nil,
        maxCount: Int,
        deduplicate: Bool = true
    ) throws -> UUID {
        guard (item.kind == .image) == (image != nil) else { throw StoreError.invalidImage }

        var wroteImage = false
        let id: UUID
        let removed: [UUID]
        do {
            (id, removed) = try transaction {
                var storedID = item.id
                let date = Value.real(item.createdAt.timeIntervalSince1970)
                if deduplicate, let existingID = try promote(hash: item.contentHash, at: item.createdAt) {
                    storedID = existingID
                } else {
                    var metadata = item
                    metadata.imageFilePath = nil
                    metadata.thumbnailFilePath = nil
                    let searchable = ([item.textContent, item.sourceAppName, item.sourceAppBundleID, item.resolutionLabel]
                        .compactMap { $0 } + (item.filePaths ?? [])).joined(separator: "\n")
                    try run("""
                        INSERT INTO history (id, kind, content_hash, created_at, pinned, metadata, search_text, rtf, html)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """, [
                            .text(item.id.uuidString), .text(item.kind.rawValue), .text(item.contentHash), date,
                            .integer(item.isPinned ? 1 : 0), .blob(try JSONEncoder().encode(metadata)),
                            .text(searchable), rtf.map(Value.blob) ?? .null, html.map(Value.blob) ?? .null
                        ])
                    if let image {
                        wroteImage = true
                        try image.png.write(to: imageURL(for: item.id), options: .atomic)
                        try image.thumbnail.write(to: thumbnailURL(for: item.id), options: .atomic)
                    }
                }
                return (storedID, try trimRows(maxCount: maxCount))
            }
        } catch {
            if wroteImage { removeImageFiles(for: [item.id]) }
            throw error
        }
        removeImageFiles(for: removed)
        return id
    }

    func richText(for id: UUID) throws -> (rtf: Data?, html: Data?) {
        try withStatement("SELECT rtf, html FROM history WHERE id = ?", [.text(id.uuidString)]) { statement in
            guard try step(statement) == SQLITE_ROW else { return (nil, nil) }
            return (Self.data(statement, column: 0), Self.data(statement, column: 1))
        }
    }

    func togglePin(id: UUID, maxCount: Int) throws {
        let removed = try transaction {
            try run("UPDATE history SET pinned = 1 - pinned WHERE id = ?", [.text(id.uuidString)])
            return try trimRows(maxCount: maxCount)
        }
        removeImageFiles(for: removed)
    }

    func delete(id: UUID) throws {
        removeImageFiles(for: try deleteRows(matching: "id = ?", [.text(id.uuidString)]))
    }

    func clearUnpinned() throws {
        removeImageFiles(for: try deleteRows(matching: "pinned = 0"))
    }

    func trim(maxCount: Int) throws {
        removeImageFiles(for: try trimRows(maxCount: maxCount))
    }

    func imageURL(for id: UUID) -> URL {
        images.appendingPathComponent(id.uuidString).appendingPathExtension("png")
    }

    func thumbnailURL(for id: UUID) -> URL {
        thumbnails.appendingPathComponent(id.uuidString).appendingPathExtension("jpg")
    }

    private func trimRows(maxCount: Int) throws -> [UUID] {
        // The retention limit applies to unpinned history.
        try deleteRows(matching: """
            rowid IN (
                SELECT rowid FROM history WHERE pinned = 0
                ORDER BY created_at ASC, rowid ASC
                LIMIT MAX(0, (SELECT COUNT(*) FROM history WHERE pinned = 0) - ?)
            )
            """, [.integer(Int64(max(0, maxCount)))])
    }

    private func deleteRows(matching condition: String, _ values: [Value] = []) throws -> [UUID] {
        try withStatement("DELETE FROM history WHERE \(condition) RETURNING rowid, id, kind", values) { statement in
            var images: [UUID] = []
            while try step(statement) == SQLITE_ROW {
                metadata.removeValue(forKey: sqlite3_column_int64(statement, 0))
                if Self.string(statement, column: 2) == ClipboardContentKind.image.rawValue,
                   let id = Self.string(statement, column: 1).flatMap(UUID.init(uuidString:)) {
                    images.append(id)
                }
            }
            return images
        }
    }

    @discardableResult
    func promote(hash: String, at date: Date) throws -> UUID? {
        try withStatement("""
            UPDATE history SET created_at = MAX(created_at, ?)
            WHERE rowid = (
                SELECT rowid FROM history WHERE content_hash = ?
                ORDER BY created_at DESC, rowid DESC LIMIT 1
            )
            RETURNING id
            """, [.real(date.timeIntervalSince1970), .text(hash)]) { statement in
            guard try step(statement) == SQLITE_ROW else { return nil }
            let id = Self.string(statement, column: 0).flatMap(UUID.init(uuidString:))
            _ = try step(statement)
            return id
        }
    }

    private func cleanOrphanedImages() throws {
        let retained = try withStatement("SELECT id FROM history WHERE kind = 'image'") { statement in
            var ids = Set<String>()
            while try step(statement) == SQLITE_ROW {
                if let id = Self.string(statement, column: 0) { ids.insert(id) }
            }
            return ids
        }
        // Recover files left between a database commit and file removal, or a crash during import.
        for (folder, fileExtension) in [(images, "png"), (thumbnails, "jpg")] {
            for url in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
                let name = url.deletingPathExtension().lastPathComponent
                if url.pathExtension == fileExtension, UUID(uuidString: name) != nil, !retained.contains(name) {
                    removeFile(at: url)
                }
            }
        }
    }

    private func removeImageFiles(for ids: [UUID]) {
        for id in ids {
            removeFile(at: imageURL(for: id))
            removeFile(at: thumbnailURL(for: id))
        }
    }

    private func removeFile(at url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
        } catch {
            Self.logger.error("Image cleanup failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    private func transaction<T>(_ begin: String = "BEGIN IMMEDIATE", _ operation: () throws -> T) throws -> T {
        try execute(begin)
        do {
            let value = try operation()
            try execute("COMMIT")
            return value
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK else { throw databaseError() }
    }

    private func run(_ sql: String, _ values: [Value]) throws {
        try withStatement(sql, values) { statement in
            _ = try step(statement)
        }
    }

    private func withStatement<T>(
        _ sql: String,
        _ values: [Value] = [],
        _ operation: (OpaquePointer) throws -> T
    ) throws -> T {
        var prepared: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &prepared, nil) == SQLITE_OK,
              let statement = prepared else { throw databaseError() }
        defer { sqlite3_finalize(statement) }

        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            let result: Int32
            switch value {
            case .text(let text):
                result = text.utf8CString.withUnsafeBufferPointer {
                    sqlite3_bind_text64(statement, index, $0.baseAddress, UInt64($0.count - 1), Self.transient, UInt8(SQLITE_UTF8))
                }
            case .blob(let data):
                if data.isEmpty {
                    result = sqlite3_bind_zeroblob(statement, index, 0)
                } else {
                    result = data.withUnsafeBytes {
                        sqlite3_bind_blob64(statement, index, $0.baseAddress, UInt64($0.count), Self.transient)
                    }
                }
            case .real(let number):
                result = sqlite3_bind_double(statement, index, number)
            case .integer(let number):
                result = sqlite3_bind_int64(statement, index, number)
            case .null:
                result = sqlite3_bind_null(statement, index)
            }
            guard result == SQLITE_OK else { throw databaseError() }
        }
        return try operation(statement)
    }

    private func step(_ statement: OpaquePointer) throws -> Int32 {
        let result = sqlite3_step(statement)
        guard result == SQLITE_ROW || result == SQLITE_DONE else { throw databaseError() }
        return result
    }

    private func databaseError() -> StoreError {
        .database(String(cString: sqlite3_errmsg(database)))
    }

    private static func string(_ statement: OpaquePointer, column: Int32) -> String? {
        sqlite3_column_text(statement, column).map {
            String(decoding: UnsafeBufferPointer(start: $0, count: Int(sqlite3_column_bytes(statement, column))), as: UTF8.self)
        }
    }

    private static func data(_ statement: OpaquePointer, column: Int32) -> Data? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        guard let bytes = sqlite3_column_blob(statement, column) else { return Data() }
        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
    }

    private enum Value {
        case text(String)
        case blob(Data)
        case real(Double)
        case integer(Int64)
        case null
    }

    private enum StoreError: LocalizedError {
        case database(String)
        case invalidImage

        var errorDescription: String? {
            switch self {
            case .database(let message): return "剪贴板历史数据库错误（\(message)）"
            case .invalidImage: return "图片数据与历史记录类型不匹配"
            }
        }
    }

    private static let schema = """
        CREATE TABLE IF NOT EXISTS history (
            id TEXT NOT NULL UNIQUE,
            kind TEXT NOT NULL,
            content_hash TEXT NOT NULL,
            created_at REAL NOT NULL,
            pinned INTEGER NOT NULL CHECK (pinned IN (0, 1)),
            metadata BLOB NOT NULL,
            search_text TEXT NOT NULL,
            rtf BLOB,
            html BLOB
        );
        CREATE INDEX IF NOT EXISTS history_date ON history(pinned DESC, created_at DESC);
        CREATE INDEX IF NOT EXISTS history_hash ON history(content_hash, created_at DESC);
        CREATE VIRTUAL TABLE IF NOT EXISTS history_search USING fts5(search_text, content='history', content_rowid='rowid');
        CREATE TRIGGER IF NOT EXISTS history_search_insert AFTER INSERT ON history BEGIN
            INSERT INTO history_search(rowid, search_text) VALUES (new.rowid, new.search_text);
        END;
        CREATE TRIGGER IF NOT EXISTS history_search_delete AFTER DELETE ON history BEGIN
            INSERT INTO history_search(history_search, rowid, search_text)
            VALUES ('delete', old.rowid, old.search_text);
        END;
        """
}
