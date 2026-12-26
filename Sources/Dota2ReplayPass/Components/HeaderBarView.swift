import AppKit
import ReplayPassCore
import SwiftUI

struct HeaderBarView: View {
    @ObservedObject var viewModel: ReplayPassViewModel

    var body: some View {
        HStack(spacing: 10) {
            BrandMark(size: 18)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(viewModel.snapshot.items.count)")
                    .font(PassTheme.numerals(20))
                Text(ReplayFormatters.byteCount(viewModel.snapshot.totalSizeBytes))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .help("录像数量与占用空间")

            Spacer()

            HStack(spacing: 4) {
                IconButton(symbol: "arrow.clockwise", help: "刷新") { viewModel.refresh() }
                IconButton(symbol: "folder", help: "打开录像目录") { viewModel.openReplaysDirectory() }
                IconButton(symbol: "power", help: "退出") { NSApp.terminate(nil) }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(height: PassTheme.Panel.headerHeight)
    }
}
