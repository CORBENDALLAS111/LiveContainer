import XCTest
@testable import HomeScreenCore

final class WorkspaceGeometryTests: XCTestCase {
    func testSplitResizingKeepsPanesInsideWindowWithoutOverlap() {
        for size in [(390.0, 844.0), (744, 1133), (1133, 744), (1366, 1024), (5, 5)] {
            for mode in 1...3 {
                for ratio in [0.1, 0.3, 0.5, 0.7, 0.9, Double.nan] {
                    let frames = LCWorkspaceGeometry.frames(mode: mode, count: mode == 1 ? 2 : 3,
                        width: size.0, height: size.1, fraction: ratio, secondary: 0.5)
                    XCTAssertEqual(frames.count, mode == 1 ? 2 : 3)
                    for frame in frames {
                        XCTAssertGreaterThanOrEqual(frame.x, 0); XCTAssertGreaterThanOrEqual(frame.y, 0)
                        XCTAssertGreaterThanOrEqual(frame.width, 0); XCTAssertGreaterThanOrEqual(frame.height, 0)
                        XCTAssertLessThanOrEqual(frame.x + frame.width, size.0 + 0.001)
                        XCTAssertLessThanOrEqual(frame.y + frame.height, size.1 + 0.001)
                    }
                    for i in frames.indices {
                        for j in frames.indices where j > i {
                            let a = frames[i], b = frames[j]
                            XCTAssertTrue(a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y)
                        }
                    }
                }
            }
        }
    }
    func testThreeAppLayoutAdaptsToNarrowWindow() {
        let narrow = LCWorkspaceGeometry.frames(mode: 2, count: 3, width: 744, height: 1000, fraction: 0.5, secondary: 0.5)
        XCTAssertEqual(narrow[1].x, narrow[2].x)
        XCTAssertGreaterThan(narrow[2].y, narrow[1].y)
        let wide = LCWorkspaceGeometry.frames(mode: 2, count: 3, width: 1366, height: 1000, fraction: 0.4, secondary: 0.6)
        XCTAssertEqual(wide[0].y, wide[2].y)
        XCTAssertGreaterThan(wide[2].x, wide[1].x)
    }
    func testSingleAndInvalidWindows() {
        XCTAssertEqual(LCWorkspaceGeometry.frames(mode: 1, count: 1, width: 800, height: 600, fraction: 0.5, secondary: 0.5), [.init(x: 0, y: 0, width: 800, height: 600)])
        XCTAssertTrue(LCWorkspaceGeometry.frames(mode: 1, count: 0, width: 800, height: 600, fraction: 0.5, secondary: 0.5).isEmpty)
        XCTAssertTrue(LCWorkspaceGeometry.frames(mode: 1, count: 2, width: .infinity, height: 600, fraction: 0.5, secondary: 0.5).isEmpty)
    }
}
