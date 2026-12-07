import SwiftUI

struct PCFilterShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24
        let sy = rect.height / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(22, 3))
        path.addLine(to: p(2, 3))
        path.addLine(to: p(10, 12.46))
        path.addLine(to: p(10, 19))
        path.addLine(to: p(14, 21))
        path.addLine(to: p(14, 12.46))
        path.closeSubpath()
        return path
    }
}

struct PCFilterIcon: View {
    let size: CGFloat
    var strokeWidth: CGFloat = 2

    var body: some View {
        PCFilterShape()
            .stroke(style: StrokeStyle(lineWidth: strokeWidth * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    static let selectIconName = "pc.filter"
}
