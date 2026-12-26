import AppKit
import ReplayPassCore
import SwiftUI

@main
struct Dota2ReplayPassMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = ReplayPassAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class ReplayPassAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private let viewModel = ReplayPassViewModel()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var shareWindow: NSWindow?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        viewModel.onRequestSharePoster = { [weak self] item in
            self?.presentSharePosterWindow(for: item)
        }

        setupStatusItem()
        setupPopover()
        viewModel.refresh()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }

        button.image = BrandMark.menuBarImage()
        button.toolTip = "Dota 2 Replay Pass"
        button.setAccessibilityLabel("Dota 2 Replay Pass")
        button.target = self
        button.action = #selector(togglePopover)
    }

    private func setupPopover() {
        popover.behavior = .applicationDefined
        popover.delegate = self

        let rootView = PopoverRootView(viewModel: viewModel)
        let controller = NSHostingController(rootView: rootView)
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if popover.isShown {
            popover.performClose(nil)
        } else {
            updatePanelHeightLimit()
            viewModel.refresh()
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            paintPopoverBackground()
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if popover.isShown {
            updatePanelHeightLimit()
        }
    }

    private func updatePanelHeightLimit() {
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        let limit = min(
            PassTheme.Panel.maxDefaultHeight,
            max(320, screen.visibleFrame.height - PassTheme.Panel.screenMargin)
        )
        if viewModel.maximumPanelHeight != limit {
            viewModel.maximumPanelHeight = limit
        }
    }

    func popoverDidShow(_ notification: Notification) {
        guard globalClickMonitor == nil, localClickMonitor == nil else { return }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            guard let self else { return }
            if self.shareWindow?.isVisible == true { return }
            self.popover.performClose(nil)
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            guard let self, self.popover.isShown else { return event }
            if let shareWin = self.shareWindow, event.window === shareWin {
                return event
            }
            if event.window !== self.statusItem.button?.window, !self.belongsToPanel(event.window) {
                self.popover.performClose(nil)
            }
            return event
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let g = globalClickMonitor {
            NSEvent.removeMonitor(g)
            globalClickMonitor = nil
        }
        if let l = localClickMonitor {
            NSEvent.removeMonitor(l)
            localClickMonitor = nil
        }
    }

    /// Ensures the popover background is opaque for clean window-region screenshots in Light & Dark modes.
    private func paintPopoverBackground() {
        guard let frameView = popover.contentViewController?.view.window?.contentView?.superview,
              !frameView.subviews.contains(where: { $0 is OpaquePopoverBackgroundView }) else { return }
        let background = OpaquePopoverBackgroundView(frame: frameView.bounds)
        background.autoresizingMask = [.width, .height]
        frameView.addSubview(background, positioned: .below, relativeTo: nil)
    }

    private func belongsToPanel(_ candidate: NSWindow?) -> Bool {
        guard let panel = popover.contentViewController?.view.window else { return false }
        var window = candidate
        while let current = window {
            if current === panel { return true }
            window = current.parent ?? current.sheetParent
        }
        return false
    }

    private func presentSharePosterWindow(for item: ReplayItem) {
        let modal = SharePosterModalView(item: item) { [weak self] in
            self?.shareWindow?.close()
        }
        let host = NSHostingController(rootView: modal)
        // The poster runs under the transparent title bar, so its inset must not add height.
        host.safeAreaRegions = []

        let window = shareWindow ?? makeShareWindow()
        shareWindow = window
        window.contentViewController = host
        window.setContentSize(host.view.fittingSize)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeShareWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = String(localized: "Share Poster")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }
}

private final class OpaquePopoverBackgroundView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor(PassTheme.panel).setFill()
        bounds.fill()
    }
}
