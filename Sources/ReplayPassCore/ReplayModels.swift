import Foundation

public enum TeamSide: Int, Sendable, Equatable, Codable {
    case radiant = 0
    case dire = 1
}

public enum UserOutcome: String, Sendable, Equatable, Codable {
    case victory
    case defeat
    case unknown
}

public enum GameModeKind: String, Sendable, Equatable, Codable {
    case turbo
    case ranked
    case allPick
    case captainsMode
    case singleDraft
    case randomDraft
    case abilityDraft
    case allRandom
    case event
    case custom
    case other

    public static func classify(gameMode: Int, lobbyType: Int) -> GameModeKind {
        if gameMode == 23 { return .turbo }
        if gameMode == 19 || lobbyType == 12 { return .event }
        if lobbyType == 7 { return .ranked }
        switch gameMode {
        case 1, 22: return .allPick
        case 2, 16: return .captainsMode
        case 3: return .randomDraft
        case 4: return .singleDraft
        case 5: return .allRandom
        case 18: return .abilityDraft
        case 15: return .custom
        default: return .other
        }
    }

    public var shortLabel: String {
        switch self {
        case .turbo: return "Turbo"
        case .ranked: return "Ranked"
        case .allPick: return "AP"
        case .captainsMode: return "CM"
        case .singleDraft: return "SD"
        case .randomDraft: return "RD"
        case .abilityDraft: return "AD"
        case .allRandom: return "AR"
        case .event: return "Event"
        case .custom: return "Custom"
        case .other: return "Match"
        }
    }

    public var zhLabel: String {
        switch self {
        case .turbo: return "加速模式"
        case .ranked: return "天梯"
        case .allPick: return "全英雄选择"
        case .captainsMode: return "队长模式"
        case .singleDraft: return "单一征召"
        case .randomDraft: return "随机征召"
        case .abilityDraft: return "技能征召"
        case .allRandom: return "全随机"
        case .event: return "活动模式"
        case .custom: return "自定义"
        case .other: return "普通对局"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .turbo: return "bolt.fill"
        case .ranked: return "trophy.fill"
        case .allPick: return "shield.lefthalf.filled"
        case .captainsMode: return "crown.fill"
        case .singleDraft, .randomDraft, .allRandom: return "dice.fill"
        case .abilityDraft: return "sparkles"
        case .event: return "flame.fill"
        case .custom, .other: return "gamecontroller.fill"
        }
    }
}

public enum ReplaySyncStatus: Equatable, Sendable {
    case synced
    case flagMismatchOnDisk // file exists on disk, but index says exists_on_disk == 0
    case orphanFile         // .dem exists on disk without a VBKV record
}

public struct PlayerSlotInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let accountID: UInt32
    public let heroID: Int
    public let kills: Int
    public let deaths: Int
    public let assists: Int
    public let level: Int
    public let team: TeamSide
    public let playerSlot: Int
    public let itemIDs: [Int]
    public let proName: String?
    public let isUser: Bool

    public init(
        accountID: UInt32,
        heroID: Int,
        kills: Int,
        deaths: Int,
        assists: Int,
        level: Int,
        team: TeamSide,
        playerSlot: Int,
        itemIDs: [Int],
        proName: String?,
        isUser: Bool
    ) {
        self.id = "\(team.rawValue)-\(playerSlot)-\(heroID)-\(accountID)"
        self.accountID = accountID
        self.heroID = heroID
        self.kills = kills
        self.deaths = deaths
        self.assists = assists
        self.level = level
        self.team = team
        self.playerSlot = playerSlot
        self.itemIDs = itemIDs
        self.proName = proName
        self.isUser = isUser
    }

    public var kdaText: String {
        "\(kills)/\(deaths)/\(assists)"
    }

    public var kdaRatio: Double {
        Double(kills + assists) / Double(max(1, deaths))
    }
}

public struct MatchSummary: Equatable, Sendable {
    public let matchID: UInt64
    public let startTime: Date
    public let durationSeconds: Int
    public let gameModeRaw: Int
    public let lobbyTypeRaw: Int
    public let gameMode: GameModeKind
    public let matchOutcomeRaw: Int // 2 = Radiant win, 3 = Dire win
    public let radiantScore: Int
    public let direScore: Int
    public let players: [PlayerSlotInfo]

    public var radiantPlayers: [PlayerSlotInfo] {
        players.filter { $0.team == .radiant }.sorted { $0.playerSlot < $1.playerSlot }
    }

    public var direPlayers: [PlayerSlotInfo] {
        players.filter { $0.team == .dire }.sorted { $0.playerSlot < $1.playerSlot }
    }

    public var userPlayer: PlayerSlotInfo? {
        players.first(where: { $0.isUser })
    }

    public var winningTeam: TeamSide? {
        switch matchOutcomeRaw {
        case 2: return .radiant
        case 3: return .dire
        default: return nil
        }
    }

    public var userOutcome: UserOutcome {
        guard let user = userPlayer, let winner = winningTeam else { return .unknown }
        return user.team == winner ? .victory : .defeat
    }

    public var formattedDuration: String {
        let total = max(0, durationSeconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

public struct ReplayItem: Identifiable, Equatable, Sendable {
    public let id: UInt64
    public let matchID: UInt64
    public let fileURL: URL
    public let fileName: String
    public let fileSizeBytes: Int64
    public let downloadedAt: Date?
    public let title: String?
    public let indexURL: URL?
    public let ownerAccountID: UInt32?
    public let syncStatus: ReplaySyncStatus
    public let match: MatchSummary?

    public var hasTitle: Bool {
        guard let title else { return false }
        return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var displayTitle: String {
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }
        return "#\(matchID)"
    }

    public var effectiveDate: Date {
        match?.startTime ?? downloadedAt ?? .distantPast
    }

    public var userOutcome: UserOutcome {
        match?.userOutcome ?? .unknown
    }
}

public struct ReplaySnapshot: Equatable, Sendable {
    public let replaysDirectory: URL?
    /// Newest match first.
    public let items: [ReplayItem]
    public let indexedAccountIDs: [UInt32]
    public let scannedAt: Date

    public var totalSizeBytes: Int64 {
        items.reduce(0) { $0 + $1.fileSizeBytes }
    }

    public static let empty = ReplaySnapshot(
        replaysDirectory: nil,
        items: [],
        indexedAccountIDs: [],
        scannedAt: .distantPast
    )
}

public struct HeroMeta: Codable, Equatable, Sendable {
    public let id: Int
    public let slug: String
    public let nameEn: String
    public let nameZh: String
    public let primaryAttr: String
}

public struct ItemMeta: Codable, Equatable, Sendable {
    public let id: Int
    public let slug: String
    public let nameEn: String
}
