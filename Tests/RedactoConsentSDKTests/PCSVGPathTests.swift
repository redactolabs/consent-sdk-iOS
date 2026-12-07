import SwiftUI
import XCTest
@testable import RedactoConsentSDK

final class PCSVGPathTests: XCTestCase {
    private func bounds(_ d: String) -> CGRect {
        PCSVGPath.parse(d).cgPath.boundingBoxOfPath
    }

    private func assertRect(_ rect: CGRect, _ expected: CGRect, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(rect.minX, expected.minX, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.minY, expected.minY, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.width, expected.width, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(rect.height, expected.height, accuracy: 0.01, file: file, line: line)
    }

    func testAbsoluteLines() {
        assertRect(bounds("M2 3L10 20"), CGRect(x: 2, y: 3, width: 8, height: 17))
    }

    func testRelativeCommandsAndImplicitLinetos() {
        assertRect(bounds("m1 1 2 0 0 2z"), CGRect(x: 1, y: 1, width: 2, height: 2))
        assertRect(bounds("M4 4h3v5H2V1"), CGRect(x: 2, y: 1, width: 5, height: 8))
    }

    func testCompactNumbers() {
        assertRect(bounds("M-4.34-4.34L.5.5"), CGRect(x: -4.34, y: -4.34, width: 4.84, height: 4.84))
        assertRect(bounds("M1e1 0L0 2"), CGRect(x: 0, y: 0, width: 10, height: 2))
    }

    func testArcFlagsWithoutSeparators() {
        // "014" is the large-arc flag, the sweep flag, then x.
        assertRect(bounds("M0 0a2 2 0 014 0"), CGRect(x: 0, y: -2, width: 4, height: 2))
        assertRect(bounds("M0 0a2 2 0 0 0 4 0"), CGRect(x: 0, y: 0, width: 4, height: 2))
    }

    func testFullCircleFromTwoArcs() {
        assertRect(bounds("M3 11A8 8 0 1 0 19 11A8 8 0 1 0 3 11Z"), CGRect(x: 3, y: 3, width: 16, height: 16))
    }

    func testArcTooSmallForItsEndpointsIsScaledUp() {
        // A radius of 1 cannot span 10 units, so SVG scales it to 5: a half circle.
        assertRect(bounds("M0 0A1 1 0 0 1 10 0"), CGRect(x: 0, y: -5, width: 10, height: 5))
    }

    func testSmoothCurvesReflectTheLastControlPoint() {
        let rect = bounds("M0 0C0 4 4 4 4 0S8 -4 8 0")
        XCTAssertEqual(rect.minY, -3, accuracy: 0.01)
        XCTAssertEqual(rect.maxY, 3, accuracy: 0.01)
    }

    func testEveryIconParsesInsideItsViewBox() {
        for name in PCIconName.allCases {
            let glyph = PCIconPaths.glyph(name)
            let drawn = glyph.elements.filter { $0.fill || $0.stroke }
            XCTAssertFalse(drawn.isEmpty, "\(name) draws nothing")
            for element in drawn {
                let rect = element.path.cgPath.boundingBoxOfPath
                XCTAssertFalse(element.path.isEmpty, "\(name) has an empty element")
                XCTAssertTrue(glyph.viewBox.insetBy(dx: -1, dy: -1).contains(rect), "\(name) draws outside its viewBox: \(rect)")
            }
        }
    }
}
