import AppKit
import ReplayPassCore
import SwiftUI

struct HeaderBarView: View {
    @ObservedObject var viewModel: ReplayPassViewModel

    var body: some View {
        HStack(spacing: 10) {
            BrandMark(size: 18)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(viewModel.snapshot.items.count)")
                    .font(PassTheme.font(23))
                Text(ReplayFormatters.byteCount(viewModel.snapshot.totalSizeBytes))
                    .font(PassTheme.font(14))
                    .foregroundStyle(.secondary)
            }
            .help("Replays and disk space used")

            Spacer()

            HStack(spacing: 4) {
                IconButton(icon: .refresh, help: "Refresh") { viewModel.refresh() }
                IconButton(icon: .folder, help: "Open Replays Folder") { viewModel.openReplaysDirectory() }
                IconButton(icon: .quit, help: "Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(height: PassTheme.Panel.headerHeight)
    }
}
