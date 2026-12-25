import CloudKit
import Foundation
import Testing
@testable import CityPersistence

@Test(
    "account errors map to not signed in",
    arguments: [CKError.Code.notAuthenticated, .accountTemporarilyUnavailable]
)
func accountErrorsMapToNotSignedIn(code: CKError.Code) {
    #expect(CloudKitDatabaseClient.syncError(from: CKError(code)) == .notSignedIn)
}

@Test(
    "network and service errors map to offline",
    arguments: [CKError.Code.networkUnavailable, .networkFailure, .serviceUnavailable]
)
func networkErrorsMapToOffline(code: CKError.Code) {
    #expect(CloudKitDatabaseClient.syncError(from: CKError(code)) == .offline)
}

@Test("other CloudKit errors map to failed with their description")
func otherErrorsMapToFailed() {
    let error = CKError(.quotaExceeded)
    #expect(CloudKitDatabaseClient.syncError(from: error) == .failed(error.localizedDescription))
}

@Test("sync errors pass through unchanged")
func syncErrorsPassThrough() {
    #expect(CloudKitDatabaseClient.syncError(from: SyncError.offline) == .offline)
}

@Test("upload record is keyed by game ID and carries asset and device")
func uploadRecordIsKeyedByGameID() throws {
    let gameID = UUID()
    let bodyURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let record = CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: gameID))
    CloudKitDatabaseClient.setFields(on: record, gameID: gameID, bodyURL: bodyURL, label: nil, deviceID: "iPad")

    #expect(record.recordType == "CitySave")
    #expect(record.recordID.recordName == gameID.uuidString)
    #expect(record.recordID.zoneID == CKRecordZone.default().zoneID)
    #expect(record["gameID"] as? String == gameID.uuidString)
    #expect(record["currentDevice"] as? String == "iPad")
    let asset = try #require(record["body"] as? CKAsset)
    #expect(asset.fileURL == bodyURL)
}

private func labelled(_ label: TownLabel?) throws -> CKRecord {
    let gameID = UUID()
    let record = CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: gameID))
    CloudKitDatabaseClient.setFields(
        on: record, gameID: gameID, bodyURL: URL(fileURLWithPath: "/tmp/body"), label: label, deviceID: "Apple TV"
    )
    return record
}

@Test("a town's label is stored in its own fields and read back", arguments: [
    TownLabel(defaultName: "Saltmere"),
    TownLabel(name: "Eastwick", renamedAt: Date(timeIntervalSinceReferenceDate: 800_000_000), defaultName: "Saltmere"),
    TownLabel(renamedAt: Date(timeIntervalSinceReferenceDate: 800_000_000), defaultName: "A", origin: .scenario("coastal")),
    TownLabel(defaultName: "A", origin: .chapter("c1:2"))
])
func labelRoundTrips(label: TownLabel) throws {
    #expect(try CloudKitDatabaseClient.label(of: labelled(label)) == label)
}

@Test("a name taken away is stored as empty, so the old one can't stay")
func clearedNameIsStored() throws {
    let record = try labelled(TownLabel(defaultName: "Saltmere"))
    #expect(record["name"] as? String == "")
}

@Test("a record saved without a label has none")
func recordWithoutLabel() throws {
    #expect(try CloudKitDatabaseClient.label(of: labelled(nil)) == nil)
}

@Test("a deletion's marker drops the save, and the next upload clears the marker")
func deletionMarkerFields() {
    let gameID = UUID()
    let record = CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: gameID))

    CloudKitDatabaseClient.setDeletion(on: record, gameID: gameID, deviceID: "Apple TV", at: Date())
    #expect(CloudKitDatabaseClient.deletedAt(of: record) != nil)
    // Listed among the changes, so the server drops the field.
    #expect(record.changedKeys().contains("body"))

    CloudKitDatabaseClient.setFields(
        on: record, gameID: gameID, bodyURL: URL(fileURLWithPath: "/tmp/body"), label: nil, deviceID: "Apple TV"
    )
    // A value rather than a removed field, so the server has something to apply.
    #expect(record["deletedAt"] as? Date == Date(timeIntervalSince1970: 0))
    #expect(CloudKitDatabaseClient.deletedAt(of: record) == nil)
}

@Test("record without a modification date is rejected")
func recordWithoutModificationDateIsRejected() {
    let gameID = UUID()
    let record = CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: gameID))
    record["gameID"] = gameID.uuidString
    record["currentDevice"] = "Mac"
    #expect(throws: SyncError.failed("CitySave record \(gameID.uuidString) has no modification date")) {
        _ = try CloudKitDatabaseClient.summary(from: record)
    }
}

@Test("record with a malformed game ID is rejected")
func recordWithMalformedGameIDIsRejected() {
    let record = CKRecord(recordType: "CitySave")
    record["gameID"] = "not-a-uuid"
    record["currentDevice"] = "Mac"
    #expect(throws: SyncError.self) {
        _ = try CloudKitDatabaseClient.summary(from: record)
    }
}

@Test("record whose gameID differs from its record name is rejected")
func recordWithMismatchedGameIDIsRejected() {
    let recordID = CloudKitDatabaseClient.recordID(for: UUID())
    let otherGameID = UUID().uuidString
    let record = CKRecord(recordType: "CitySave", recordID: recordID)
    record["gameID"] = otherGameID
    record["currentDevice"] = "Mac"
    #expect(throws: SyncError.failed("CitySave record \(recordID.recordName) has gameID \(otherGameID)")) {
        _ = try CloudKitDatabaseClient.summary(from: record)
    }
}

private func stubSummary(_ record: CKRecord) throws -> CloudRecordSummary {
    guard let gameID = UUID(uuidString: record.recordID.recordName) else {
        throw SyncError.failed("broken")
    }
    return CloudRecordSummary(gameID: gameID, modificationDate: Date(timeIntervalSince1970: 1000), currentDevice: "Mac")
}

@Test("listing skips invalid records and sorts the rest by game ID")
func listingSkipsInvalidRecordsAndSorts() throws {
    let first = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
    let second = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
    let results: [Result<CKRecord, Error>] = [
        .success(CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: second))),
        .success(CKRecord(recordType: "CitySave", recordID: CKRecord.ID(recordName: "broken"))),
        .success(CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: first)))
    ]

    let summaries = try CloudKitDatabaseClient.summaries(from: results, summarize: stubSummary)

    #expect(summaries.map(\.gameID) == [first, second])
}

@Test("listing fails when CloudKit cannot fetch a record")
func listingFailsWhenARecordCannotBeFetched() {
    let results: [Result<CKRecord, Error>] = [
        .success(CKRecord(recordType: "CitySave", recordID: CloudKitDatabaseClient.recordID(for: UUID()))),
        .failure(CKError(.networkFailure))
    ]
    #expect(throws: CKError.self) {
        _ = try CloudKitDatabaseClient.summaries(from: results, summarize: stubSummary)
    }
}

@Test("a changed server record maps to recordChanged")
func changedServerRecordMapsToRecordChanged() {
    #expect(CloudKitDatabaseClient.syncError(from: CKError(.serverRecordChanged)) == .recordChanged)
}
