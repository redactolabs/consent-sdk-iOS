import SwiftUI
import UIKit

/// The Privacy Center ignores the keyboard's safe area so the tab bar stays
/// put, which also stops a scroll view from making room for the keyboard.
/// A form that takes text adds this to its scroll content: the keyboard
/// closes on a tap outside a field, and while it is up the content gains
/// the keyboard's height at the bottom so the last controls stay reachable.
struct PCKeyboardDismissal: ViewModifier {
    @State private var keyboardHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .padding(.bottom, keyboardHeight)
            .background(
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: Self.dismissKeyboard)
            )
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification), perform: handleKeyboardFrame)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardHeight = 0
            }
    }

    private func handleKeyboardFrame(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let screenHeight = UIScreen.main.bounds.height
        keyboardHeight = max(0, screenHeight - frame.minY)
    }

    static func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

extension View {
    func pcKeyboardDismissal() -> some View {
        modifier(PCKeyboardDismissal())
    }
}
