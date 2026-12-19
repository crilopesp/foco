import AppKit
import CoreGraphics

struct FocusSnapshot: Equatable {
    let targetPID: pid_t?
    /// Window ID (`kCGWindowNumber`) of the lowest window in the active app's frontmost contiguous stack.
    /// The backdrop sheet is ordered directly `.below` this window, covering every other app behind it.
    let anchorWindowNumber: Int?
    /// Whether our backdrop window is already ordered immediately below `anchorWindowNumber`.
    let isBackdropInPlace: Bool
}

final class WindowTracker {
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    private var lastNonSelfPID: pid_t?

    func captureSnapshot(backdropWindowNumbers: Set<Int>) -> FocusSnapshot {
        guard let pid = resolveFrontmostPID() else {
            return FocusSnapshot(targetPID: nil, anchorWindowNumber: nil, isBackdropInPlace: false)
        }
        let result = findFrontStackAnchor(for: pid, backdropWindowNumbers: backdropWindowNumbers)
        return FocusSnapshot(
            targetPID: pid,
            anchorWindowNumber: result.anchor,
            isBackdropInPlace: result.isBackdropInPlace
        )
    }

    private func resolveFrontmostPID() -> pid_t? {
        if let front = NSWorkspace.shared.frontmostApplication {
            let pid = front.processIdentifier
            if pid != ownPID {
                lastNonSelfPID = pid
                return pid
            }
        }
        if let lastPID = lastNonSelfPID,
           let running = NSRunningApplication(processIdentifier: lastPID),
           !running.isTerminated {
            return lastPID
        }
        return nil
    }

    /// `CGWindowListCopyWindowInfo` returns windows ordered front-to-back.
    /// We find the first contiguous run of visible normal-layer windows belonging to `pid`
    /// and stop as soon as we encounter a visible normal-layer window of any other app.
    private func findFrontStackAnchor(
        for pid: pid_t,
        backdropWindowNumbers: Set<Int>
    ) -> (anchor: Int?, isBackdropInPlace: Bool) {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return (nil, false)
        }

        let minWidth: CGFloat = 100
        let minHeight: CGFloat = 80
        var anchor: Int?
        var isBackdropInPlace = false

        for info in infoList {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t else {
                continue
            }

            let layer = info[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 else {
                continue
            }

            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1.0
            guard alpha > 0.05 else {
                continue
            }

            if let isOnscreen = info[kCGWindowIsOnscreen as String] as? Bool, !isOnscreen {
                continue
            }

            guard let windowNumber = info[kCGWindowNumber as String] as? Int else {
                continue
            }

            if ownerPID == ownPID {
                if anchor != nil, backdropWindowNumbers.contains(windowNumber) {
                    isBackdropInPlace = true
                    break
                }
                continue
            }

            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  cgRect.width >= minWidth,
                  cgRect.height >= minHeight else {
                continue
            }

            if ownerPID == pid {
                anchor = windowNumber
            } else if anchor != nil {
                // Hit a visible window belonging to a different app before seeing our backdrop!
                break
            }
        }

        return (anchor, isBackdropInPlace)
    }
}
