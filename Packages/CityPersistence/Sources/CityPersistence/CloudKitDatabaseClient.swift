import CloudKit
import Foundation
import os

/// `CloudKitClient` backed by the private database of the app's iCloud
/// container. Schema: `Packages/CityPersistence/CloudKitSchema.md`.
public struct CloudKitDatabaseClient: CloudKitClient {
    public static let containerIdentifier = "iCloud.com.cedricziel.citybuilder"

    enum Field {
        static let recordType = "CitySave"
        static let gameID = "gameID"
        static let body = "body"
        static let currentDevice = "currentDevice"
        static let name = "name"
        static let renamedAt = "renamedAt"
        static let defaultName = "defaultName"
        static let origin = "origin"
        static let deletedAt = "deletedAt"
        /// What a listing reads of a record: everything but its save.
        static let listed = [gameID, currentDevice, name, renamedAt, defaultName, origin, deletedAt]
    }

    /// The `deletedAt` of a town that isn't deleted. A save writes it over a
    /// marker's date: removing the field would rest on the server dropping one
    /// the save never fetched.
    static let notDeleted = Date(timeIntervalSince1970: 0)

    private static let logger = Logger(subsystem: "com.cedricziel.citybuilder", category: "CloudKit")

    private let container: CKContainer

    public init(container: CKContainer = CKContainer(identifier: containerIdentifier)) {
        self.container = container
    }

    private var database: CKDatabase {
        container.privateCloudDatabase
    }

    public func upload(
        gameID: UUID,
        body: Data,
        label: TownLabel?,
        deviceID: String,
        expecting: UploadExpectation
    ) async throws -> CloudRecord {
        let bodyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("CitySave-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: bodyURL) }

        do {
            try body.write(to: bodyURL)
            let record = try await recordToSave(gameID: gameID, expecting: expecting)
            Self.setFields(on: record, gameID: gameID, bodyURL: bodyURL, label: label, deviceID: deviceID)
            let summary = try await save(record, expecting: expecting)
            return CloudRecord(
                gameID: summary.gameID,
                body: body,
                modificationDate: summary.modificationDate,
                currentDevice: summary.currentDevice,
                changeTag: summary.changeTag,
                label: summary.label,
                deletedAt: summary.deletedAt
            )
        } catch {
            throw Self.syncError(from: error)
        }
    }

    private func save(_ record: CKRecord, expecting: UploadExpectation) async throws -> CloudRecordSummary {
        // With an expectation, the server refuses the save if the record
        // changed since it was read (serverRecordChanged).
        let (saveResults, _) = try await database.modifyRecords(
            saving: [record],
            deleting: [],
            savePolicy: expecting == .anyRecord ? .allKeys : .ifServerRecordUnchanged
        )
        guard let result = saveResults[record.recordID] else {
            throw SyncError.failed("CloudKit returned no result for \(record.recordID.recordName)")
        }
        return try Self.summary(from: result.get())
    }

    public func markDeleted(gameID: UUID, deviceID: String, expecting: UploadExpectation) async throws {
        do {
            let record = try await recordToSave(gameID: gameID, expecting: expecting)
            Self.setDeletion(on: record, gameID: gameID, deviceID: deviceID, at: Date())
            _ = try await save(record, expecting: expecting)
        } catch {
            throw Self.syncError(from: error)
        }
    }

    /// The record an upload saves into. For `.changeTag`, that is the
    /// server's record, fetched without its fields, so the save carries the
    /// change tag the server checks.
    private func recordToSave(gameID: UUID, expecting: UploadExpectation) async throws -> CKRecord {
        let recordID = Self.recordID(for: gameID)
        guard case let .changeTag(tag) = expecting else {
            return CKRecord(recordType: Field.recordType, recordID: recordID)
        }
        let fetched = try await database.records(for: [recordID], desiredKeys: [])
        switch fetched[recordID] {
        case let .success(server)? where server.recordChangeTag == tag:
            return server
        case let .failure(error)? where (error as? CKError)?.code != .unknownItem:
            throw error
        default:
            // Changed, or deleted, since it was listed.
            throw SyncError.recordChanged
        }
    }

    public func fetchLatest(gameID: UUID) async throws -> CloudRecord? {
        do {
            let record = try await database.record(for: Self.recordID(for: gameID))
            guard Self.deletedAt(of: record) == nil else { return nil }
            return try Self.cloudRecord(from: record)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        } catch {
            throw Self.syncError(from: error)
        }
    }

    public func listGames() async throws -> [CloudRecordSummary] {
        let desiredKeys = Field.listed
        let query = CKQuery(recordType: Field.recordType, predicate: NSPredicate(value: true))
        do {
            var results: [Result<CKRecord, Error>] = []
            var page = try await database.records(matching: query, desiredKeys: desiredKeys)
            while true {
                results += page.matchResults.map(\.1)
                guard let cursor = page.queryCursor else { break }
                page = try await database.records(continuingMatchFrom: cursor, desiredKeys: desiredKeys)
            }
            return try Self.summaries(from: results)
        } catch let error as CKError where error.code == .unknownItem {
            // CloudKit has no CitySave record type until the first upload creates it.
            return []
        } catch {
            throw Self.syncError(from: error)
        }
    }

    public func isAccountAvailable() async -> Bool {
        await (try? container.accountStatus()) == .available
    }

    func delete(gameID: UUID) async throws {
        do {
            _ = try await database.deleteRecord(withID: Self.recordID(for: gameID))
        } catch let error as CKError where error.code == .unknownItem {
            return
        } catch {
            throw Self.syncError(from: error)
        }
    }

    static func recordID(for gameID: UUID) -> CKRecord.ID {
        CKRecord.ID(recordName: gameID.uuidString, zoneID: CKRecordZone.default().zoneID)
    }

    static func setFields(on record: CKRecord, gameID: UUID, bodyURL: URL, label: TownLabel?, deviceID: String) {
        record[Field.gameID] = gameID.uuidString
        record[Field.body] = CKAsset(fileURL: bodyURL)
        record[Field.currentDevice] = deviceID
        // A save brings a deleted town back.
        record[Field.deletedAt] = notDeleted
        guard let label else { return }
        // Empty rather than removed: a save into a record fetched without its
        // fields must still take the name away.
        record[Field.name] = label.name ?? ""
        record[Field.renamedAt] = label.renamedAt
        record[Field.defaultName] = label.defaultName
        record[Field.origin] = originValue(label.origin)
    }

    static func deletedAt(of record: CKRecord) -> Date? {
        (record[Field.deletedAt] as? Date).flatMap { $0 > notDeleted ? $0 : nil }
    }

    static func setDeletion(on record: CKRecord, gameID: UUID, deviceID: String, at date: Date) {
        record[Field.gameID] = gameID.uuidString
        record[Field.body] = nil
        record[Field.currentDevice] = deviceID
        record[Field.deletedAt] = date
    }

    private static func originValue(_ origin: TownInfo.Origin) -> String {
        switch origin {
        case .freePlay: "freePlay"
        case let .scenario(id): "scenario:\(id)"
        case let .chapter(id): "chapter:\(id)"
        }
    }

    static func label(of record: CKRecord) -> TownLabel? {
        guard let defaultName = record[Field.defaultName] as? String,
              let value = record[Field.origin] as? String
        else { return nil }
        let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
        let origin: TownInfo.Origin = switch (parts.first, parts.count) {
        case ("scenario", 2): .scenario(parts[1])
        case ("chapter", 2): .chapter(parts[1])
        default: .freePlay
        }
        let name = record[Field.name] as? String
        return TownLabel(
            name: name?.isEmpty == false ? name : nil,
            renamedAt: record[Field.renamedAt] as? Date,
            defaultName: defaultName,
            origin: origin
        )
    }

    static func summary(from record: CKRecord) throws -> CloudRecordSummary {
        let name = record.recordID.recordName
        guard
            let idString = record[Field.gameID] as? String,
            let gameID = UUID(uuidString: idString)
        else {
            throw SyncError.failed("CitySave record \(name) has no valid gameID")
        }
        guard gameID.uuidString == name else {
            throw SyncError.failed("CitySave record \(name) has gameID \(idString)")
        }
        guard let currentDevice = record[Field.currentDevice] as? String else {
            throw SyncError.failed("CitySave record \(name) has no currentDevice")
        }
        guard let modificationDate = record.modificationDate else {
            throw SyncError.failed("CitySave record \(name) has no modification date")
        }
        return CloudRecordSummary(
            gameID: gameID,
            modificationDate: modificationDate,
            currentDevice: currentDevice,
            changeTag: record.recordChangeTag,
            label: label(of: record),
            deletedAt: deletedAt(of: record)
        )
    }

    static func summaries(
        from results: [Result<CKRecord, Error>],
        summarize: (CKRecord) throws -> CloudRecordSummary = summary(from:)
    ) throws -> [CloudRecordSummary] {
        try results
            .compactMap { result in
                let record = try result.get()
                do {
                    return try summarize(record)
                } catch {
                    logger.error("Skipping unreadable CitySave record: \(error.localizedDescription)")
                    return nil
                }
            }
            .sortedByGameID()
    }

    static func cloudRecord(from record: CKRecord) throws -> CloudRecord {
        let summary = try summary(from: record)
        guard
            let asset = record[Field.body] as? CKAsset,
            let fileURL = asset.fileURL
        else {
            throw SyncError.failed("CitySave record \(record.recordID.recordName) has no body")
        }
        return try CloudRecord(
            gameID: summary.gameID,
            body: Data(contentsOf: fileURL),
            modificationDate: summary.modificationDate,
            currentDevice: summary.currentDevice,
            changeTag: summary.changeTag,
            label: summary.label
        )
    }

    static func syncError(from error: Error) -> SyncError {
        if let syncError = error as? SyncError { return syncError }
        guard let ckError = error as? CKError else { return .failed(error.localizedDescription) }
        switch ckError.code {
        case .notAuthenticated, .accountTemporarilyUnavailable:
            return .notSignedIn
        case .networkUnavailable, .networkFailure, .serviceUnavailable:
            return .offline
        case .serverRecordChanged:
            return .recordChanged
        default:
            return .failed(ckError.localizedDescription)
        }
    }
}
