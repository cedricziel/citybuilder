import CityCore
import Foundation

/// Abstraction over CloudKit so tests use a fast in-memory fake while
/// production talks to the real CKContainer. Per design D13, real CloudKit
/// tests are gated behind CITYBUILDER_CLOUDKIT_TESTS=1.
public protocol CloudKitClient: Sendable {
    /// Saves `body` as the record of `gameID`, with `label` in place of the
    /// record's, which a nil one keeps. Throws `SyncError.recordChanged`, and
    /// saves nothing, when the record does not meet `expecting`.
    func upload(
        gameID: UUID, body: Data, label: TownLabel?, deviceID: String, expecting: UploadExpectation
    ) async throws -> CloudRecord
    /// Nil when there is no record, or a deletion's marker.
    func fetchLatest(gameID: UUID) async throws -> CloudRecord?
    /// Turns the record of `gameID` into a marker without a save, which the
    /// next upload clears. Throws like `upload`.
    func markDeleted(gameID: UUID, deviceID: String, expecting: UploadExpectation) async throws
    /// Every record in the user's private database, markers too, sorted by game ID.
    func listGames() async throws -> [CloudRecordSummary]
    func isAccountAvailable() async -> Bool
}

public extension CloudKitClient {
    /// Saves `body` and leaves the record's label as it is.
    func upload(
        gameID: UUID, body: Data, deviceID: String, expecting: UploadExpectation = .anyRecord
    ) async throws -> CloudRecord {
        try await upload(gameID: gameID, body: body, label: nil, deviceID: deviceID, expecting: expecting)
    }
}

/// What an upload may replace.
public enum UploadExpectation: Equatable, Sendable {
    /// Any record, or none.
    case anyRecord
    /// Only a game with no record yet.
    case noRecord
    /// Only the record version with this change tag.
    case changeTag(String)

    /// Whether a record whose current change tag is `current` (nil: no
    /// record) may be replaced.
    func allows(_ current: String?) -> Bool {
        switch self {
        case .anyRecord: true
        case .noRecord: current == nil
        case let .changeTag(tag): current == tag
        }
    }
}

/// `changeTag` identifies one version of a record: it changes on every
/// save, so two records with equal tags are the same upload.
public struct CloudRecord: Equatable, Sendable {
    public let gameID: UUID
    public let body: Data
    public let modificationDate: Date
    public let currentDevice: String
    public let changeTag: String?
    public let label: TownLabel?
    /// Set on the marker a deletion leaves, which has no save.
    public let deletedAt: Date?

    public init(
        gameID: UUID, body: Data, modificationDate: Date, currentDevice: String, changeTag: String? = nil,
        label: TownLabel? = nil, deletedAt: Date? = nil
    ) {
        self.deletedAt = deletedAt
        self.gameID = gameID
        self.body = body
        self.modificationDate = modificationDate
        self.currentDevice = currentDevice
        self.changeTag = changeTag
        self.label = label
    }
}

public struct CloudRecordSummary: Equatable, Sendable {
    public let gameID: UUID
    public let modificationDate: Date
    public let currentDevice: String
    public let changeTag: String?
    /// Nil for a record saved without one.
    public let label: TownLabel?
    /// Set on the marker a deletion leaves, which has no save.
    public let deletedAt: Date?

    public init(
        gameID: UUID, modificationDate: Date, currentDevice: String, changeTag: String? = nil, label: TownLabel? = nil,
        deletedAt: Date? = nil
    ) {
        self.deletedAt = deletedAt
        self.gameID = gameID
        self.modificationDate = modificationDate
        self.currentDevice = currentDevice
        self.changeTag = changeTag
        self.label = label
    }
}

extension [CloudRecordSummary] {
    func sortedByGameID() -> [CloudRecordSummary] {
        sorted { $0.gameID.uuidString < $1.gameID.uuidString }
    }
}

public enum SyncError: Error, Equatable, Sendable {
    case notSignedIn
    case offline
    case conflict(remote: Date, local: Date)
    /// The record changed since it was listed, so the upload was refused.
    case recordChanged
    case failed(String)
}

/// In-memory fake used by unit tests.
public actor InMemoryCloudKitClient: CloudKitClient {
    public private(set) var records: [UUID: CloudRecord] = [:]
    public private(set) var accountAvailable: Bool

    public init(accountAvailable: Bool = true) {
        self.accountAvailable = accountAvailable
    }

    public func setAccountAvailable(_ available: Bool) {
        accountAvailable = available
    }

    public func upload(
        gameID: UUID,
        body: Data,
        label: TownLabel?,
        deviceID: String,
        expecting: UploadExpectation
    ) async throws -> CloudRecord {
        guard accountAvailable else { throw SyncError.notSignedIn }
        guard expecting.allows(records[gameID]?.changeTag) else { throw SyncError.recordChanged }
        let record = CloudRecord(
            gameID: gameID,
            body: body,
            modificationDate: Date(),
            currentDevice: deviceID,
            changeTag: UUID().uuidString,
            label: label ?? records[gameID]?.label
        )
        records[gameID] = record
        return record
    }

    public func fetchLatest(gameID: UUID) async throws -> CloudRecord? {
        guard accountAvailable else { throw SyncError.notSignedIn }
        return records[gameID].flatMap { $0.deletedAt == nil ? $0 : nil }
    }

    public func markDeleted(gameID: UUID, deviceID: String, expecting: UploadExpectation) async throws {
        guard accountAvailable else { throw SyncError.notSignedIn }
        guard expecting.allows(records[gameID]?.changeTag) else { throw SyncError.recordChanged }
        records[gameID] = CloudRecord(
            gameID: gameID,
            body: Data(),
            modificationDate: Date(),
            currentDevice: deviceID,
            changeTag: UUID().uuidString,
            label: records[gameID]?.label,
            deletedAt: Date()
        )
    }

    public func listGames() async throws -> [CloudRecordSummary] {
        guard accountAvailable else { throw SyncError.notSignedIn }
        return records.values
            .map {
                CloudRecordSummary(
                    gameID: $0.gameID,
                    modificationDate: $0.modificationDate,
                    currentDevice: $0.currentDevice,
                    changeTag: $0.changeTag,
                    label: $0.label,
                    deletedAt: $0.deletedAt
                )
            }
            .sortedByGameID()
    }

    public func isAccountAvailable() async -> Bool {
        accountAvailable
    }
}
