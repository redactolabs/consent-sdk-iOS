import SwiftUI
import UIKit

enum PCAnchoredDropdownEdge {
    case leading
    case trailing
}

/// Closes an anchored dropdown. `then` runs once the layer has gone, so an
/// action that dismisses or presents next (Sign out closing the Privacy
/// Center) never races the layer's own dismissal.
struct PCDropdownDismiss {
    let run: (_ then: (() -> Void)?) -> Void

    func callAsFunction(then: (() -> Void)? = nil) {
        run(then)
    }
}

/// Presents a dropdown just under a control, in a layer over the whole
/// window, the way Android's DropdownMenu opens in a popup of its own. It is
/// never clipped by the bar it opens from and never opens upward past the
/// status bar; content that is taller than the room below scrolls.
enum PCAnchoredDropdown {
    /// 4 px under the anchor (the notice's language menu, `marginTop: 4px`).
    static let defaultGap: CGFloat = 4
    /// React's top-bar menus open 8 px under their 32 px controls.
    static let topBarGap: CGFloat = 8

    @discardableResult
    static func present<Content: View>(
        from anchorView: UIView?,
        edge: PCAnchoredDropdownEdge,
        overlay: PCOverlayEnvironment,
        gap: CGFloat = PCAnchoredDropdown.defaultGap,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (_ availableHeight: CGFloat, _ close: PCDropdownDismiss) -> Content
    ) -> Bool {
        present(
            from: anchorView,
            edge: edge,
            environment: { AnyView($0.pcOverlayEnvironment(overlay)) },
            gap: gap,
            onDismiss: onDismiss,
            content: content
        )
    }

    /// The same layer for a caller outside the Privacy Center, which hands
    /// down its own environment (the notice's theme and fonts).
    @discardableResult
    static func present<Content: View>(
        from anchorView: UIView?,
        edge: PCAnchoredDropdownEdge,
        environment: @escaping (AnyView) -> AnyView,
        gap: CGFloat = PCAnchoredDropdown.defaultGap,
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
            return environment(AnyView(
                PCAnchoredDropdownLayer(anchor: frame, edge: edge, gap: gap, onDismiss: { close() }) { availableHeight in
                    content(availableHeight, close)
                }
            ))
        }
        return host != nil
    }
}

private struct PCAnchoredDropdownLayer<Content: View>: View {
    @Environment(\.layoutDirection) private var contentDirection
    let anchor: CGRect
    let edge: PCAnchoredDropdownEdge
    let gap: CGFloat
    let onDismiss: () -> Void
    @ViewBuilder let content: (CGFloat) -> Content

    private static var margin: CGFloat { 16 }

    var body: some View {
        GeometryReader { proxy in
            let availableHeight = max(0, proxy.size.height - anchor.maxY - gap - Self.margin)
            ZStack {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                    .accessibilityLabel(PCStrings.close)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onDismiss)
                PCDropdownPlacement(anchor: anchor, edge: edge, top: anchor.maxY + gap, margin: Self.margin / 2) {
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
    /// The layer is placed from the anchor's frame at open, so after a
    /// rotation or an iPad resize it would no longer sit under its control.
    /// It closes instead, as Android dismisses a popup on a configuration change.
    func pcDismissOnResize(_ onDismiss: @escaping () -> Void) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size) { _ in onDismiss() }
            }
        )
    }
}

/// Places the dropdown under the anchor, lined up with its leading or
/// trailing edge, then slides it back inside the window (and narrows it to
/// the window) when the anchor sits too close to the far side.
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
