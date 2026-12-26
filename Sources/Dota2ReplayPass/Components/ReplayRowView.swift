import AppKit
import ReplayPassCore
import SwiftUI

/// A replay as a ticket: the match on the main part, my performance on the stub.
struct ReplayRowView: View {
    let item: ReplayItem
    @ObservedObject var viewModel: ReplayPassViewModel

    @State private var isEditingTitle = false
    @State private var draftTitle = ""
    @State private var showDeleteConfirm = false
    @State private var isHovered = false
    @FocusState private var titleFieldFocused: Bool

    private static let stubWidth: CGFloat = 112

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                titleLine
                if let match = item.match {
                    LineupView(match: match)
                }
                metaLine
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, 10)

            stub.frame(width: Self.stubWidth)
        }
        .background {
            TicketShape(part: .main, stubLength: Self.stubWidth).fill(PassTheme.ticket)
            TicketShape(part: .stub, stubLength: Self.stubWidth).fill(PassTheme.outcome(item.userOutcome))
        }
        .onHover { isHovered = $0 }
        .contextMenu {
            if canShare {
                Button("Share Poster") { viewModel.openSharePoster(for: item) }
            }
            if canRename {
                Button("Rename") { beginTitleEdit() }
            }
            Button("Show in Finder") { viewModel.revealInFinder(item) }
            Button("Copy Match ID") { viewModel.copyMatchID(item) }
            Divider()
            Button("Delete Replay…") { showDeleteConfirm = true }
        }
    }

    private var canRename: Bool { item.indexURL != nil }
    /// The poster is told from my point of view, so spectated matches have none.
    private var canShare: Bool { item.match?.userPlayer != nil }

    // MARK: - Title and actions

    private var titleLine: some View {
        HStack(spacing: 0) {
            if isEditingTitle {
                TextField("Replay name", text: $draftTitle)
                    .textFieldStyle(.plain)
                    .font(PassTheme.font(17))
                    .focused($titleFieldFocused)
                    .onSubmit { commitTitleEdit() }
                    .onExitCommand { cancelTitleEdit() }
                IconButton(icon: .confirm, help: "Save") { commitTitleEdit() }
                IconButton(icon: .cancel, help: "Cancel") { cancelTitleEdit() }
            } else {
                Text(verbatim: item.displayTitle)
                    .font(PassTheme.font(17))
                    .lineLimit(1)
                    .help(Text(verbatim: "#\(item.matchID)"))

                Spacer(minLength: 8)

                actions
            }
        }
        .frame(height: 20)
        .padding(.trailing, -6)
    }

    private var actions: some View {
        HStack(spacing: 2) {
            if isHovered || showDeleteConfirm {
                IconButton(icon: .trash, help: "Delete Replay", tint: PassTheme.destructive) { showDeleteConfirm = true }
                    .popover(isPresented: $showDeleteConfirm, arrowEdge: .bottom) { deleteConfirmPopover }
                Button { viewModel.copyMatchID(item) } label: { Text(verbatim: "#").font(PassTheme.font(17)) }
                    .buttonStyle(IconButtonStyle())
                    .help("Copy Match ID")
                    .accessibilityLabel(Text("Copy Match ID"))
                IconButton(icon: .folder, help: "Show in Finder") { viewModel.revealInFinder(item) }
            }
            if canRename, isHovered {
                IconButton(icon: .rename, help: "Rename") { beginTitleEdit() }
            }
            if canShare {
                IconButton(icon: .share, help: "Share Poster") { viewModel.openSharePoster(for: item) }
            }
        }
    }

    // MARK: - Match facts on the left, file facts on the right

    private var metaLine: some View {
        HStack(spacing: 10) {
            if let match = item.match {
                Text(ReplayFormatters.shortDate(match.startTime))
                    .help("Played \(ReplayFormatters.fullDate(match.startTime))")
                Text(match.formattedDuration).help("Match duration")
                modeLabel(match.gameMode)
            } else {
                Text("No match details")
            }

            Spacer(minLength: 0)

            if item.syncStatus == .flagMismatchOnDisk {
                GameIcon(name: .warning, size: 13)
                    .foregroundStyle(PassTheme.warning)
                    .help("Dota 2 has not picked up this file yet. Restart the game to sync it.")
            }
            if let downloaded = item.downloadedAt {
                HStack(spacing: 3) {
                    GameIcon(name: .download, size: 11)
                    Text(ReplayFormatters.shortDate(downloaded))
                }
                .help("Downloaded \(ReplayFormatters.fullDate(downloaded))")
            }
            Text(ReplayFormatters.byteCount(item.fileSizeBytes))
                .help(Text(verbatim: item.fileName))
        }
        .font(PassTheme.font(13))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    @ViewBuilder
    private func modeLabel(_ mode: GameModeKind) -> some View {
        HStack(spacing: 4) {
            GameIcon(name: mode.icon, size: 14)
            if !mode.hasDistinctSymbol {
                Text(mode.label)
            }
        }
        .help(mode.label)
    }

    // MARK: - Stub

    @ViewBuilder
    private var stub: some View {
        if let user = item.match?.userPlayer {
            VStack(spacing: 7) {
                Text(verbatim: "\(user.kills) / \(user.deaths) / \(user.assists)")
                    .font(PassTheme.font(23))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .help("Lv.\(user.level) · KDA \(String(format: "%.1f", user.kdaRatio))")

                VStack(spacing: 2) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: 2) {
                            ForEach(0..<3, id: \.self) { column in
                                ItemThumbView(itemID: user.itemSlots[row * 3 + column], width: 26, emptyFill: .black.opacity(0.18))
                            }
                        }
                    }
                }
            }
            .padding(.leading, 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(verbatim: "\(item.userOutcome.label), \(user.kdaText)"))
        } else {
            GameIcon(name: item.match == nil ? .unknown : .spectated, size: 30)
                .foregroundStyle(.white.opacity(0.6))
                .help(item.match == nil ? "No match details" : "I did not play in this match")
        }
    }

    private var deleteConfirmPopover: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Move to Trash?")
                .font(PassTheme.font(16))
            Text(verbatim: "\(item.fileName) · \(ReplayFormatters.byteCount(item.fileSizeBytes))")
                .font(PassTheme.font(13))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { showDeleteConfirm = false }
                    .buttonStyle(FilledButtonStyle(height: 24))
                Button("Move to Trash") {
                    showDeleteConfirm = false
                    viewModel.deleteReplay(item)
                }
                .buttonStyle(FilledButtonStyle(tint: PassTheme.defeat, height: 24))
            }
            .padding(.top, 8)
        }
        .padding(14)
        .frame(width: 240)
    }

    private func beginTitleEdit() {
        draftTitle = item.title ?? ""
        isEditingTitle = true
        DispatchQueue.main.async {
            titleFieldFocused = true
        }
    }

    private func commitTitleEdit() {
        isEditingTitle = false
        let normalizedDraft = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedCurrent = (item.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedDraft != normalizedCurrent else { return }
        viewModel.saveTitle(for: item, newTitle: normalizedDraft)
    }

    private func cancelTitleEdit() {
        isEditingTitle = false
    }
}

private extension GameModeKind {
    /// Modes whose symbol is recognizable without a caption.
    var hasDistinctSymbol: Bool {
        self == .turbo || self == .ranked
    }
}
