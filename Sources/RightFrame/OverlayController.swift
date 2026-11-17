import AppKit
import QuartzCore
import RightFrameCore

/// Owns one transparent, click-through overlay window per display and renders the
/// current frame rectangle on all of them (a frame can span multiple displays).
final class OverlayController {
    private var windows: [CGDirectDisplayID: OverlayWindow] = [:]
    private var settings: Settings?
    private var fadeWorkItem: DispatchWorkItem?
    private var rainbowTimer: Timer?
    private var rainbowPhase: CGFloat = 0
    private var generation = 0
    private var lastRect: CGRect?

    private(set) var hasVisibleFrame = false

    func attach(settings: Settings) {
        self.settings = settings
    }

    private var style: FrameStyle {
        FrameStyle(
            color: settings?.color.color ?? .systemRed,
            isRainbow: settings?.color.isRainbow ?? false,
            lineWidth: settings?.lineWidth ?? 4,
            cornerRadius: settings?.cornerRadius ?? 14,
            dimOutside: settings?.dimOutside ?? false
        )
    }

    func contains(_ quartzPoint: CGPoint) -> Bool {
        lastRect?.contains(quartzPoint) ?? false
    }

    /// Updates the visible frame without scheduling a fade-out (used while dragging).
    func update(rect: CGRect) {
        generation += 1
        fadeWorkItem?.cancel()
        fadeWorkItem = nil
        lastRect = rect
        display(rect)
    }

    /// Renders the final frame and fades it out after `duration` seconds.
    /// A duration of 0 keeps the frame until the user presses Esc.
    func finish(rect: CGRect, duration: TimeInterval) {
        update(rect: rect)
        guard hasVisibleFrame, duration > 0 else { return }

        let expectedGeneration = generation
        let item = DispatchWorkItem { [weak self] in
            self?.fadeOut(generation: expectedGeneration)
        }
        fadeWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: item)
    }

    func present(rect: CGRect, duration: TimeInterval) {
        finish(rect: rect, duration: duration)
    }

    func refreshStyle() {
        guard hasVisibleFrame else {
            syncRainbowTimer()
            return
        }
        for window in windows.values {
            window.overlayView.style = style
            window.overlayView.needsDisplay = true
        }
        syncRainbowTimer()
    }

    func clear() {
        generation += 1
        fadeWorkItem?.cancel()
        fadeWorkItem = nil
        lastRect = nil
        hideAll()
    }

    /// Called when displays are added, removed, or rearranged.
    func rebuildWindows() {
        let rect = lastRect
        let wasVisible = hasVisibleFrame
        hideAll()
        for window in windows.values {
            window.orderOut(nil)
        }
        windows.removeAll()
        if wasVisible, let rect {
            display(rect)
        }
    }

    private func display(_ rect: CGRect) {
        ensureWindows()

        guard let primary = NSScreen.screens.first else { return }
        let primaryHeight = primary.frame.maxY
        var visible = false

        for screen in NSScreen.screens {
            guard let window = windows[screen.displayID] else { continue }

            let screenInQuartz = CGRect(
                x: screen.frame.minX,
                y: primaryHeight - screen.frame.maxY,
                width: screen.frame.width,
                height: screen.frame.height
            )

            guard let clipped = FrameGeometry.intersection(rect, with: screenInQuartz),
                  clipped.width >= 1,
                  clipped.height >= 1 else {
                window.orderOut(nil)
                continue
            }

            window.overlayView.frameRect = FrameGeometry.viewRect(
                forGlobalRect: clipped,
                screenFrame: screen.frame,
                primaryHeight: primaryHeight
            )
            window.overlayView.style = style
            window.overlayView.rainbowPhase = rainbowPhase
            window.alphaValue = 1
            window.orderFrontRegardless()
            visible = true
        }

        hasVisibleFrame = visible
        syncRainbowTimer()
    }

    private func ensureWindows() {
        var seen = Set<CGDirectDisplayID>()

        for screen in NSScreen.screens {
            let id = screen.displayID
            seen.insert(id)

            if let window = windows[id] {
                if window.frame != screen.frame {
                    window.setFrame(screen.frame, display: true)
                }
            } else {
                let window = OverlayWindow(screen: screen)
                window.overlayView.style = style
                windows[id] = window
            }
        }

        let stale = windows.keys.filter { !seen.contains($0) }
        for id in stale {
            windows[id]?.orderOut(nil)
            windows.removeValue(forKey: id)
        }
    }

    private func fadeOut(generation: Int) {
        guard generation == self.generation, hasVisibleFrame else { return }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            for window in windows.values {
                window.animator().alphaValue = 0
            }
        } completionHandler: { [weak self] in
            guard let self, generation == self.generation else { return }
            self.hideAll()
            self.lastRect = nil
        }
    }

    private func hideAll() {
        for window in windows.values {
            window.orderOut(nil)
            window.alphaValue = 1
        }
        hasVisibleFrame = false
        syncRainbowTimer()
    }

    private func syncRainbowTimer() {
        let shouldAnimate = hasVisibleFrame && style.isRainbow

        if shouldAnimate, rainbowTimer == nil {
            let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.rainbowPhase += 0.008
                if self.rainbowPhase >= 1 {
                    self.rainbowPhase -= 1
                }
                for window in self.windows.values where window.overlayView.frameRect != nil {
                    window.overlayView.rainbowPhase = self.rainbowPhase
                }
            }
            timer.tolerance = 0.005
            RunLoop.main.add(timer, forMode: .common)
            rainbowTimer = timer
        } else if !shouldAnimate, let timer = rainbowTimer {
            timer.invalidate()
            rainbowTimer = nil
        }
    }
}
