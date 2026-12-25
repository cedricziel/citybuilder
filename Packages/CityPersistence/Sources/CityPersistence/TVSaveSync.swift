import Foundation

/// A town changed both here and in iCloud: iCloud's copy kept the ID, and
/// this device's is the town `copy`.
public struct KeptTown: Equatable, Sendable {
    public let original: UUID
    public let copy: UUID

    public init(original: UUID, copy: UUID) {
        self.original = original
        self.copy = copy
    }
}

/// What a launch sync did: games downloaded because they had no local copy or
/// an unchanged one, and games kept twice that the player hasn't seen.
public struct TVLaunchSyncResult: Equatable, Sendable {
    public var restored: [UUID] = []
    public var keptTwice: [KeptTown] = []
}

/// Keeps Apple TV saves in iCloud. Apple TV saves live in Caches, which
/// the system may purge, so every save is uploaded as soon as it is
/// written. Uploads that fail stay on a pending list in `UserDefaults`
/// and are retried at the next save, at launch and when the app becomes
/// active. At launch, games that exist only in iCloud are downloaded and
/// games that exist only on this device are uploaded.
///
/// Apple TVs on an account can write the same game (the legacy slot, or one
/// restored from iCloud), so each copy is compared with its state at the last
/// sync: the local save by its digest, the record by its change tag. When
/// both changed, neither replaces the other: iCloud's copy keeps the ID and
/// this device's becomes a second town. That happens at launch, and at once
/// for the town being played; an upload that meets any other such game leaves
/// it pending until the next launch. A town's label (its name and origin) syncs
/// beside its save, and the later rename wins. A deletion syncs as a marker on
/// the record. Sync passes run one at a time, in call order, and every CloudKit
/// call gives up after `callTimeout`.
/// Spec: `icloud-sync` / Apple TV keeps saves in iCloud.
public actor TVSaveSync {
    let store: SaveStore
    private let client: CloudKitClient
    let deviceID: String
    let defaults: UserDefaults
    private let callTimeout: Duration
    let clock: any AutosaveClock
    /// When each town last uploaded, this run of the app.
    var uploadedAt: [UUID: Date] = [:]
    /// Towns saved at a moment that can't wait for the autosave interval.
    var urgent: Set<UUID> = []
    private var lastPass: Task<Void, Never>?
    private var hasLaunched = false
    private var moveTownInPlay: (@MainActor @Sendable (UUID) -> UUID?)?
    /// The iCloud copy each pending conflict was found against.
    private var conflictVersions: [UUID: CloudRecordSummary] = [:]

    /// `defaultsSuite` names the `UserDefaults` suite that holds the
    /// pending list; nil uses the standard defaults.
    public init(
        store: SaveStore,
        client: CloudKitClient,
        deviceID: String,
        defaultsSuite: String? = nil,
        callTimeout: Duration = .seconds(30),
        clock: any AutosaveClock = SystemAutosaveClock()
    ) {
        self.store = store
        self.client = client
        self.deviceID = deviceID
        self.callTimeout = callTimeout
        self.clock = clock
        defaults = defaultsSuite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    /// Uploads every pending save whose iCloud copy hasn't changed. Saves in
    /// conflict stay pending, as do uploads that fail.
    /// Does nothing before `launch()`, which uploads them itself.
    public func retryPendingUploads() async {
        guard hasLaunched else { return }
        await serialized { await $0.uploadPass() }
    }

    /// Run at launch, before the title screen lists saves. Returns once
    /// iCloud is listed and missing saves are downloaded; uploads run
    /// after it returns.
    public func launch() async -> TVLaunchSyncResult {
        hasLaunched = true
        let result = await serialized { await $0.launchPass() }
        enqueue { await $0.uploadPass() }
        return result
    }

    /// `move` takes the game being played off a town that another device
    /// changed: it carries on in a copy of the save, whose ID it returns, and
    /// writes the town no more. Nil when that town isn't being played.
    public func onConflictInPlay(_ move: @escaping @MainActor @Sendable (UUID) -> UUID?) {
        moveTownInPlay = move
    }

    public func isAccountAvailable() async -> Bool {
        await client.isAccountAvailable()
    }

    /// Returns once every pass started so far has finished.
    func settle() async {
        await serialized { _ in }
    }

    /// Starts `work` after every pass that was started before it.
    @discardableResult
    private func enqueue<T: Sendable>(
        _ work: @escaping @Sendable (isolated TVSaveSync) async -> T
    ) -> Task<T, Never> {
        let previous = lastPass
        let pass = Task {
            await previous?.value
            return await work(self)
        }
        lastPass = Task { _ = await pass.value }
        return pass
    }

    func serialized<T: Sendable>(_ work: @escaping @Sendable (isolated TVSaveSync) async -> T) async -> T {
        await enqueue(work).value
    }

    /// What has to happen for a game, going by which copy changed since the
    /// last sync. A copy this device has no record of counts as changed.
    private enum Step {
        case nothing
        case upload
        case download
        case bothChanged
        /// Deleted elsewhere, and nothing here is newer.
        case delete
    }

    private func step(gameID: UUID, local: String?, remote: CloudRecordSummary?) -> Step {
        guard let remote else { return local == nil ? .nothing : .upload }
        if remote.deletedAt != nil {
            guard let local else { return .nothing }
            // Play the deleting device never saw goes up and clears the marker.
            return local == syncedDigests[gameID.uuidString] ? .delete : .upload
        }
        guard let local else { return .download }
        let localChanged = local != syncedDigests[gameID.uuidString]
        if isLastSynced(remote) {
            return localChanged ? .upload : .nothing
        }
        return localChanged ? .bothChanged : .download
    }

    private func launchPass() async -> TVLaunchSyncResult {
        guard let remote = try? await remoteRecords() else { return TVLaunchSyncResult() }
        let local = ((try? store.listSaves()) ?? []).map(\.gameID)
        var result = TVLaunchSyncResult()
        var newerLocal: [UUID] = []
        for gameID in Set(remote.keys).union(local).union(pendingDeletions).sorted() {
            if await settleDeletion(gameID: gameID, remote: remote[gameID]) { continue }
            let needsUpload = await settleAtLaunch(gameID: gameID, remote: remote[gameID], into: &result)
            if needsUpload { newerLocal.append(gameID) }
        }
        addPendingUploads(newerLocal)
        result.keptTwice = keptTownsToShow()
        return result
    }

    /// Takes the record's label into this device's town. True when the town
    /// then says something the record doesn't, so it needs an upload.
    private func takeLabel(of gameID: UUID, from record: CloudRecordSummary?) -> Bool {
        guard let record, store.exists(gameID: gameID) else { return false }
        let label = store.takeLabel(record.label, gameID: gameID)
        return label != nil && label != record.label
    }

    /// Brings this device's save of one game up to iCloud's. True when the
    /// game then has something for iCloud.
    private func settleAtLaunch(
        gameID: UUID, remote: CloudRecordSummary?, into result: inout TVLaunchSyncResult
    ) async -> Bool {
        let digest = store.digest(gameID: gameID)
        var needsUpload = false
        switch step(gameID: gameID, local: digest, remote: remote) {
        case .download:
            if await restore(gameID: gameID, replacing: digest) {
                result.restored.append(gameID)
            }
        case .bothChanged:
            switch await keepBoth(gameID: gameID) {
            case let .twice(copy): noteKeptTwice(KeptTown(original: gameID, copy: copy))
            case .replaced: result.restored.append(gameID)
            case .alike: break
            case .onlyOurs: needsUpload = true
            case .later:
                conflictVersions[gameID] = remote
                return false
            }
        case .upload:
            needsUpload = true
        case .nothing:
            break
        case .delete:
            // Sync deleted it, so sync may download it again.
            try? store.delete(gameID: gameID)
            store.revive(gameID: gameID)
            return false
        }
        // Names go both ways, whatever happened to the save.
        return takeLabel(of: gameID, from: remote) || needsUpload
    }

    func uploadPass() async {
        guard !pendingUploads.isEmpty || !pendingDeletions.isEmpty, let remote = try? await remoteRecords()
        else { return }
        for gameID in pendingDeletions.sorted() {
            _ = await settleDeletion(gameID: gameID, remote: remote[gameID])
        }
        await uploadPending(remote: remote)
    }

    /// One upload pass against the iCloud records listed for it. Only
    /// games that were settled leave the pending list, so a save added
    /// meanwhile stays on it. Returns the games whose upload iCloud refused
    /// because their record changed after the listing.
    @discardableResult
    private func uploadPending(remote: [UUID: CloudRecordSummary]) async -> Set<UUID> {
        var settled = Set<UUID>()
        var refused = Set<UUID>()
        for gameID in pendingUploads.sorted() where !waitsForInterval(gameID) {
            switch await upload(gameID: gameID, remote: remote[gameID]) {
            case .settled: settled.insert(gameID)
            case .refused: refused.insert(gameID)
            case .pending: break
            }
        }
        setPendingUploads(pendingUploads.subtracting(settled))
        return refused
    }

    private enum UploadOutcome {
        /// Uploaded, or no longer needs an upload.
        case settled
        /// Still needs an upload: a conflict, a failure, or a save
        /// written during the upload.
        case pending
        /// iCloud refused it because the record changed after the listing.
        case refused
    }

    /// Uploads only over the listed record, so a record saved after the
    /// listing is never replaced.
    private func upload(gameID: UUID, remote: CloudRecordSummary?) async -> UploadOutcome {
        // The local file is gone, so there is nothing left to upload.
        guard store.exists(gameID: gameID) else { return .settled }
        guard let body = try? store.writer.read(from: store.url(for: gameID)) else { return .pending }
        // This upload carries all that was saved so far.
        urgent.remove(gameID)
        let digest = SaveStore.digest(body)
        switch step(gameID: gameID, local: digest, remote: remote) {
        case .bothChanged:
            if let outcome = await settleBothChanged(gameID: gameID, remote: remote) { return outcome }
        // Only iCloud's save changed: the next launch downloads it, and then
        // uploads a name given here.
        case .download: return takeLabel(of: gameID, from: remote) ? .pending : .settled
        case .nothing:
            guard takeLabel(of: gameID, from: remote) else { return .settled }
        // Only a launch removes it, never under a game being played.
        case .delete: return .settled
        case .upload: break
        }
        let deviceID = deviceID
        let expecting = Self.expectation(replacing: remote)
        // Taken in first, so an upload never undoes a name given elsewhere.
        let label = store.takeLabel(remote?.label, gameID: gameID)
        let record: CloudRecord
        do {
            record = try await call {
                try await $0.upload(gameID: gameID, body: body, label: label, deviceID: deviceID, expecting: expecting)
            }
        } catch {
            // The next pass may try again at once.
            uploadedAt[gameID] = nil
            return error as? SyncError == .recordChanged ? .refused : .pending
        }
        // The marker stayed. Taken as synced, the next launch would delete the town.
        guard record.deletedAt == nil else { return .pending }
        uploadedAt[gameID] = clock.now()
        setSynced(record.modificationDate, changeTag: record.changeTag, digest: digest, for: gameID)
        return store.digest(gameID: gameID) == digest && store.label(gameID: gameID) == label ? .settled : .pending
    }

    /// Play moves aside when this is the town being played; any other town in
    /// conflict waits for the next launch. Nil when it is no conflict after
    /// all, and this device's save goes up.
    private func settleBothChanged(gameID: UUID, remote: CloudRecordSummary?) async -> UploadOutcome? {
        if !isKnownConflict(gameID: gameID, remote: remote) {
            switch await adoptIfIdentical(gameID: gameID) {
            case .synced: return .settled
            case .savedSince: return .pending
            case .onlyOurs: return nil
            case .notOurs: break
            }
        }
        conflictVersions[gameID] = remote
        guard await movePlayAside(gameID) else { return .pending }
        return takeLabel(of: gameID, from: remote) ? .pending : .settled
    }

    /// Play goes on in a copy of the town, and iCloud's save takes its place.
    /// False unless it did: a download that fails is made up at the next
    /// launch, which reaches the same copy.
    private func movePlayAside(_ gameID: UUID) async -> Bool {
        guard let copy = await moveTownInPlay?(gameID) else { return false }
        addPendingUploads([copy])
        noteKeptTwice(KeptTown(original: gameID, copy: copy))
        enqueue { await $0.uploadPass() }
        return await restore(gameID: gameID, replacing: store.digest(gameID: gameID))
    }

    static func expectation(replacing remote: CloudRecordSummary?) -> UploadExpectation {
        guard let remote else { return .noRecord }
        return remote.changeTag.map(UploadExpectation.changeTag) ?? .anyRecord
    }

    /// Whether a conflict was already reported against `remote`, so its
    /// copy was already compared with the local save.
    private func isKnownConflict(gameID: UUID, remote: CloudRecordSummary?) -> Bool {
        guard let seen = conflictVersions[gameID], let remote else { return false }
        return Self.isSameRecord(seen, remote)
    }

    private enum Adoption {
        /// The iCloud copy is not this device's save: a real conflict.
        case notOurs
        /// The iCloud copy is this device's save; the game is synced.
        case synced
        /// The iCloud copy is this device's save, but a newer save was
        /// written during the download and still needs an upload.
        case savedSince
        /// The iCloud save is the one last synced: only its label changed.
        case onlyOurs
    }

    private func adoptIfIdentical(gameID: UUID) async -> Adoption {
        guard let local = try? store.writer.read(from: store.url(for: gameID)),
              let record = try? await call({ try await $0.fetchLatest(gameID: gameID) })
        else { return .notOurs }
        return adoptIfNoConflict(record, local: local, for: gameID)
    }

    /// An iCloud record that changed may hold this device's own upload that
    /// timed out but still committed, or the save it last synced under a new
    /// label. Either way it isn't a conflict, and is taken as the last synced
    /// one.
    private func adoptIfNoConflict(_ record: CloudRecord, local: Data, for gameID: UUID) -> Adoption {
        if record.body == local { return adopt(record, for: gameID) }
        let digest = SaveStore.digest(record.body)
        guard digest == syncedDigests[gameID.uuidString] else { return .notOurs }
        setSynced(record.modificationDate, changeTag: record.changeTag, digest: digest, for: gameID)
        return .onlyOurs
    }

    private func adopt(_ record: CloudRecord, for gameID: UUID) -> Adoption {
        let digest = SaveStore.digest(record.body)
        setSynced(record.modificationDate, changeTag: record.changeTag, digest: digest, for: gameID)
        // Saves are written outside this actor, so one may have landed
        // during the download; it stays pending.
        guard store.digest(gameID: gameID) == digest else {
            addPendingUploads([gameID])
            return .savedSince
        }
        setPendingUploads(pendingUploads.subtracting([gameID]))
        return .synced
    }

    private enum Resolution {
        /// Both are towns now: this device's under `copy`.
        case twice(copy: UUID)
        /// The local save was damaged, so iCloud's took its place.
        case replaced
        /// The two were the same save after all.
        case alike
        /// Only iCloud's label changed, so this device's save goes up.
        case onlyOurs
        /// Nothing local changed: iCloud, or room on the disk, was missing.
        case later
    }

    /// Keeps this device's save under a new ID, then downloads iCloud's over
    /// it. Nothing local is replaced until the copy is there.
    private func keepBoth(gameID: UUID) async -> Resolution {
        guard let local = try? store.writer.read(from: store.url(for: gameID)),
              let record = try? await call({ try await $0.fetchLatest(gameID: gameID) })
        else { return .later }
        switch adoptIfNoConflict(record, local: local, for: gameID) {
        case .synced, .savedSince: return .alike
        case .onlyOurs: return .onlyOurs
        case .notOurs: break
        }
        guard (try? store.decode(record.body)) != nil else { return .later }
        let digest = SaveStore.digest(local)
        var copy: UUID?
        if (try? store.decode(local)) != nil {
            guard let made = try? store.keepCopy(of: gameID, expecting: digest) else { return .later }
            addPendingUploads([made])
            copy = made
        }
        guard apply(record, to: gameID, replacing: digest) else { return .later }
        return copy.map(Resolution.twice) ?? .replaced
    }

    /// Downloads the iCloud copy over the save with digest `local`, nil for
    /// none. A save written during the download is kept instead.
    private func restore(gameID: UUID, replacing local: String?) async -> Bool {
        guard let record = try? await call({ try await $0.fetchLatest(gameID: gameID) }) else { return false }
        // Only its label changed: the save stays as it is, and so does the backup.
        if SaveStore.digest(record.body) == local {
            _ = adopt(record, for: gameID)
            return false
        }
        guard let world = try? store.decode(record.body), apply(record, to: gameID, replacing: local) else { return false }
        // Stored now, so the label doesn't read the save again for them.
        _ = store.townInfo(gameID: gameID, loaded: world)
        return true
    }

    private func apply(_ record: CloudRecord, to gameID: UUID, replacing local: String?) -> Bool {
        guard (try? store.replace(gameID: gameID, with: record.body, expecting: local, dated: record.modificationDate)) == true
        else { return false }
        setSynced(record.modificationDate, changeTag: record.changeTag, digest: SaveStore.digest(record.body), for: gameID)
        setPendingUploads(pendingUploads.subtracting([gameID]))
        return true
    }

    /// Whether `remote` is the record this device last uploaded or
    /// downloaded. The change tag identifies it exactly; the date is a
    /// fallback for records synced before change tags were stored.
    func isLastSynced(_ remote: CloudRecordSummary) -> Bool {
        let key = remote.gameID.uuidString
        guard let date = syncedDates[key] else { return false }
        return Self.isSameVersion(date, syncedChangeTags[key], remote.modificationDate, remote.changeTag)
    }

    private static func isSameRecord(_ lhs: CloudRecordSummary, _ rhs: CloudRecordSummary) -> Bool {
        isSameVersion(lhs.modificationDate, lhs.changeTag, rhs.modificationDate, rhs.changeTag)
    }

    /// Change tags identify a record version exactly; dates within a second
    /// are the fallback when either side has no tag.
    private static func isSameVersion(_ lhsDate: Date, _ lhsTag: String?, _ rhsDate: Date, _ rhsTag: String?) -> Bool {
        if let lhsTag, let rhsTag {
            return lhsTag == rhsTag
        }
        return matches(lhsDate, rhsDate)
    }

    private func remoteRecords() async throws -> [UUID: CloudRecordSummary] {
        let records = try await call { try await $0.listGames() }
        return Dictionary(records.map { ($0.gameID, $0) }) { lhs, rhs in
            lhs.modificationDate >= rhs.modificationDate ? lhs : rhs
        }
    }

    /// Runs one CloudKit call with `callTimeout`.
    func call<T: Sendable>(_ operation: @escaping @Sendable (CloudKitClient) async throws -> T) async throws -> T {
        let client = client
        return try await withTimeout(callTimeout) { try await operation(client) }
    }

    /// File-system timestamps do not round-trip a `Date` exactly, so dates
    /// within a second of each other count as the same write.
    private static func matches(_ lhs: Date, _ rhs: Date) -> Bool {
        abs(lhs.timeIntervalSince(rhs)) < 1
    }
}
