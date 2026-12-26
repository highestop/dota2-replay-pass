import AppKit
import Foundation
import ReplayPassCore

@MainActor
final class ReplayPassViewModel: ObservableObject {
    @Published var snapshot: ReplaySnapshot = .empty
    @Published var isLoading: Bool = false
    @Published var toastMessage: String?
    @Published var errorMessage: String?
    @Published var maximumPanelHeight: CGFloat = PassTheme.Panel.maxDefaultHeight

    var onRequestSharePoster: ((ReplayItem) -> Void)?

    private let store: ReplayStore
    private var toastTask: Task<Void, Never>?

    init(store: ReplayStore = ReplayStore()) {
        self.store = store
    }

    func refresh() {
        isLoading = true
        errorMessage = nil
        let storeRef = self.store
        Task.detached(priority: .userInitiated) {
            let scanned = storeRef.scan()
            await MainActor.run {
                self.snapshot = scanned
                self.isLoading = false
            }
        }
    }

    func saveTitle(for item: ReplayItem, newTitle: String) {
        errorMessage = nil
        do {
            _ = try store.updateTitle(for: item, newTitle: newTitle)
            let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            showToast(trimmed.isEmpty ? String(localized: "Name cleared") : String(localized: "Name saved"))
            refresh()
        } catch {
            errorMessage = String(localized: "Could not rename this replay. \(error.localizedDescription)")
        }
    }

    func deleteReplay(_ item: ReplayItem) {
        errorMessage = nil
        do {
            try store.deleteReplayFile(for: item)
            showToast(String(localized: "\(item.fileName) moved to Trash"))
            refresh()
        } catch {
            errorMessage = String(localized: "Could not move this replay to the Trash. \(error.localizedDescription)")
        }
    }

    func revealInFinder(_ item: ReplayItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.fileURL])
    }

    func openReplaysDirectory() {
        guard let dir = snapshot.replaysDirectory else { return }
        NSWorkspace.shared.open(dir)
    }

    func copyMatchID(_ item: ReplayItem) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString("\(item.matchID)", forType: .string)
        showToast(String(localized: "Copied #\(String(item.matchID))"))
    }

    func openSharePoster(for item: ReplayItem) {
        onRequestSharePoster?(item)
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }
}

enum ReplayFormatters {
    static func byteCount(_ bytes: Int64) -> String {
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1024 {
            return String(format: "%.2f GB", mb / 1024.0)
        }
        return String(format: "%.1f MB", mb)
    }

    private static let full = formatter("yyyy年M月d日 HH:mm", "MMM d, yyyy, HH:mm")
    private static let currentYear = formatter("M月d日 HH:mm", "MMM d, HH:mm")
    private static let otherYear = formatter("yyyy年M月d日", "MMM d, yyyy")

    private static func formatter(_ chinese: String, _ english: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.locale
        formatter.dateFormat = AppLanguage.isChinese ? chinese : english
        return formatter
    }

    /// Fits the list: the year replaces the time for matches from previous years.
    static func shortDate(_ date: Date) -> String {
        let isCurrentYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
        return (isCurrentYear ? currentYear : otherYear).string(from: date)
    }

    static func fullDate(_ date: Date) -> String {
        full.string(from: date)
    }
}
