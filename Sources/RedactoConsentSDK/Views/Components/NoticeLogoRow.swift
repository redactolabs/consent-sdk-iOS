import SwiftUI

struct NoticeLogoRow: View {
    let url: URL?
    let position: LogoPosition
    var height: CGFloat = 32
    var maxWidth: CGFloat?

    var body: some View {
        logo
            .frame(maxWidth: .infinity, alignment: NoticeLayout.alignment(for: position))
    }

    @ViewBuilder
    private var logo: some View {
        if let url {
            RemoteLogoView(url: url, size: height, maxWidth: maxWidth)
        } else if let image = SDKResources.redactoLogo {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: height)
                .accessibilityLabel(Text("Redacto Logo"))
        }
    }
}
