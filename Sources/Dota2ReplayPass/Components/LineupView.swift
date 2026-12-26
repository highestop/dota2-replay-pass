import AppKit
import ReplayPassCore
import SwiftUI

/// In-game style lineup: Radiant left, Dire right, score between, my hero enlarged.
struct LineupView: View {
    let match: MatchSummary
    var heroWidth: CGFloat = 29
    var userWidth: CGFloat = 38
    var spacing: CGFloat = 3
    var scoreSize: CGFloat = 19

    private static let aspect: CGFloat = 168 / 145
    private var sideWidth: CGFloat { heroWidth * 4 + userWidth + spacing * 4 }
    var height: CGFloat { (userWidth * Self.aspect).rounded() }

    var body: some View {
        HStack(spacing: 0) {
            side(match.radiantPlayers)
                .frame(width: sideWidth, alignment: .leading)

            // Co-op events have no opposing team, so there is no score to show.
            score
                .frame(maxWidth: .infinity)
                .opacity(match.direPlayers.isEmpty ? 0 : 1)

            side(match.direPlayers)
                .frame(width: sideWidth, alignment: .trailing)
        }
        .frame(height: height)
    }

    private func side(_ players: [PlayerSlotInfo]) -> some View {
        HStack(spacing: spacing) {
            ForEach(players.prefix(5)) { player in
                HeroPortrait(
                    player: player,
                    width: player.isUser ? userWidth : heroWidth,
                    height: (player.isUser ? userWidth : heroWidth) * Self.aspect
                )
            }
        }
    }

    private var score: some View {
        HStack(spacing: 5) {
            number(match.radiantScore, team: .radiant)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Rectangle()
                .fill(.tertiary)
                .frame(width: 1, height: fittedScoreSize * 0.8)
                .rotationEffect(.degrees(14))
            number(match.direScore, team: .dire)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("天辉 \(match.radiantScore)，夜魇 \(match.direScore)")
    }

    /// Triple-digit scores shrink to keep clear of the portraits.
    private var fittedScoreSize: CGFloat {
        max(match.radiantScore, match.direScore) >= 100 ? scoreSize * 0.8 : scoreSize
    }

    private func number(_ value: Int, team: TeamSide) -> some View {
        let emphasized = match.winningTeam == nil || match.winningTeam == team
        return Text("\(value)")
            .font(PassTheme.numerals(fittedScoreSize, weight: emphasized ? .bold : .regular))
            .foregroundStyle(emphasized ? .primary : .secondary)
            .lineLimit(1)
            .fixedSize()
    }
}

private struct HeroPortrait: View {
    let player: PlayerSlotInfo
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let name = AssetLoader.shared.heroMeta(for: player.heroID)?.nameZh ?? "#\(player.heroID)"

        Group {
            if let image = AssetLoader.shared.heroVerticalImage(heroID: player.heroID) {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: player.isUser ? 5 : 3, style: .continuous))
        .saturation(player.isUser ? 1 : 0.72)
        .opacity(player.isUser ? 1 : 0.82)
        .help("\(name) · \(player.kdaText) · Lv.\(player.level)")
        .accessibilityLabel(player.isUser ? "我的英雄 \(name)" : name)
    }
}

struct ItemThumbView: View {
    let itemID: Int
    let width: CGFloat
    var emptyFill: Color = .primary.opacity(0.08)

    private var height: CGFloat { (width * 48 / 66).rounded() }

    var body: some View {
        Group {
            if let image = AssetLoader.shared.itemImage(itemID: itemID) {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
            } else {
                emptyFill
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: width * 0.09, style: .continuous))
        .help(itemID > 0 ? AssetLoader.shared.itemMeta(for: itemID)?.nameEn ?? "#\(itemID)" : "")
    }
}

extension PlayerSlotInfo {
    /// Exactly six main slots, padded with 0 for empty ones.
    var itemSlots: [Int] {
        Array((itemIDs + Array(repeating: 0, count: 6)).prefix(6))
    }
}
