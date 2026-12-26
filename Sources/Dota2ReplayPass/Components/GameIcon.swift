import AppKit
import SwiftUI

/// A solid, game-style glyph tinted by the current foreground style. See `Resources/Icons/CREDITS.md`.
struct GameIcon: View {
    enum Name: String {
        case refresh, folder, quit, trash, rename, share, confirm, cancel, download, warning, spectated, unknown
        case turbo, ranked, allPick, captainsMode, draft, abilityDraft, event, custom, other
    }

    let name: Name
    var size: CGFloat = 14

    var body: some View {
        if let image = AssetLoader.shared.icon(name.rawValue, size: size) {
            Image(nsImage: image)
                .renderingMode(.template)
        }
    }
}
