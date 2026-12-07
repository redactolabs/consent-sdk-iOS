import SwiftUI

/// An outline icon from React's inline SVG: the path stroked 2 units wide with
/// round ends, scaled from its square view box to `size`.
struct NoticeStrokeIcon: View {
    let d: String
    let viewBox: CGFloat
    let size: CGFloat

    var body: some View {
        let scale = size / viewBox
        PCSVGPath.parse(d)
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .stroke(style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
