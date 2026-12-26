import Foundation

public struct ReplayStoreConfiguration: Sendable {
    public let steamRootURL: URL
    public let explicitReplaysDirURL: URL?

    public init(
        steamRootURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Steam", isDirectory: true),
        explicitReplaysDirURL: URL? = nil
    ) {
        self.steamRootURL = steamRootURL
        self.explicitReplaysDirURL = explicitReplaysDirURL
    }
}

public final class ReplayStore: Sendable {
    private static let steamID64Base: UInt64 = 76_561_197_960_265_728
    public let config: ReplayStoreConfiguration

    public init(config: ReplayStoreConfiguration = ReplayStoreConfiguration()) {
        self.config = config
    }

    public func resolveReplaysDirectory() -> URL? {
        if let explicit = config.explicitReplaysDirURL,
           FileManager.default.fileExists(atPath: explicit.path) {
            return explicit
        }

        let defaultDir = config.steamRootURL
            .appendingPathComponent("steamapps/common/dota 2 beta/game/dota/replays", isDirectory: true)
        if FileManager.default.fileExists(atPath: defaultDir.path) {
            return defaultDir
        }

        for libraryPath in discoverSteamLibraryPaths() {
            let candidate = URL(fileURLWithPath: libraryPath, isDirectory: true)
                .appendingPathComponent("steamapps/common/dota 2 beta/game/dota/replays", isDirectory: true)
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    public func scan() -> ReplaySnapshot {
        let replaysDir = resolveReplaysDirectory()
        let knownUserAccounts = discoverLocalAccountIDs()
        let indexedRecords = loadAllIndexRecords(knownUserAccounts: knownUserAccounts)

        var items: [ReplayItem] = []

        if let replaysDir,
           let fileURLs = try? FileManager.default.contentsOfDirectory(
            at: replaysDir,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .creationDateKey],
            options: [.skipsHiddenFiles]
           ) {
            for fileURL in fileURLs {
                guard fileURL.pathExtension.lowercased() == "dem" else { continue }
                let stem = fileURL.deletingPathExtension().lastPathComponent
                guard let matchID = UInt64(stem) else { continue }

                let values = try? fileURL.resourceValues(forKeys: [
                    .fileSizeKey,
                    .contentModificationDateKey,
                    .creationDateKey
                ])
                let fileSize = Int64(values?.fileSize ?? 0)
                let downloadDate = values?.contentModificationDate ?? values?.creationDate

                if let indexed = indexedRecords.byMatchID[matchID] {
                    let syncStatus: ReplaySyncStatus = indexed.existsOnDiskFlag == 0 ? .flagMismatchOnDisk : .synced
                    items.append(ReplayItem(
                        id: matchID,
                        matchID: matchID,
                        fileURL: fileURL,
                        fileName: fileURL.lastPathComponent,
                        fileSizeBytes: fileSize,
                        downloadedAt: downloadDate,
                        title: indexed.title,
                        indexURL: indexed.indexURL,
                        ownerAccountID: indexed.ownerAccountID,
                        syncStatus: syncStatus,
                        match: indexed.match
                    ))
                } else {
                    items.append(ReplayItem(
                        id: matchID,
                        matchID: matchID,
                        fileURL: fileURL,
                        fileName: fileURL.lastPathComponent,
                        fileSizeBytes: fileSize,
                        downloadedAt: downloadDate,
                        title: nil,
                        indexURL: nil,
                        ownerAccountID: nil,
                        syncStatus: .orphanFile,
                        match: nil
                    ))
                }
            }
        }

        items.sort { $0.effectiveDate > $1.effectiveDate }

        return ReplaySnapshot(
            replaysDirectory: replaysDir,
            items: items,
            indexedAccountIDs: Array(knownUserAccounts).sorted(),
            scannedAt: Date()
        )
    }

    @discardableResult
    public func updateTitle(for item: ReplayItem, newTitle: String?) throws -> URL {
        guard let indexURL = item.indexURL else {
            throw VBKVError.matchNotFound(item.matchID)
        }
        return try VBKVCodec.writeUpdatedTitle(at: indexURL, matchID: item.matchID, newTitle: newTitle)
    }

    public func deleteReplayFile(for item: ReplayItem) throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: item.fileURL.path) else { return }
        do {
            try fm.trashItem(at: item.fileURL, resultingItemURL: nil)
        } catch {
            try fm.removeItem(at: item.fileURL)
        }
    }

    // MARK: - Private discovery & parsing

    private struct IndexedRecord {
        let matchID: UInt64
        let title: String?
        let existsOnDiskFlag: Int
        let indexURL: URL
        let ownerAccountID: UInt32
        let match: MatchSummary
    }

    private struct LoadedIndices {
        let byMatchID: [UInt64: IndexedRecord]
    }

    private func discoverSteamLibraryPaths() -> [String] {
        let vdfURL = config.steamRootURL.appendingPathComponent("steamapps/libraryfolders.vdf")
        guard let content = try? String(contentsOf: vdfURL, encoding: .utf8) else { return [] }
        let pattern = #""path"\s+"([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = content as NSString
        return regex.matches(in: content, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard match.numberOfRanges >= 2 else { return nil }
            return ns.substring(with: match.range(at: 1)).replacingOccurrences(of: "\\\\", with: "\\")
        }
    }

    private func discoverLocalAccountIDs() -> Set<UInt32> {
        var accounts: Set<UInt32> = []

        // 1. Parse loginusers.vdf for Steam64 IDs -> Steam32 IDs
        let loginUsersURL = config.steamRootURL.appendingPathComponent("config/loginusers.vdf")
        if let text = try? String(contentsOf: loginUsersURL, encoding: .utf8),
           let regex = try? NSRegularExpression(pattern: #""(7656119\d{10})""#) {
            let ns = text as NSString
            for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let raw = ns.substring(with: match.range(at: 1))
                if let id64 = UInt64(raw), id64 > Self.steamID64Base {
                    let id32 = id64 - Self.steamID64Base
                    if id32 <= UInt64(UInt32.max) {
                        accounts.insert(UInt32(id32))
                    }
                }
            }
        }

        // 2. Also inspect userdata/<accountId> numeric subdirectories
        let userdataURL = config.steamRootURL.appendingPathComponent("userdata", isDirectory: true)
        if let dirs = try? FileManager.default.contentsOfDirectory(
            at: userdataURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in dirs {
                if let id32 = UInt32(dir.lastPathComponent), id32 > 0 {
                    accounts.insert(id32)
                }
            }
        }
        return accounts
    }

    private func loadAllIndexRecords(knownUserAccounts: Set<UInt32>) -> LoadedIndices {
        var byMatchID: [UInt64: IndexedRecord] = [:]
        let userdataURL = config.steamRootURL.appendingPathComponent("userdata", isDirectory: true)

        guard let accountDirs = try? FileManager.default.contentsOfDirectory(
            at: userdataURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return LoadedIndices(byMatchID: byMatchID)
        }

        for dir in accountDirs {
            guard let accountID = UInt32(dir.lastPathComponent), accountID > 0 else { continue }
            let indexURL = dir.appendingPathComponent("570/remote/cfg/downloaded_replays_info.dat")
            guard FileManager.default.fileExists(atPath: indexURL.path),
                  let data = try? Data(contentsOf: indexURL),
                  let root = try? VBKVCodec.decode(data),
                  let downloads = root["DownloadsInfo"]?.sectionEntries else {
                continue
            }

            for downloadEntry in downloads {
                guard let record = downloadEntry.value.sectionEntries,
                      let matchEntries = record["match"]?.sectionEntries,
                      let matchID = matchEntries["match_id"]?.uint64Value else {
                    continue
                }

                let startTimestamp = matchEntries["start_time"]?.intValue ?? 0
                let duration = matchEntries["duration"]?.intValue ?? 0
                let gameModeRaw = matchEntries["game_mode"]?.intValue ?? 0
                let lobbyTypeRaw = matchEntries["lobby_type"]?.intValue ?? 0
                let outcomeRaw = matchEntries["match_outcome"]?.intValue ?? 0
                let radiantScore = matchEntries["radiant_score"]?.intValue ?? 0
                let direScore = matchEntries["dire_score"]?.intValue ?? 0

                var players: [PlayerSlotInfo] = []
                if let playerEntries = matchEntries["players"]?.sectionEntries {
                    for pEntry in playerEntries {
                        guard let p = pEntry.value.sectionEntries else { continue }
                        let accRaw = p["account_id"]?.int32Value ?? 0
                        let pAccountID = UInt32(bitPattern: accRaw)
                        let heroID = p["hero_id"]?.intValue ?? 0
                        let kills = p["kills"]?.intValue ?? 0
                        let deaths = p["deaths"]?.intValue ?? 0
                        let assists = p["assists"]?.intValue ?? 0
                        let level = p["level"]?.intValue ?? 0
                        let slot = p["player_slot"]?.intValue ?? 0
                        let teamRaw = p["team_number"]?.intValue ?? (slot >= 128 ? 1 : 0)
                        let team: TeamSide = teamRaw == 1 ? .dire : .radiant
                        let proNameRaw = p["pro_name"]?.stringValue
                        let proName = (proNameRaw?.isEmpty == false) ? proNameRaw : nil

                        var itemIDs: [Int] = []
                        if let itemEntries = p["items"]?.sectionEntries {
                            for slotNum in 1...6 {
                                let itemID = itemEntries["\(slotNum)"]?.intValue ?? 0
                                itemIDs.append(itemID)
                            }
                        }

                        let isUser = (pAccountID == accountID) || knownUserAccounts.contains(pAccountID)
                        players.append(PlayerSlotInfo(
                            accountID: pAccountID,
                            heroID: heroID,
                            kills: kills,
                            deaths: deaths,
                            assists: assists,
                            level: level,
                            team: team,
                            playerSlot: slot,
                            itemIDs: itemIDs,
                            proName: proName,
                            isUser: isUser
                        ))
                    }
                }

                let matchSummary = MatchSummary(
                    matchID: matchID,
                    startTime: Date(timeIntervalSince1970: TimeInterval(startTimestamp)),
                    durationSeconds: duration,
                    gameModeRaw: gameModeRaw,
                    lobbyTypeRaw: lobbyTypeRaw,
                    gameMode: GameModeKind.classify(gameMode: gameModeRaw, lobbyType: lobbyTypeRaw),
                    matchOutcomeRaw: outcomeRaw,
                    radiantScore: radiantScore,
                    direScore: direScore,
                    players: players
                )

                let rawTitle = record["title"]?.stringValue
                let cleanTitle = (rawTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? rawTitle : nil
                let existsFlag = record["exists_on_disk"]?.intValue ?? 1

                let indexed = IndexedRecord(
                    matchID: matchID,
                    title: cleanTitle,
                    existsOnDiskFlag: existsFlag,
                    indexURL: indexURL,
                    ownerAccountID: accountID,
                    match: matchSummary
                )

                // Prefer a record with a title if multiple accounts indexed the same match.
                if let existing = byMatchID[matchID] {
                    if existing.title == nil && indexed.title != nil {
                        byMatchID[matchID] = indexed
                    }
                } else {
                    byMatchID[matchID] = indexed
                }
            }
        }

        return LoadedIndices(byMatchID: byMatchID)
    }
}
