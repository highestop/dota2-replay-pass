import AppKit
import ReplayPassCore
import SwiftUI
import UniformTypeIdentifiers

struct SharePosterOptions: Equatable {
    var customTitle: String
    var showMatchID: Bool = true
    var showDate: Bool = true
    var showItems: Bool = true
}

/// A portrait ticket: my hero on the main part, the match record on the stub.
struct SharePosterCardView: View {
    let item: ReplayItem
    let options: SharePosterOptions

    static let ticketWidth: CGFloat = 392
    static let margin: CGFloat = 24
    static var width: CGFloat { ticketWidth + margin * 2 }
    private static let mainHeight: CGFloat = 436
    private var stubHeight: CGFloat { options.showItems ? 178 : 128 }

    private var user: PlayerSlotInfo? { item.match?.userPlayer }
    private var field: Color { PassTheme.outcome(item.userOutcome) }

    private var heroName: String? {
        user.flatMap { AssetLoader.shared.heroMeta(for: $0.heroID)?.nameZh }
    }

    private var title: String {
        let custom = options.customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? (heroName ?? "Dota 2") : custom
    }

    var body: some View {
        VStack(spacing: 0) {
            main.frame(height: Self.mainHeight)
            stub.frame(height: stubHeight)
        }
        .frame(width: Self.ticketWidth)
        .padding(Self.margin)
        .background {
            ZStack {
                field
                Color.black.opacity(0.42)
            }
        }
    }

    private func part(_ part: TicketShape.Part) -> TicketShape {
        TicketShape(part: part, stubEdge: .bottom, stubLength: stubHeight, radius: 18, notch: 11, gap: 3, slant: 9)
    }

    // MARK: - Main part

    private var main: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: title)
                    .font(.system(size: 28, weight: .bold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                if let user {
                    HStack(alignment: .lastTextBaseline) {
                        VStack(alignment: .leading, spacing: -4) {
                            Text(verbatim: "\(heroName ?? "")  Lv.\(user.level)")
                                .font(.system(size: 14, weight: .medium))
                            Text(verbatim: "\(user.kills) / \(user.deaths) / \(user.assists)")
                                .font(PassTheme.numerals(68))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 12)
                        if item.userOutcome != .unknown {
                            Text(item.userOutcome == .victory ? "胜利" : "失败")
                                .font(.system(size: 24, weight: .bold))
                        }
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .top) { artwork }
    }

    /// Spans the whole ticket so the torn edge can cut through the hero.
    private var artwork: some View {
        ZStack(alignment: .top) {
            field
            LinearGradient(colors: [.white.opacity(0.16), .clear], startPoint: .top, endPoint: .center)
            if let user {
                if let render = AssetLoader.shared.heroRenderImage(heroID: user.heroID) {
                    Image(nsImage: render)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 560, height: 560)
                        .offset(y: 14)
                } else if let portrait = AssetLoader.shared.heroVerticalImage(heroID: user.heroID) {
                    Image(nsImage: portrait)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 207, height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .offset(y: 96)
                }
            }
            VStack(spacing: 0) {
                LinearGradient(colors: [field.opacity(0.6), field.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 100)
                Spacer()
            }
            LinearGradient(
                stops: [
                    .init(color: field.opacity(0), location: 0.46),
                    .init(color: field.opacity(0.94), location: 0.68)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(width: Self.ticketWidth, height: Self.mainHeight + stubHeight, alignment: .top)
        .clipShape(part(.main))
    }

    // MARK: - Stub

    private var stub: some View {
        VStack(spacing: 14) {
            if let match = item.match {
                LineupView(match: match, heroWidth: 25, userWidth: 33, spacing: 2, scoreSize: 18)
            }
            if options.showItems, let user {
                HStack(spacing: 4) {
                    ForEach(Array(user.itemSlots.enumerated()), id: \.offset) { _, itemID in
                        ItemThumbView(itemID: itemID, width: 54)
                    }
                }
            }
            HStack(spacing: 10) {
                BrandMark(size: 13)
                if let match = item.match {
                    if options.showDate {
                        Text(ReplayFormatters.fullDate(match.startTime))
                    }
                    Text(match.formattedDuration)
                    Text(match.gameMode.zhLabel)
                }
                Spacer(minLength: 0)
                if options.showMatchID {
                    Text(verbatim: "#\(item.matchID)")
                }
            }
            .font(.system(size: 10.5))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .bottom) {
            Color.white
                .frame(width: Self.ticketWidth, height: Self.mainHeight + stubHeight)
                .clipShape(part(.stub))
        }
        .environment(\.colorScheme, .light)
    }
}

struct SharePosterModalView: View {
    let item: ReplayItem
    let onClose: () -> Void

    private enum Feedback { case copied, saved }

    @State private var options: SharePosterOptions
    @State private var feedback: Feedback?

    init(item: ReplayItem, onClose: @escaping () -> Void) {
        self.item = item
        self.onClose = onClose
        _options = State(initialValue: SharePosterOptions(customTitle: item.title ?? ""))
    }

    var body: some View {
        HStack(spacing: 0) {
            SharePosterCardView(item: item, options: options)
                .environment(\.colorScheme, .light)
                .frame(height: 662)
                .background(PassTheme.outcome(item.userOutcome).overlay(Color.black.opacity(0.42)).environment(\.colorScheme, .light))

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("标题").foregroundStyle(.secondary)
                    TextField("使用英雄名", text: $options.customTitle)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.large)
                }

                VStack(spacing: 12) {
                    toggle("装备", isOn: $options.showItems)
                    toggle("日期", isOn: $options.showDate)
                    toggle("比赛编号", isOn: $options.showMatchID)
                }
                .padding(.top, 22)

                Spacer()

                VStack(spacing: 8) {
                    Button { copyPosterImage() } label: {
                        Text(feedback == .copied ? "已复制" : "复制图片").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(FilledButtonStyle(tint: .accentColor))
                    .keyboardShortcut("c", modifiers: [.command, .shift])

                    Button { savePosterImage() } label: {
                        Text(feedback == .saved ? "已保存" : "保存 PNG…").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(FilledButtonStyle())
                    .keyboardShortcut("s")
                }
            }
            .font(.system(size: 13))
            .padding(20)
            .padding(.top, 20)
            .frame(width: 232)
        }
        .frame(height: 662)
        .background(PassTheme.panel)
        .onExitCommand(perform: onClose)
    }

    private func toggle(_ label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(label).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private func showFeedback(_ value: Feedback) {
        feedback = value
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if feedback == value { feedback = nil }
        }
    }

    @MainActor
    private func renderPosterPNG() -> (Data, NSImage)? {
        let renderer = ImageRenderer(
            content: SharePosterCardView(item: item, options: options).environment(\.colorScheme, .light)
        )
        renderer.scale = 3
        guard let cgImage = renderer.cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = rep.representation(using: .png, properties: [:]) else { return nil }
        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width / 3, height: cgImage.height / 3))
        return (pngData, nsImage)
    }

    @MainActor
    private func copyPosterImage() {
        guard let (pngData, nsImage) = renderPosterPNG() else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([nsImage])
        pb.setData(pngData, forType: .png)

        showFeedback(.copied)
    }

    @MainActor
    private func savePosterImage() {
        guard let (pngData, _) = renderPosterPNG() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        let safeTitle = options.customTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = safeTitle.isEmpty
            ? "dota2-replay-\(item.matchID).png"
            : "\(safeTitle)-\(item.matchID).png"

        if panel.runModal() == .OK, let dest = panel.url {
            do {
                try pngData.write(to: dest, options: .atomic)
                showFeedback(.saved)
            } catch {
                NSSound.beep()
            }
        }
    }
}
