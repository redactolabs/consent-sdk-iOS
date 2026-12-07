import SwiftUI

struct ConfirmHintView: View {
    let text: String
    let color: Color
    var size: CGFloat = 13

    var body: some View {
        Text(noticeParagraph: text)
            .noticeFont(size: size, lineHeight: NoticeLineHeight.confirmHint, lineBox: true)
            .foregroundColor(color)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}
