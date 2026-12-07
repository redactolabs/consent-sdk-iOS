import SwiftUI
import UIKit

struct PCSelectDropdownRow: Identifiable {
    let id: String
    let label: String
    let isSelected: Bool
    let onSelect: () -> Void
}

struct PCOverlayEnvironment {
    let theme: PrivacyCenterTheme
    let layoutDirection: LayoutDirection
    let colorScheme: ColorScheme
}

extension View {
    func pcOverlayEnvironment(_ overlay: PCOverlayEnvironment) -> some View {
        environment(\.privacyCenterTheme, overlay.theme)
            .environment(\.layoutDirection, overlay.layoutDirection)
            .environment(\.colorScheme, overlay.colorScheme)
    }
}

final class PCPresentationAnchor {
    weak var view: UIView?
}

/// A non-interactive view behind a control, used to find its frame in the
/// window and the controller to present from.
struct PCPresentationAnchorView: UIViewRepresentable {
    let anchor: PCPresentationAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        anchor.view = view
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        anchor.view = uiView
    }
}

/// Presents SwiftUI content in a transparent layer the size of the window,
/// over everything on screen, from the controller showing `anchorView`.
enum PCOverlayHost {
    static func present(from anchorView: UIView?, animated: Bool = true, _ makeRoot: (UIHostingController<AnyView>, CGRect) -> AnyView) -> UIHostingController<AnyView>? {
        guard let anchorView, let window = anchorView.window, var top = window.rootViewController else { return nil }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        let frame = anchorView.convert(anchorView.bounds, to: window)
        let host = UIHostingController<AnyView>(rootView: AnyView(EmptyView()))
        host.rootView = makeRoot(host, frame)
        host.view.backgroundColor = .clear
        host.view.accessibilityViewIsModal = true
        host.modalPresentationStyle = .overFullScreen
        if animated {
            host.view.alpha = 0
        }
        top.present(host, animated: false) {
            if animated {
                fadeIn(host.view)
            }
        }
        return host
    }

    /// Dismisses the layer and runs `completion` once it has gone, also when
    /// it is already gone or already on its way out, so work that presents or
    /// dismisses next never overlaps the layer's own transition.
    static func dismiss(_ host: UIHostingController<AnyView>?, completion: (() -> Void)? = nil) {
        guard let host, host.presentingViewController != nil else {
            completion?()
            return
        }
        guard !host.isBeingDismissed else {
            if let coordinator = host.transitionCoordinator {
                coordinator.animate(alongsideTransition: nil) { _ in completion?() }
            } else {
                DispatchQueue.main.async { completion?() }
            }
            return
        }
        fadeOut(host.view)
        host.dismiss(animated: false, completion: completion)
    }

    /// UIKit takes no touches while a presentation animates, so the layer is
    /// presented at once and fades in by itself, taking touches as it does.
    private static func fadeIn(_ view: UIView) {
        UIView.animate(withDuration: fadeDuration, delay: 0, options: [.allowUserInteraction]) {
            view.alpha = 1
        }
    }

    /// For the same reason a tap made as the layer faded out was lost, and a
    /// layer presented then failed. The layer goes at once instead, and a
    /// snapshot of it that takes no touches fades out over the screen.
    private static func fadeOut(_ view: UIView) {
        guard let window = view.window, let snapshot = view.snapshotView(afterScreenUpdates: false) else { return }
        snapshot.frame = view.convert(view.bounds, to: window)
        snapshot.isUserInteractionEnabled = false
        snapshot.accessibilityElementsHidden = true
        window.addSubview(snapshot)
        UIView.animate(withDuration: fadeDuration, animations: { snapshot.alpha = 0 }) { _ in
            snapshot.removeFromSuperview()
        }
    }

    private static var fadeDuration: TimeInterval { 0.25 }
}

/// The option list, pinned under the field (above it when there is no room
/// below), the way Android's DropdownMenu draws in a popup of its own. Being
/// above the whole screen, it is never covered by the views after the select.
enum PCSelectDropdownPresenter {
    static func present(
        from anchorView: UIView?,
        rows: [PCSelectDropdownRow],
        overlay: PCOverlayEnvironment,
        onDismiss: @escaping () -> Void
    ) -> Bool {
        let host = PCOverlayHost.present(from: anchorView) { host, frame in
            let close: () -> Void = { [weak host] in
                PCOverlayHost.dismiss(host, completion: onDismiss)
            }
            return AnyView(
                PCSelectDropdownLayer(
                    anchor: frame,
                    rows: rows,
                    onSelect: { row in
                        row.onSelect()
                        close()
                    },
                    onDismiss: close
                )
                .pcOverlayEnvironment(overlay)
            )
        }
        return host != nil
    }
}

private struct PCSelectDropdownLayer: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.layoutDirection) private var contentDirection
    let anchor: CGRect
    let rows: [PCSelectDropdownRow]
    let onSelect: (PCSelectDropdownRow) -> Void
    let onDismiss: () -> Void

    /// React's `selectOption`: 15 px text on 1.5 lines, 7 px above and below.
    private var rowHeight: CGFloat { (15 * 1.5 + 14) * theme.textScale }
    private static var maxListHeight: CGFloat { 300 }
    private static var gap: CGFloat { 4 }
    private static var margin: CGFloat { 16 }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let wanted = min(CGFloat(max(rows.count, 1)) * rowHeight, Self.maxListHeight)
            let below = size.height - anchor.maxY - Self.gap - Self.margin
            let above = anchor.minY - Self.gap - Self.margin
            let opensUp = below < wanted && above > below
            let height = max(rowHeight, min(wanted, opensUp ? above : below))
            let y = opensUp ? anchor.minY - Self.gap - height : anchor.maxY + Self.gap
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                    .accessibilityLabel(PCStrings.close)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onDismiss)
                list(height: height)
                    .environment(\.layoutDirection, contentDirection)
                    .frame(width: anchor.width)
                    .offset(x: anchor.minX, y: y)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityAction(.escape, onDismiss)
        .pcDismissOnResize(onDismiss)
    }

    private func list(height: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    Button(action: { onSelect(row) }) {
                        HStack(spacing: 8) {
                            Text(row.label)
                                .pcText(theme, size: 15, lineHeight: 1.5)
                                .foregroundColor(row.isSelected ? theme.primary : theme.text)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if row.isSelected {
                                PCIcon(.check, size: 14, strokeWidth: 2.5)
                                    .foregroundColor(theme.primary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(minHeight: rowHeight)
                        .background(row.isSelected ? Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255).opacity(0.12) : Color.clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(row.isSelected ? .isSelected : [])
                }
            }
        }
        .frame(height: height)
        .background(theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
    }
}
