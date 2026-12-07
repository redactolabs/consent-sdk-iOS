import SwiftUI

struct NoticePauseShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24
        let sy = rect.height / 24
        var path = Path()
        path.addRect(CGRect(x: rect.minX + 6 * sx, y: rect.minY + 4 * sy, width: 4 * sx, height: 16 * sy))
        path.addRect(CGRect(x: rect.minX + 14 * sx, y: rect.minY + 4 * sy, width: 4 * sx, height: 16 * sy))
        return path
    }
}

struct NoticePauseIcon: View {
    var size: CGFloat = 16

    var body: some View {
        NoticePauseShape()
            .stroke(style: StrokeStyle(lineWidth: 2 * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
