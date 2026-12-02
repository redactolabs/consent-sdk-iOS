import SwiftUI
import UIKit

enum PCAnchoredDropdownEdge {
    case leading
    case trailing
}

struct PCDropdownDismiss {
    let run: (_ then: (() -> Void)?) -> Void

    func callAsFunction(then: (() -> Void)? = nil) {
        run(then)
    }
}

enum PCAnchoredDropdown {
    @discardableResult
    static func present<Content: View>(
        from anchorView: UIView?,
        edge: PCAnchoredDropdownEdge,
        overlay: PCOverlayEnvironment,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (_ availableHeight: CGFloat, _ close: PCDropdownDismiss) -> Content
    ) -> Bool {
        let host = PCOverlayHost.present(from: anchorView) { host, frame in
            let close = PCDropdownDismiss { [weak host] then in
                PCOverlayHost.dismiss(host) {
                    onDismiss?()
                    then?()
                }
            }
            return AnyView(
                PCAnchoredDropdownLayer(anchor: frame, edge: edge, onDismiss: { close() }) { availableHeight in
                    content(availableHeight, close)
                }
                .pcOverlayEnvironment(overlay)
            )
        }
        return host != nil
    }
}

private struct PCAnchoredDropdownLayer<Content: View>: View {
    @Environment(\.layoutDirection) private var contentDirection
    let anchor: CGRect
    let edge: PCAnchoredDropdownEdge
    let onDismiss: () -> Void
    @ViewBuilder let content: (CGFloat) -> Content

    private static var gap: CGFloat { 4 }
    private static var margin: CGFloat { 16 }

    var body: some View {
        GeometryReader { proxy in
            let availableHeight = max(0, proxy.size.height - anchor.maxY - Self.gap - Self.margin)
            ZStack {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                    .accessibilityLabel(PCStrings.close)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onDismiss)
                PCDropdownPlacement(anchor: anchor, edge: edge, top: anchor.maxY + Self.gap, margin: Self.margin / 2) {
                    content(availableHeight)
                        .environment(\.layoutDirection, contentDirection)
                        .frame(maxHeight: availableHeight, alignment: .top)
                        .accessibilityAction(.escape, onDismiss)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .pcDismissOnResize(onDismiss)
    }
}

extension View {
    func pcDismissOnResize(_ onDismiss: @escaping () -> Void) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size) { _ in onDismiss() }
            }
        )
    }
}

private struct PCDropdownPlacement: Layout {
    let anchor: CGRect
    let edge: PCAnchoredDropdownEdge
    let top: CGFloat
    let margin: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let menu = subviews.first else { return }
        let maxWidth = max(0, bounds.width - 2 * margin)
        let height = max(0, bounds.height - top)
        let width = min(menu.sizeThatFits(ProposedViewSize(width: nil, height: height)).width, maxWidth)
        let size = menu.sizeThatFits(ProposedViewSize(width: width, height: height))
        let preferredX = edge == .leading ? anchor.minX : anchor.maxX - size.width
        let x = min(max(preferredX, margin), bounds.width - margin - size.width)
        menu.place(
            at: CGPoint(x: bounds.minX + x, y: bounds.minY + top),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: size.width, height: min(size.height, height))
        )
    }
}
