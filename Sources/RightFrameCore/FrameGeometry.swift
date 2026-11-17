import CoreGraphics

/// Pure geometry helpers so the coordinate math can be unit-tested without a GUI.
public enum FrameGeometry {
    /// Builds a positive-size rectangle from two drag points (any drag direction).
    public static func normalizedRect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    /// Constrains a drag end point so the resulting rectangle is a square.
    /// The sign of the original delta is preserved.
    public static func squareEnd(from start: CGPoint, to end: CGPoint) -> CGPoint {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let side = max(abs(dx), abs(dy))
        return CGPoint(
            x: start.x + (dx < 0 ? -side : side),
            y: start.y + (dy < 0 ? -side : side)
        )
    }

    public static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }

    /// Returns the visible part of `rect` inside `bounds`, or nil when they do not overlap.
    public static func intersection(_ rect: CGRect, with bounds: CGRect) -> CGRect? {
        let result = rect.intersection(bounds)
        guard !result.isNull, result.width > 0, result.height > 0 else { return nil }
        return result
    }

    /// Samples a rounded-rectangle outline (clockwise, starting at the top-left arc end).
    /// The result is used to paint a flowing rainbow along the frame's stroke.
    public static func roundedRectOutline(
        rect: CGRect,
        cornerRadius: CGFloat,
        step: CGFloat = 6
    ) -> [CGPoint] {
        guard rect.width > 0, rect.height > 0, step > 0 else { return [] }

        let radius = max(0, min(cornerRadius, min(rect.width, rect.height) / 2))
        let minX = rect.minX
        let maxX = rect.maxX
        let minY = rect.minY
        let maxY = rect.maxY
        let stride = max(step, 1)

        var points: [CGPoint] = []

        func append(_ point: CGPoint) {
            if let last = points.last, hypot(point.x - last.x, point.y - last.y) < 0.01 {
                return
            }
            points.append(point)
        }

        func line(_ start: CGPoint, _ end: CGPoint) {
            let length = hypot(end.x - start.x, end.y - start.y)
            let count = max(1, Int(ceil(length / stride)))
            for index in 0...count {
                let t = CGFloat(index) / CGFloat(count)
                append(CGPoint(
                    x: start.x + (end.x - start.x) * t,
                    y: start.y + (end.y - start.y) * t
                ))
            }
        }

        func arc(center: CGPoint, start: CGFloat, end: CGFloat) {
            guard radius > 0 else { return }
            let length = abs(end - start) * radius
            let count = max(1, Int(ceil(length / stride)))
            for index in 0...count {
                let t = CGFloat(index) / CGFloat(count)
                let angle = start + (end - start) * t
                append(CGPoint(
                    x: center.x + radius * cos(angle),
                    y: center.y + radius * sin(angle)
                ))
            }
        }

        append(CGPoint(x: minX + radius, y: minY))
        line(CGPoint(x: minX + radius, y: minY), CGPoint(x: maxX - radius, y: minY))
        arc(center: CGPoint(x: maxX - radius, y: minY + radius), start: -.pi / 2, end: 0)
        line(CGPoint(x: maxX, y: minY + radius), CGPoint(x: maxX, y: maxY - radius))
        arc(center: CGPoint(x: maxX - radius, y: maxY - radius), start: 0, end: .pi / 2)
        line(CGPoint(x: maxX - radius, y: maxY), CGPoint(x: minX + radius, y: maxY))
        arc(center: CGPoint(x: minX + radius, y: maxY - radius), start: .pi / 2, end: .pi)
        line(CGPoint(x: minX, y: maxY - radius), CGPoint(x: minX, y: minY + radius))
        arc(center: CGPoint(x: minX + radius, y: minY + radius), start: .pi, end: 3 * .pi / 2)

        return points
    }

    /// Converts a Quartz global rectangle (origin at the top-left of the primary display,
    /// y grows downward) into the flipped view coordinates of an overlay window that
    /// exactly covers `screenFrame` (AppKit coordinates, origin bottom-left).
    public static func viewRect(
        forGlobalRect globalRect: CGRect,
        screenFrame: CGRect,
        primaryHeight: CGFloat
    ) -> CGRect {
        let x = globalRect.minX - screenFrame.minX
        // AppKit y of the rect's top edge, then mirrored into the flipped overlay view.
        let topInAppKit = primaryHeight - globalRect.minY
        let y = screenFrame.maxY - topInAppKit
        return CGRect(x: x, y: y, width: globalRect.width, height: globalRect.height)
    }
}
