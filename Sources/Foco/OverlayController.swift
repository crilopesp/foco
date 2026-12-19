import AppKit

@MainActor
final class OverlayController {
    private struct Backdrop {
        let window: NSWindow
        let blurView: NSVisualEffectView
        let tintView: NSView
    }

    private var backdrops: [CGDirectDisplayID: Backdrop] = [:]
    private var screenObserver: NSObjectProtocol?
    private var themeObserver: NSObjectProtocol?
    private var isVisible = false
    private var currentMode: DimMode = .medio
    private var currentTheme: BackdropTheme = .sistema
    private var currentAnchorWindowNumber: Int?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.rebuildScreensIfNeeded()
            }
        }
        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.applyMode()
            }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let themeObserver {
            DistributedNotificationCenter.default().removeObserver(themeObserver)
        }
    }

    func show() {
        ensureBackdropsExist()
        isVisible = true
        applyMode()
        orderBackdrops()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            for backdrop in backdrops.values {
                backdrop.window.animator().alphaValue = 1.0
            }
        }
    }

    func hide() {
        isVisible = false
        let windows = backdrops.values.map(\.window)
        guard !windows.isEmpty else { return }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            for window in windows {
                window.animator().alphaValue = 0.0
            }
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.isVisible else { return }
                for backdrop in self.backdrops.values {
                    backdrop.window.orderOut(nil)
                }
            }
        })
    }

    var backdropWindowNumbers: Set<Int> {
        Set(backdrops.values.map { $0.window.windowNumber })
    }

    func update(anchorWindowNumber: Int?, mode: DimMode, theme: BackdropTheme, forceReorder: Bool = false) {
        let appearanceChanged = mode != currentMode || theme != currentTheme
        let anchorChanged = anchorWindowNumber != currentAnchorWindowNumber

        currentMode = mode
        currentTheme = theme
        currentAnchorWindowNumber = anchorWindowNumber

        guard isVisible else { return }
        ensureBackdropsExist()

        if appearanceChanged {
            applyMode()
        }
        if anchorChanged || forceReorder {
            orderBackdrops()
        }
    }

    /// Covers the entire screen including the Dock and menu bar area.
    private func backdropFrame(for screen: NSScreen) -> NSRect {
        return screen.frame
    }

    private func applyMode() {
        let appearance = currentTheme.nsAppearance
        let isDark = currentTheme.resolvesToDark()
        let tintColor = currentMode.tintColor(isDark: isDark).cgColor
        let usesBlur = currentMode.usesBlur
        let material = currentMode.material

        for backdrop in backdrops.values {
            backdrop.blurView.appearance = appearance
            backdrop.blurView.material = material
            backdrop.blurView.alphaValue = usesBlur ? 1.0 : 0.0
            backdrop.blurView.isHidden = !usesBlur
            backdrop.tintView.layer?.backgroundColor = tintColor
        }
    }

    private func orderBackdrops() {
        for backdrop in backdrops.values {
            if let anchor = currentAnchorWindowNumber {
                backdrop.window.order(.below, relativeTo: anchor)
            } else {
                backdrop.window.orderFrontRegardless()
            }
        }
    }

    private func rebuildScreensIfNeeded() {
        let activeIDs = Set(NSScreen.screens.compactMap(displayID(for:)))

        for (id, backdrop) in backdrops where !activeIDs.contains(id) {
            backdrop.window.orderOut(nil)
            backdrop.window.close()
            backdrops.removeValue(forKey: id)
        }

        ensureBackdropsExist()

        for screen in NSScreen.screens {
            guard let id = displayID(for: screen), let backdrop = backdrops[id] else { continue }
            let targetFrame = backdropFrame(for: screen)
            backdrop.window.setFrame(targetFrame, display: true)
            let bounds = NSRect(origin: .zero, size: targetFrame.size)
            backdrop.blurView.frame = bounds
            backdrop.tintView.frame = bounds
        }

        applyMode()
        if isVisible {
            orderBackdrops()
        }
    }

    private func ensureBackdropsExist() {
        for screen in NSScreen.screens {
            guard let id = displayID(for: screen) else { continue }
            let targetFrame = backdropFrame(for: screen)
            if let existing = backdrops[id] {
                if existing.window.frame != targetFrame {
                    existing.window.setFrame(targetFrame, display: true)
                    let bounds = NSRect(origin: .zero, size: targetFrame.size)
                    existing.blurView.frame = bounds
                    existing.tintView.frame = bounds
                }
                continue
            }

            let window = NSWindow(
                contentRect: targetFrame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.isReleasedWhenClosed = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.level = .normal
            window.collectionBehavior = [
                .canJoinAllSpaces,
                .fullScreenAuxiliary,
                .stationary,
                .ignoresCycle
            ]
            window.alphaValue = isVisible ? 1.0 : 0.0

            let bounds = NSRect(origin: .zero, size: targetFrame.size)
            let container = NSView(frame: bounds)
            container.autoresizingMask = [.width, .height]

            let blurView = NSVisualEffectView(frame: bounds)
            blurView.autoresizingMask = [.width, .height]
            blurView.blendingMode = .behindWindow
            blurView.state = .active
            blurView.appearance = currentTheme.nsAppearance
            blurView.material = currentMode.material
            blurView.alphaValue = currentMode.usesBlur ? 1.0 : 0.0
            blurView.isHidden = !currentMode.usesBlur

            let tintView = NSView(frame: bounds)
            tintView.autoresizingMask = [.width, .height]
            tintView.wantsLayer = true
            tintView.layer?.backgroundColor = currentMode.tintColor(isDark: currentTheme.resolvesToDark()).cgColor

            container.addSubview(blurView)
            container.addSubview(tintView)
            window.contentView = container

            backdrops[id] = Backdrop(window: window, blurView: blurView, tintView: tintView)
        }
    }

    private func displayID(for screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
