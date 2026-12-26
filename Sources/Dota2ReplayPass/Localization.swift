import Foundation
import ReplayPassCore

/// The interface follows the system language: Simplified Chinese when preferred, English otherwise.
enum AppLanguage {
    static let isChinese = Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
    static let locale = Locale(identifier: isChinese ? "zh_CN" : "en_US")
}

extension HeroMeta {
    var name: String { AppLanguage.isChinese ? nameZh : nameEn }
}

extension ItemMeta {
    var name: String { AppLanguage.isChinese ? nameZh : nameEn }
}

extension UserOutcome {
    var label: String {
        switch self {
        case .victory: return String(localized: "Victory")
        case .defeat: return String(localized: "Defeat")
        case .unknown: return ""
        }
    }
}

extension GameModeKind {
    var label: String {
        switch self {
        case .turbo: return String(localized: "Turbo")
        case .ranked: return String(localized: "Ranked")
        case .allPick: return String(localized: "All Pick")
        case .captainsMode: return String(localized: "Captains Mode")
        case .singleDraft: return String(localized: "Single Draft")
        case .randomDraft: return String(localized: "Random Draft")
        case .abilityDraft: return String(localized: "Ability Draft")
        case .allRandom: return String(localized: "All Random")
        case .event: return String(localized: "Event")
        case .custom: return String(localized: "Custom Game")
        case .other: return String(localized: "Match")
        }
    }

    var icon: GameIcon.Name {
        switch self {
        case .turbo: return .turbo
        case .ranked: return .ranked
        case .allPick: return .allPick
        case .captainsMode: return .captainsMode
        case .singleDraft, .randomDraft, .allRandom: return .draft
        case .abilityDraft: return .abilityDraft
        case .event: return .event
        case .custom: return .custom
        case .other: return .other
        }
    }
}
