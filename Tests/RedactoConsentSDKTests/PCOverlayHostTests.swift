import XCTest

/// UIKit takes no touches while a presentation animates, and refuses a new
/// one until it ends. The dialogs and menus once left in an animated
/// dismissal, so the first tap after one closed was lost. They present and
/// dismiss at once and fade by themselves; this keeps an animated UIKit
/// transition from coming back. The test bundle has no app to present in,
/// so the sources are read instead.
final class PCOverlayHostTests: XCTestCase {
    private static let animatedTransition = #"(present\([^)]*animated:\s*(true|animated)|dismiss\(\s*animated:\s*(true|animated)|crossDissolve)"#

    private var overlaySource: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/RedactoConsentSDK/PrivacyCenter/Views/Components/PCSelectDropdown.swift")
    }

    func testTheOverlayLayerNeverRunsAnAnimatedUIKitTransition() throws {
        guard let source = try? String(contentsOf: overlaySource, encoding: .utf8) else {
            throw XCTSkip("the simulator cannot read \(overlaySource.path)")
        }
        XCTAssertTrue(source.contains("enum PCOverlayHost"), "found the overlay host at \(overlaySource.path)")

        XCTAssertEqual(Self.animatedTransitions(in: source), [])
    }

    /// The source with every run of whitespace as one space, so a call that
    /// spans several lines is matched as a whole.
    private static func animatedTransitions(in source: String) -> [String] {
        let flat = source.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        guard let regex = try? NSRegularExpression(pattern: animatedTransition) else { return [] }
        return regex.matches(in: flat, range: NSRange(flat.startIndex..., in: flat)).compactMap {
            Range($0.range, in: flat).map { String(flat[$0]) }
        }
    }

    func testTheGuardSeesAnAnimatedTransition() {
        let lines = [
            "top.present(host, animated: true)",
            "top.present(host, animated: animated)",
            "host.dismiss(animated: true, completion: completion)",
            "host.modalTransitionStyle = .crossDissolve",
            "top.present(\n    host,\n    animated: true\n)",
            "host.dismiss(\n    animated: true,\n    completion: completion\n)",
        ]

        for line in lines {
            XCTAssertFalse(Self.animatedTransitions(in: line).isEmpty, line)
        }
        XCTAssertEqual(Self.animatedTransitions(in: "top.present(host, animated: false) {"), [])
        XCTAssertEqual(Self.animatedTransitions(in: "host.dismiss(animated: false, completion: completion)"), [])
        XCTAssertEqual(Self.animatedTransitions(in: "top.present(\n    host,\n    animated: false\n) {"), [])
    }
}
