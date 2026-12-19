import AppKit
import QuartzCore

@MainActor
final class OverlayController {
    private struct Backdrop {
        let window: NSWindow
        let backdropLayer: CALayer?
    }

    private var backdrops: [CGDirectDisplayID: Backdrop] = [:]
    private var screenObserver: NSObjectProtocol?
    private var isVisible = false
    private var currentMode: DimMode = .medio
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
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    func show() {
        ensureBackdropsExist()
        isVisible = true
        applyBlur()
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

    func update(anchorWindowNumber: Int?, mode: DimMode, forceReorder: Bool = false) {
        let modeChanged = mode != currentMode
        let anchorChanged = anchorWindowNumber != currentAnchorWindowNumber

        currentMode = mode
        currentAnchorWindowNumber = anchorWindowNumber

        guard isVisible else { return }
        ensureBackdropsExist()

        if modeChanged {
            applyBlur()
        }
        if anchorChanged || forceReorder {
            orderBackdrops()
        }
    }

    /// Covers the entire screen including the Dock and menu bar area.
    private func backdropFrame(for screen: NSScreen) -> NSRect {
        return screen.frame
    }

    private func makeGaussianBlurFilter(radius: Double) -> NSObject? {
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type else {
            return nil
        }
        let selector = NSSelectorFromString("filterWithType:")
        guard let filter = filterClass.perform(selector, with: "gaussianBlur")?.takeUnretainedValue() as? NSObject else {
            return nil
        }
        filter.setValue(radius, forKey: "inputRadius")
        filter.setValue(true, forKey: "inputNormalizeEdges")
        return filter
    }

    private func applyBlur() {
        guard let filter = makeGaussianBlurFilter(radius: currentMode.blurRadius) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for backdrop in backdrops.values {
            backdrop.backdropLayer?.filters = [filter]
        }
        CATransaction.commit()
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
            backdrop.backdropLayer?.frame = CGRect(origin: .zero, size: targetFrame.size)
        }

        applyBlur()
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
                    existing.backdropLayer?.frame = CGRect(origin: .zero, size: targetFrame.size)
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
            let contentView = NSView(frame: bounds)
            contentView.autoresizingMask = [.width, .height]
            contentView.wantsLayer = true
            contentView.layer?.backgroundColor = NSColor.clear.cgColor

            var backdropLayer: CALayer?
            if let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type {
                let layer = backdropClass.init()
                layer.frame = bounds
                layer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
                layer.setValue(true, forKey: "windowServerAware")
                if let filter = makeGaussianBlurFilter(radius: currentMode.blurRadius) {
                    layer.filters = [filter]
                }
                contentView.layer?.addSublayer(layer)
                backdropLayer = layer
            }

            window.contentView = contentView
            backdrops[id] = Backdrop(window: window, backdropLayer: backdropLayer)
        }
    }

    private func displayID(for screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
