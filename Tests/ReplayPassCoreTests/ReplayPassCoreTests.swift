import Foundation
import XCTest
@testable import ReplayPassCore

final class ReplayPassCoreTests: XCTestCase {
    private func sampleRootEntries() -> [VBKVEntry] {
        let player1 = VBKVEntry(key: "1", value: .section([
            VBKVEntry(key: "account_id", value: .int32(10001)),
            VBKVEntry(key: "hero_id", value: .int32(86)),
            VBKVEntry(key: "kills", value: .int32(12)),
            VBKVEntry(key: "deaths", value: .int32(2)),
            VBKVEntry(key: "assists", value: .int32(21)),
            VBKVEntry(key: "items", value: .section([
                VBKVEntry(key: "1", value: .int32(1)),
                VBKVEntry(key: "2", value: .int32(48)),
                VBKVEntry(key: "3", value: .int32(0)),
                VBKVEntry(key: "4", value: .int32(0)),
                VBKVEntry(key: "5", value: .int32(0)),
                VBKVEntry(key: "6", value: .int32(0)),
            ])),
            VBKVEntry(key: "player_slot", value: .int32(0)),
            VBKVEntry(key: "pro_name", value: .string("")),
            VBKVEntry(key: "level", value: .int32(25)),
            VBKVEntry(key: "team_number", value: .int32(0)),
        ]))

        let player2 = VBKVEntry(key: "2", value: .section([
            VBKVEntry(key: "account_id", value: .int32(20002)),
            VBKVEntry(key: "hero_id", value: .int32(14)),
            VBKVEntry(key: "kills", value: .int32(3)),
            VBKVEntry(key: "deaths", value: .int32(9)),
            VBKVEntry(key: "assists", value: .int32(7)),
            VBKVEntry(key: "items", value: .section([])),
            VBKVEntry(key: "player_slot", value: .int32(128)),
            VBKVEntry(key: "pro_name", value: .string("")),
            VBKVEntry(key: "level", value: .int32(18)),
            VBKVEntry(key: "team_number", value: .int32(1)),
        ]))

        let download0 = VBKVEntry(key: "download0", value: .section([
            VBKVEntry(key: "match", value: .section([
                VBKVEntry(key: "match_id", value: .uint64(100_000_001)),
                VBKVEntry(key: "start_time", value: .int32(1_760_000_000)),
                VBKVEntry(key: "duration", value: .int32(1520)),
                VBKVEntry(key: "game_mode", value: .int32(23)),
                VBKVEntry(key: "players", value: .section([player1, player2])),
                VBKVEntry(key: "match_outcome", value: .int32(2)),
                VBKVEntry(key: "radiant_score", value: .int32(35)),
                VBKVEntry(key: "dire_score", value: .int32(19)),
                VBKVEntry(key: "lobby_type", value: .int32(0)),
                VBKVEntry(key: "is_player_draft", value: .int32(0)),
            ])),
            VBKVEntry(key: "title", value: .string("Epic Rubick Steal")),
            VBKVEntry(key: "size", value: .int32(42_000_000)),
            VBKVEntry(key: "exists_on_disk", value: .int32(1)),
        ]))

        let download1 = VBKVEntry(key: "download1", value: .section([
            VBKVEntry(key: "match", value: .section([
                VBKVEntry(key: "match_id", value: .uint64(100_000_002)),
                VBKVEntry(key: "start_time", value: .int32(1_760_100_000)),
                VBKVEntry(key: "duration", value: .int32(1190)),
                VBKVEntry(key: "game_mode", value: .int32(22)),
                VBKVEntry(key: "players", value: .section([player1, player2])),
                VBKVEntry(key: "match_outcome", value: .int32(3)),
                VBKVEntry(key: "radiant_score", value: .int32(12)),
                VBKVEntry(key: "dire_score", value: .int32(31)),
                VBKVEntry(key: "lobby_type", value: .int32(7)),
                VBKVEntry(key: "is_player_draft", value: .int32(0)),
            ])),
            VBKVEntry(key: "size", value: .int32(31_000_000)),
            VBKVEntry(key: "exists_on_disk", value: .int32(0)),
        ]))

        return [
            VBKVEntry(key: "DownloadsInfo", value: .section([download0, download1]))
        ]
    }

    func testVBKVRoundTripAndCRCValidation() throws {
        let root = sampleRootEntries()
        let encoded = VBKVCodec.encode(root)
        let decoded = try VBKVCodec.decode(encoded)
        XCTAssertEqual(decoded, root)

        let reEncoded = VBKVCodec.encode(decoded)
        XCTAssertEqual(reEncoded, encoded)

        // Corrupt a payload byte -> must fail CRC check
        var corrupted = encoded
        corrupted[corrupted.count - 4] ^= 0xFF
        XCTAssertThrowsError(try VBKVCodec.decode(corrupted)) { error in
            guard case VBKVError.crcMismatch = error else {
                XCTFail("Expected crcMismatch, got \(error)")
                return
            }
        }
    }

    func testTitleInsertUpdateRemoveAndBackupOnDisk() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("replay-pass-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let indexURL = tempDir.appendingPathComponent("downloaded_replays_info.dat")
        try VBKVCodec.encode(sampleRootEntries()).write(to: indexURL)

        // 1. Insert title on previously unnamed match 100000002
        let backup1 = try VBKVCodec.writeUpdatedTitle(at: indexURL, matchID: 100_000_002, newTitle: "New Ranked Title")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backup1.path))

        let afterInsert = try VBKVCodec.decode(Data(contentsOf: indexURL))
        let d1 = afterInsert["DownloadsInfo"]?.sectionEntries?.first(where: { $0.key == "download1" })?.value.sectionEntries
        XCTAssertEqual(d1?["title"]?.stringValue, "New Ranked Title")

        // 2. Update existing title on 100000001
        let backup2 = try VBKVCodec.writeUpdatedTitle(at: indexURL, matchID: 100_000_001, newTitle: "Renamed Steal")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backup2.path))
        let afterUpdate = try VBKVCodec.decode(Data(contentsOf: indexURL))
        let d0 = afterUpdate["DownloadsInfo"]?.sectionEntries?.first(where: { $0.key == "download0" })?.value.sectionEntries
        XCTAssertEqual(d0?["title"]?.stringValue, "Renamed Steal")

        // 3. Remove title by passing empty string
        _ = try VBKVCodec.writeUpdatedTitle(at: indexURL, matchID: 100_000_001, newTitle: "   ")
        let afterRemove = try VBKVCodec.decode(Data(contentsOf: indexURL))
        let d0Removed = afterRemove["DownloadsInfo"]?.sectionEntries?.first(where: { $0.key == "download0" })?.value.sectionEntries
        XCTAssertNil(d0Removed?["title"])
    }

    func testReplayStoreScansNamedUnnamedAndOrphanReplays() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("replay-store-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let replaysDir = tempDir.appendingPathComponent("steamapps/common/dota 2 beta/game/dota/replays", isDirectory: true)
        let cfgDir = tempDir.appendingPathComponent("userdata/10001/570/remote/cfg", isDirectory: true)
        try FileManager.default.createDirectory(at: replaysDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: cfgDir, withIntermediateDirectories: true)

        try VBKVCodec.encode(sampleRootEntries()).write(to: cfgDir.appendingPathComponent("downloaded_replays_info.dat"))
        try Data(repeating: 0xAB, count: 1024).write(to: replaysDir.appendingPathComponent("100000001.dem"))
        try Data(repeating: 0xCD, count: 2048).write(to: replaysDir.appendingPathComponent("100000002.dem"))
        try Data(repeating: 0xEF, count: 512).write(to: replaysDir.appendingPathComponent("100000099.dem"))
        try Data().write(to: replaysDir.appendingPathComponent("placeholder.txt"))

        let store = ReplayStore(config: ReplayStoreConfiguration(steamRootURL: tempDir))
        let snapshot = store.scan()

        XCTAssertEqual(snapshot.items.count, 3)
        let dates = snapshot.items.map(\.effectiveDate)
        XCTAssertEqual(dates, dates.sorted(by: >))
        XCTAssertEqual(snapshot.totalSizeBytes, 1024 + 2048 + 512)

        let named = try XCTUnwrap(snapshot.items.first(where: { $0.matchID == 100_000_001 }))
        XCTAssertEqual(named.title, "Epic Rubick Steal")
        XCTAssertEqual(named.userOutcome, .victory)
        XCTAssertEqual(named.match?.gameMode, .turbo)
        XCTAssertEqual(named.match?.userPlayer?.heroID, 86)
        XCTAssertEqual(named.syncStatus, .synced)

        let unnamed = try XCTUnwrap(snapshot.items.first(where: { $0.matchID == 100_000_002 }))
        XCTAssertFalse(unnamed.hasTitle)
        XCTAssertEqual(unnamed.userOutcome, .defeat)
        XCTAssertEqual(unnamed.match?.gameMode, .ranked)
        XCTAssertEqual(unnamed.syncStatus, .flagMismatchOnDisk)

        let orphan = try XCTUnwrap(snapshot.items.first(where: { $0.matchID == 100_000_099 }))
        XCTAssertEqual(orphan.syncStatus, .orphanFile)
        XCTAssertNil(orphan.match)
    }
}
