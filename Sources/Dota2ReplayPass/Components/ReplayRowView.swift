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
                Button("分享海报") { viewModel.openSharePoster(for: item) }
            }
            if canRename {
                Button("修改别名") { beginTitleEdit() }
            }
            Button("在 Finder 中显示") { viewModel.revealInFinder(item) }
            Button("复制比赛编号") { viewModel.copyMatchID(item) }
            Divider()
            Button("删除录像…") { showDeleteConfirm = true }
        }
    }

    private var canRename: Bool { item.indexURL != nil }
    /// The poster is told from my point of view, so spectated matches have none.
    private var canShare: Bool { item.match?.userPlayer != nil }

    // MARK: - Title and actions

    private var titleLine: some View {
        HStack(spacing: 0) {
            if isEditingTitle {
                TextField("录像别名", text: $draftTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .semibold))
                    .focused($titleFieldFocused)
                    .onSubmit { commitTitleEdit() }
                    .onExitCommand { cancelTitleEdit() }
                IconButton(symbol: "checkmark", help: "保存") { commitTitleEdit() }
                IconButton(symbol: "xmark", help: "取消") { cancelTitleEdit() }
            } else {
                Text(verbatim: item.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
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
                IconButton(symbol: "trash", help: "删除录像", tint: PassTheme.destructive) { showDeleteConfirm = true }
                    .popover(isPresented: $showDeleteConfirm, arrowEdge: .bottom) { deleteConfirmPopover }
                IconButton(symbol: "number", help: "复制比赛编号") { viewModel.copyMatchID(item) }
                IconButton(symbol: "folder", help: "在 Finder 中显示") { viewModel.revealInFinder(item) }
            }
            if canRename, isHovered {
                IconButton(symbol: "pencil", help: "修改别名") { beginTitleEdit() }
            }
            if canShare {
                IconButton(symbol: "square.and.arrow.up", help: "分享海报") { viewModel.openSharePoster(for: item) }
            }
        }
    }

    // MARK: - Match facts on the left, file facts on the right

    private var metaLine: some View {
        HStack(spacing: 10) {
            if let match = item.match {
                Text(ReplayFormatters.shortDate(match.startTime))
                    .help("对局时间 \(ReplayFormatters.fullDate(match.startTime))")
                Text(match.formattedDuration).help("对局时长")
                modeLabel(match.gameMode)
            } else {
                Text("没有对局信息")
            }

            Spacer(minLength: 0)

            if item.syncStatus == .flagMismatchOnDisk {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(PassTheme.warning)
                    .help("文件已在本地，但 Dota 2 尚未识别，重启游戏即可同步")
            }
            if let downloaded = item.downloadedAt {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.down.to.line").font(.system(size: 9, weight: .medium))
                    Text(ReplayFormatters.shortDate(downloaded))
                }
                .help("下载时间 \(ReplayFormatters.fullDate(downloaded))")
            }
            Text(ReplayFormatters.byteCount(item.fileSizeBytes))
                .help(Text(verbatim: item.fileName))
        }
        .font(.system(size: 11))
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    @ViewBuilder
    private func modeLabel(_ mode: GameModeKind) -> some View {
        HStack(spacing: 3) {
            Image(systemName: mode.sfSymbol).font(.system(size: 10))
            if !mode.hasDistinctSymbol {
                Text(mode.zhLabel)
            }
        }
        .help(mode.zhLabel)
    }

    // MARK: - Stub

    @ViewBuilder
    private var stub: some View {
        if let user = item.match?.userPlayer {
            VStack(spacing: 7) {
                Text(verbatim: "\(user.kills) / \(user.deaths) / \(user.assists)")
                    .font(PassTheme.numerals(18))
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
            .accessibilityLabel("\(item.userOutcome == .victory ? "胜利" : "失败")，\(user.kdaText)")
        } else {
            Image(systemName: item.match == nil ? "questionmark" : "eye")
                .font(.system(size: 18))
                .foregroundStyle(.white.opacity(0.6))
                .help(item.match == nil ? "没有对局信息" : "我没有参加这场对局")
        }
    }

    private var deleteConfirmPopover: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("移到废纸篓？")
                .font(.system(size: 13, weight: .semibold))
            Text(verbatim: "\(item.fileName)，\(ReplayFormatters.byteCount(item.fileSizeBytes))")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Spacer()
                Button("取消") { showDeleteConfirm = false }
                    .buttonStyle(FilledButtonStyle(height: 24))
                Button("移到废纸篓") {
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
