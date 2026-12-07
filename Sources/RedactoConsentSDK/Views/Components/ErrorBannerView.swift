import SwiftUI

/// Dismissible error banner matching the React Native SDK's error display.
struct ErrorBannerView: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        // React's notice error: 14 px text, a 16 px stroked × in a 4 px pad,
        // 12 px padding inside a 1 px border.
        HStack(spacing: 0) {
            Text(message)
                .noticeFont(size: 14, lineHeight: 1.5, lineBox: true)
                .foregroundColor(Color(hex: "#DC2626"))
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            Button(action: onDismiss) {
                NoticeStrokeIcon(d: "M12 4L4 12M4 4L12 12", viewBox: 16, size: 16)
                    .foregroundColor(Color(hex: "#DC2626"))
                    .padding(4)
            }
            .buttonStyle(.plain)
            .padding(.leading, 8)
            .accessibilityLabel("Close error message")
            .accessibilityIdentifier("xmark")
        }
        .padding(12)
        .background(Color(hex: "#FEE2E2"))
        .padding(1)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(Color(hex: "#FCA5A5"), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
