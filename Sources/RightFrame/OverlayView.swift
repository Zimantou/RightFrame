import AppKit
import RightFrameCore

struct FrameStyle {
    var color: NSColor = .systemRed
    var isRainbow: Bool = false
    var lineWidth: CGFloat = 4
    var cornerRadius: CGFloat = 14
    var dimOutside: Bool = false
}

final class OverlayView: NSView {
    var frameRect: CGRect? {
        didSet { needsDisplay = true }
    }

    var style = FrameStyle() {
        didSet { needsDisplay = true }
    }

    var rainbowPhase: CGFloat = 0 {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let rect = frameRect, rect.width > 0.5, rect.height > 0.5 else { return }

        let radius = max(0, min(style.cornerRadius, min(rect.width, rect.height) / 2))

        if style.dimOutside {
            let mask = NSBezierPath(rect: bounds)
            mask.append(NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius))
            mask.windingRule = .evenOdd
            NSColor.black.withAlphaComponent(0.3).setFill()
            mask.fill()
        }

        let outline = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        outline.lineJoinStyle = .round

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = .zero
        shadow.set()

        // White halo keeps the frame readable on both light and dark content.
        outline.lineWidth = style.lineWidth + 2
        NSColor.white.withAlphaComponent(0.85).setStroke()
        outline.stroke()
        NSGraphicsContext.restoreGraphicsState()

        if style.isRainbow {
            drawRainbow(rect: rect, cornerRadius: radius)
        } else {
            outline.lineWidth = style.lineWidth
            style.color.setStroke()
            outline.stroke()
        }
    }

    private func drawRainbow(rect: CGRect, cornerRadius: CGFloat) {
        // Keep the number of stroked segments bounded on very large frames.
        let perimeter = 2 * (rect.width + rect.height)
        let step = max(5, perimeter / 800)

        let points = FrameGeometry.roundedRectOutline(
            rect: rect,
            cornerRadius: cornerRadius,
            step: step
        )
        guard points.count > 1, let context = NSGraphicsContext.current?.cgContext else { return }

        context.setLineWidth(style.lineWidth)
        context.setLineCap(.round)

        let segmentCount = CGFloat(points.count - 1)
        for index in 0..<(points.count - 1) {
            var hue = CGFloat(index) / segmentCount + rainbowPhase
            hue = hue.truncatingRemainder(dividingBy: 1)
            if hue < 0 { hue += 1 }

            let color = NSColor(hue: hue, saturation: 0.9, brightness: 1.0, alpha: 1.0)
            context.setStrokeColor(color.cgColor)
            context.move(to: points[index])
            context.addLine(to: points[index + 1])
            context.strokePath()
        }
    }
}
