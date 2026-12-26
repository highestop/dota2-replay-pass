import AppKit
import ReplayPassCore
import SwiftUI

struct PopoverRootView: View {
    @ObservedObject var viewModel: ReplayPassViewModel

    var body: some View {
        VStack(spacing: 0) {
            HeaderBarView(viewModel: viewModel)

            if let message = viewModel.errorMessage {
                errorBanner(message)
            }

            if viewModel.snapshot.items.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.snapshot.items) { item in
                            ReplayRowView(item: item, viewModel: viewModel)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
                .frame(maxHeight: max(220, viewModel.maximumPanelHeight - PassTheme.Panel.headerHeight))
            }
        }
        .frame(width: PassTheme.Panel.width)
        .background(PassTheme.panel)
        .overlay(alignment: .bottom) {
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PassTheme.panel)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.primary))
                    .padding(.bottom, 14)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: viewModel.toastMessage)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(PassTheme.warning)
            Text(message).lineLimit(2)
            Spacer()
            IconButton(symbol: "xmark", help: "关闭") { viewModel.errorMessage = nil }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            BrandMark(size: 34).foregroundStyle(.tertiary)
            Text("还没有本地录像")
                .font(.system(size: 13, weight: .medium))
            Text("在 Dota 2 中下载录像后，会自动出现在这里。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .padding(.bottom, 24)
    }
}
