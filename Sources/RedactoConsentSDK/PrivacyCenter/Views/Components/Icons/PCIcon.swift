import SwiftUI

/// One of React's icons, drawn from its SVG data so it has React's shape and
/// stroke weight. `size` is React's `size` prop; `strokeWidth` is Lucide's and
/// Feather's, in the icon's own 24-unit grid.
struct PCIcon: View {
    @Environment(\.privacyCenterTheme) private var theme
    let name: PCIconName
    let size: CGFloat
    var strokeWidth: CGFloat?

    init(_ name: PCIconName, size: CGFloat, strokeWidth: CGFloat? = nil) {
        self.name = name
        self.size = size
        self.strokeWidth = strokeWidth
    }

    var body: some View {
        let glyph = PCIconPaths.glyph(name)
        let side = size * theme.textScale
        Canvas { context, canvas in
            let scale = canvas.width / glyph.viewBox.width
            let transform = CGAffineTransform(scaleX: scale, y: scale)
                .translatedBy(x: -glyph.viewBox.minX, y: -glyph.viewBox.minY)
            for element in glyph.elements {
                let path = element.path.applying(transform)
                if element.fill {
                    context.fill(path, with: .foreground, style: FillStyle(eoFill: element.evenOdd))
                }
                if element.stroke {
                    let width = element.width ?? strokeWidth ?? glyph.strokeWidth
                    context.stroke(
                        path,
                        with: .foreground,
                        style: StrokeStyle(lineWidth: width * scale, lineCap: element.cap, lineJoin: element.join)
                    )
                }
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// A React icon at the size React draws it, for a control's icon slot.
struct PCIconSpec {
    let name: PCIconName
    let size: CGFloat
    var strokeWidth: CGFloat?

    init(_ name: PCIconName, size: CGFloat, strokeWidth: CGFloat? = nil) {
        self.name = name
        self.size = size
        self.strokeWidth = strokeWidth
    }
}

extension PCIcon {
    init(_ spec: PCIconSpec) {
        self.init(spec.name, size: spec.size, strokeWidth: spec.strokeWidth)
    }
}

/// An icon's SVG: its viewBox, the stroke width its root sets, and its shapes.
struct PCIconGlyph {
    let viewBox: CGRect
    let strokeWidth: CGFloat
    let elements: [Element]

    struct Element {
        let d: String
        let fill: Bool
        let stroke: Bool
        /// The element's own stroke width; nil takes the icon's.
        let width: CGFloat?
        let cap: CGLineCap
        let join: CGLineJoin
        let evenOdd: Bool

        init(_ d: String, fill: Bool, stroke: Bool, width: CGFloat?, cap: CGLineCap, join: CGLineJoin, evenOdd: Bool) {
            self.d = d
            self.fill = fill
            self.stroke = stroke
            self.width = width
            self.cap = cap
            self.join = join
            self.evenOdd = evenOdd
        }
    }
}

/// The icons' parsed paths, built once.
enum PCIconPaths {
    struct Element {
        let path: Path
        let fill: Bool
        let stroke: Bool
        let width: CGFloat?
        let cap: CGLineCap
        let join: CGLineJoin
        let evenOdd: Bool
    }

    struct Glyph {
        let viewBox: CGRect
        let strokeWidth: CGFloat
        let elements: [Element]
    }

    private static let parsed: [PCIconName: Glyph] = Dictionary(uniqueKeysWithValues: PCIconName.allCases.map { name in
        let glyph = name.glyph
        let elements = glyph.elements.map {
            Element(path: PCSVGPath.parse($0.d), fill: $0.fill, stroke: $0.stroke, width: $0.width, cap: $0.cap, join: $0.join, evenOdd: $0.evenOdd)
        }
        return (name, Glyph(viewBox: glyph.viewBox, strokeWidth: glyph.strokeWidth, elements: elements))
    })

    static func glyph(_ name: PCIconName) -> Glyph {
        parsed[name] ?? Glyph(viewBox: CGRect(x: 0, y: 0, width: 24, height: 24), strokeWidth: 2, elements: [])
    }
}

/// An SVG path's `d` attribute as a SwiftUI path: every command, absolute and
/// relative, with arcs turned into cubic curves as the SVG spec describes.
enum PCSVGPath {
    static func parse(_ d: String) -> Path {
        var reader = Reader(Array(d.utf8))
        var path = Path()
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastCubic: CGPoint?
        var lastQuad: CGPoint?
        var command: UInt8 = 0

        while true {
            reader.skipSeparators()
            guard let byte = reader.peek else { break }
            if reader.isCommand(byte) {
                command = byte
                reader.advance()
            } else if command == 0 || command == UInt8(ascii: "Z") || command == UInt8(ascii: "z") {
                break
            }
            let relative = command >= UInt8(ascii: "a")
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
            }
            var cubic: CGPoint?
            var quad: CGPoint?
            switch command | 0x20 {
            case UInt8(ascii: "m"):
                guard let x = reader.number(), let y = reader.number() else { return path }
                current = point(x, y)
                start = current
                path.move(to: current)
                // Pairs after a moveto are linetos.
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")
            case UInt8(ascii: "l"):
                guard let x = reader.number(), let y = reader.number() else { return path }
                current = point(x, y)
                path.addLine(to: current)
            case UInt8(ascii: "h"):
                guard let x = reader.number() else { return path }
                current = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: current)
            case UInt8(ascii: "v"):
                guard let y = reader.number() else { return path }
                current = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: current)
            case UInt8(ascii: "c"):
                guard let x1 = reader.number(), let y1 = reader.number(),
                      let x2 = reader.number(), let y2 = reader.number(),
                      let x = reader.number(), let y = reader.number() else { return path }
                let c1 = point(x1, y1)
                let c2 = point(x2, y2)
                current = point(x, y)
                path.addCurve(to: current, control1: c1, control2: c2)
                cubic = c2
            case UInt8(ascii: "s"):
                guard let x2 = reader.number(), let y2 = reader.number(),
                      let x = reader.number(), let y = reader.number() else { return path }
                let c1 = lastCubic.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = point(x2, y2)
                current = point(x, y)
                path.addCurve(to: current, control1: c1, control2: c2)
                cubic = c2
            case UInt8(ascii: "q"):
                guard let x1 = reader.number(), let y1 = reader.number(),
                      let x = reader.number(), let y = reader.number() else { return path }
                let control = point(x1, y1)
                current = point(x, y)
                path.addQuadCurve(to: current, control: control)
                quad = control
            case UInt8(ascii: "t"):
                guard let x = reader.number(), let y = reader.number() else { return path }
                let control = lastQuad.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                current = point(x, y)
                path.addQuadCurve(to: current, control: control)
                quad = control
            case UInt8(ascii: "a"):
                guard let rx = reader.number(), let ry = reader.number(), let rotation = reader.number(),
                      let largeArc = reader.flag(), let sweep = reader.flag(),
                      let x = reader.number(), let y = reader.number() else { return path }
                let end = point(x, y)
                addArc(to: &path, from: current, to: end, rx: rx, ry: ry, rotation: rotation, largeArc: largeArc, sweep: sweep)
                current = end
            case UInt8(ascii: "z"):
                path.closeSubpath()
                current = start
            default:
                return path
            }
            lastCubic = cubic
            lastQuad = quad
        }
        return path
    }

    /// SVG's endpoint arc (spec F.6.5) as cubic curves of at most 90° each.
    private static func addArc(
        to path: inout Path, from p1: CGPoint, to p2: CGPoint,
        rx: CGFloat, ry: CGFloat, rotation: CGFloat, largeArc: Bool, sweep: Bool
    ) {
        if p1 == p2 { return }
        var rx = abs(rx)
        var ry = abs(ry)
        if rx == 0 || ry == 0 {
            path.addLine(to: p2)
            return
        }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)
        let dx = (p1.x - p2.x) / 2
        let dy = (p1.y - p2.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= sqrt(lambda)
            ry *= sqrt(lambda)
        }
        let numerator = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let coefficient = (largeArc != sweep ? 1 : -1) * sqrt(max(0, numerator / denominator))
        let cxPrime = coefficient * rx * y1 / ry
        let cyPrime = -coefficient * ry * x1 / rx
        let cx = cosPhi * cxPrime - sinPhi * cyPrime + (p1.x + p2.x) / 2
        let cy = sinPhi * cxPrime + cosPhi * cyPrime + (p1.y + p2.y) / 2

        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let ux = (x1 - cxPrime) / rx
        let uy = (y1 - cyPrime) / ry
        let theta = angle(1, 0, ux, uy)
        var delta = angle(ux, uy, (-x1 - cxPrime) / rx, (-y1 - cyPrime) / ry)
        if !sweep, delta > 0 { delta -= 2 * .pi }
        if sweep, delta < 0 { delta += 2 * .pi }

        func map(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: cx + rx * x * cosPhi - ry * y * sinPhi, y: cy + rx * x * sinPhi + ry * y * cosPhi)
        }
        let segments = max(1, Int(ceil(abs(delta) / (.pi / 2) - 1e-9)))
        let step = delta / CGFloat(segments)
        let handle = 4 / 3 * tan(step / 4)
        for index in 0..<segments {
            let a1 = theta + CGFloat(index) * step
            let a2 = a1 + step
            let c1 = map(cos(a1) - handle * sin(a1), sin(a1) + handle * cos(a1))
            let c2 = map(cos(a2) + handle * sin(a2), sin(a2) - handle * cos(a2))
            let end = index == segments - 1 ? p2 : map(cos(a2), sin(a2))
            path.addCurve(to: end, control1: c1, control2: c2)
        }
    }

    /// Reads numbers and arc flags from a path string, in SVG's compact form
    /// ("-4.34-4.34", ".5.5", "0 01-1 1").
    private struct Reader {
        let bytes: [UInt8]
        var index = 0

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
        }

        var peek: UInt8? { index < bytes.count ? bytes[index] : nil }

        mutating func advance() {
            index += 1
        }

        func isCommand(_ byte: UInt8) -> Bool {
            let lower = byte | 0x20
            return lower >= UInt8(ascii: "a") && lower <= UInt8(ascii: "z") && lower != UInt8(ascii: "e")
        }

        mutating func skipSeparators() {
            while let byte = peek, byte == UInt8(ascii: " ") || byte == UInt8(ascii: ",") || byte == 0x0A || byte == 0x0D || byte == 0x09 {
                index += 1
            }
        }

        mutating func flag() -> Bool? {
            skipSeparators()
            guard let byte = peek, byte == UInt8(ascii: "0") || byte == UInt8(ascii: "1") else { return nil }
            index += 1
            return byte == UInt8(ascii: "1")
        }

        mutating func number() -> CGFloat? {
            skipSeparators()
            let begin = index
            if let byte = peek, byte == UInt8(ascii: "-") || byte == UInt8(ascii: "+") { index += 1 }
            var sawDigit = false
            var sawDot = false
            while let byte = peek {
                if byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") {
                    sawDigit = true
                } else if byte == UInt8(ascii: "."), !sawDot {
                    sawDot = true
                } else {
                    break
                }
                index += 1
            }
            if sawDigit, let byte = peek, byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E") {
                let mark = index
                index += 1
                if let sign = peek, sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+") { index += 1 }
                var exponentDigits = false
                while let digit = peek, digit >= UInt8(ascii: "0") && digit <= UInt8(ascii: "9") {
                    exponentDigits = true
                    index += 1
                }
                if !exponentDigits { index = mark }
            }
            guard sawDigit, let text = String(bytes: bytes[begin..<index], encoding: .ascii), let value = Double(text) else {
                index = begin
                return nil
            }
            return CGFloat(value)
        }
    }
}
