import SwiftUI

struct PCMessageWarningShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24
        let sy = rect.height / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        let start = atan2(20 - 12, 7.9 - 12)
        let end = atan2(16.1 - 12, 4 - 12) - 2 * .pi
        let steps = 64
        path.move(to: p(7.9, 20))
        for step in 1...steps {
            let angle = start + (end - start) * CGFloat(step) / CGFloat(steps)
            path.addLine(to: p(12 + 9 * cos(angle), 12 + 9 * sin(angle)))
        }
        path.addLine(to: p(2, 22))
        path.closeSubpath()
        path.move(to: p(12, 8))
        path.addLine(to: p(12, 12))
        path.move(to: p(12, 16))
        path.addLine(to: p(12.01, 16))
        return path
    }
}

struct PCMessageWarningIcon: View {
    let size: CGFloat
    var strokeWidth: CGFloat = 2

    var body: some View {
        PCMessageWarningShape()
            .stroke(style: StrokeStyle(lineWidth: strokeWidth * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    static let name = "pc.message-circle-warning"
}
