import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let state = AppState()
    private let tracker = WindowTracker()
    private let overlay = OverlayController()
    private let hotKeyManager = HotKeyManager()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var trackingTimer: Timer?
    private var workspaceObserver: NSObjectProtocol?
    private var cancellables = Set<AnyCancellable>()
    private var lastSnapshot: FocusSnapshot?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupPopover()
        bindState()
        setupWorkspaceObserver()
        setupHotKey()

        refreshSnapshot()
        if state.isEnabled {
            startTracking()
            overlay.show()
        }
        updateStatusIcon()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopTracking()
        hotKeyManager.unregister()
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "Foco — Modo cine (⌃⌥⌘F)"
        }
        statusItem = item
    }

    private func setupPopover() {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let hosting = NSHostingController(
            rootView: MenuBarView(state: state) {
                NSApp.terminate(nil)
            }
        )
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        popover.contentSize = hosting.view.fittingSize
        self.popover = popover
    }

    private func bindState() {
        state.$isEnabled
            .removeDuplicates()
            .sink { [weak self] enabled in
                guard let self else { return }
                self.updateStatusIcon()
                if enabled {
                    self.refreshSnapshot(force: true)
                    self.startTracking()
                    self.overlay.show()
                } else {
                    self.stopTracking()
                    self.overlay.hide()
                }
            }
            .store(in: &cancellables)

        Publishers.CombineLatest(state.$dimMode, state.$theme)
            .sink { [weak self] dimMode, theme in
                guard let self else { return }
                self.overlay.update(
                    anchorWindowNumber: self.lastSnapshot?.anchorWindowNumber,
                    mode: dimMode,
                    theme: theme
                )
            }
            .store(in: &cancellables)
    }

    private func setupWorkspaceObserver() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshSnapshot(force: true)
            }
        }
    }

    private func setupHotKey() {
        hotKeyManager.registerDefaultHotKey { [weak self] in
            self?.state.toggle()
        }
    }

    private func startTracking() {
        stopTracking()
        let timer = Timer(timeInterval: 0.15, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshSnapshot(force: false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        trackingTimer = timer
    }

    private func stopTracking() {
        trackingTimer?.invalidate()
        trackingTimer = nil
    }

    private func refreshSnapshot(force: Bool = false) {
        let snapshot = tracker.captureSnapshot(backdropWindowNumbers: overlay.backdropWindowNumbers)

        let needsReorder = force || snapshot != lastSnapshot || !snapshot.isBackdropInPlace
        guard needsReorder else { return }
        lastSnapshot = snapshot

        overlay.update(
            anchorWindowNumber: snapshot.anchorWindowNumber,
            mode: state.dimMode,
            theme: state.theme,
            forceReorder: !snapshot.isBackdropInPlace || force
        )
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let symbolName = state.isEnabled ? "scope" : "viewfinder"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Foco")
        image?.isTemplate = true
        button.image = image
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        guard let popover else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            refreshSnapshot(force: true)
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
