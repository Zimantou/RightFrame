import XCTest
@testable import RightFrameCore

final class FrameGeometryTests: XCTestCase {
    func testNormalizedRectHandlesReverseDrag() {
        let rect = FrameGeometry.normalizedRect(
            from: CGPoint(x: 300, y: 200),
            to: CGPoint(x: 100, y: 50)
        )
        XCTAssertEqual(rect, CGRect(x: 100, y: 50, width: 200, height: 150))
    }

    func testNormalizedRectZeroSize() {
        let rect = FrameGeometry.normalizedRect(from: .zero, to: .zero)
        XCTAssertEqual(rect, .zero)
    }

    func testSquareEndUsesLongestSide() {
        let end = FrameGeometry.squareEnd(
            from: CGPoint(x: 10, y: 10),
            to: CGPoint(x: 110, y: 40)
        )
        XCTAssertEqual(end, CGPoint(x: 110, y: 110))
    }

    func testSquareEndPreservesNegativeDirection() {
        let end = FrameGeometry.squareEnd(
            from: CGPoint(x: 100, y: 100),
            to: CGPoint(x: 40, y: 70)
        )
        XCTAssertEqual(end, CGPoint(x: 40, y: 40))
    }

    func testDistance() {
        XCTAssertEqual(
            FrameGeometry.distance(CGPoint(x: 0, y: 0), CGPoint(x: 3, y: 4)),
            5,
            accuracy: 0.0001
        )
    }

    func testIntersectionClipsToScreen() {
        let rect = CGRect(x: -50, y: -50, width: 200, height: 200)
        let screen = CGRect(x: 0, y: 0, width: 100, height: 100)
        XCTAssertEqual(
            FrameGeometry.intersection(rect, with: screen),
            CGRect(x: 0, y: 0, width: 100, height: 100)
        )
    }

    func testIntersectionReturnsNilWhenDisjoint() {
        XCTAssertNil(
            FrameGeometry.intersection(
                CGRect(x: 200, y: 200, width: 10, height: 10),
                with: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
    }

    func testViewRectOnPrimaryScreen() {
        let view = FrameGeometry.viewRect(
            forGlobalRect: CGRect(x: 100, y: 50, width: 200, height: 100),
            screenFrame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            primaryHeight: 1440
        )
        XCTAssertEqual(view, CGRect(x: 100, y: 50, width: 200, height: 100))
    }

    func testViewRectOnScreenAbovePrimary() {
        // Screen sits above the primary: AppKit y 1440...2520, Quartz y -1080...0.
        let view = FrameGeometry.viewRect(
            forGlobalRect: CGRect(x: 10, y: -1000, width: 300, height: 200),
            screenFrame: CGRect(x: 0, y: 1440, width: 1920, height: 1080),
            primaryHeight: 1440
        )
        XCTAssertEqual(view, CGRect(x: 10, y: 80, width: 300, height: 200))
    }

    func testViewRectOnScreenToTheRight() {
        // Secondary display aligned with the bottom of a 1440pt-tall primary:
        // its top edge is Quartz y = 360.
        let view = FrameGeometry.viewRect(
            forGlobalRect: CGRect(x: 2700, y: 500, width: 100, height: 50),
            screenFrame: CGRect(x: 2560, y: 0, width: 1920, height: 1080),
            primaryHeight: 1440
        )
        XCTAssertEqual(view, CGRect(x: 140, y: 140, width: 100, height: 50))
    }

    func testRoundedRectOutlineStaysInsideRect() {
        let rect = CGRect(x: 10, y: 20, width: 400, height: 200)
        let points = FrameGeometry.roundedRectOutline(rect: rect, cornerRadius: 14, step: 5)

        XCTAssertGreaterThan(points.count, 100)
        for point in points {
            XCTAssertGreaterThanOrEqual(point.x, rect.minX - 0.01)
            XCTAssertLessThanOrEqual(point.x, rect.maxX + 0.01)
            XCTAssertGreaterThanOrEqual(point.y, rect.minY - 0.01)
            XCTAssertLessThanOrEqual(point.y, rect.maxY + 0.01)
        }
    }

    func testRoundedRectOutlineClampsRadius() {
        let rect = CGRect(x: 0, y: 0, width: 40, height: 30)
        let points = FrameGeometry.roundedRectOutline(rect: rect, cornerRadius: 100, step: 4)
        XCTAssertFalse(points.isEmpty)
        for point in points {
            XCTAssertTrue(rect.insetBy(dx: -0.01, dy: -0.01).contains(point))
        }
    }

    func testRoundedRectOutlineWithZeroRadius() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 50)
        let points = FrameGeometry.roundedRectOutline(rect: rect, cornerRadius: 0, step: 10)
        XCTAssertEqual(points.first, CGPoint(x: 0, y: 0))
        XCTAssertTrue(points.contains(CGPoint(x: 100, y: 0)))
        XCTAssertTrue(points.contains(CGPoint(x: 100, y: 50)))
        XCTAssertTrue(points.contains(CGPoint(x: 0, y: 50)))
    }
}
