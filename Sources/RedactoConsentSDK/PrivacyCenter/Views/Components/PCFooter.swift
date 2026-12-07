import SwiftUI

/// "Powered by Redacto" (React ui/Footer); hidden by the store when the
/// workspace sets `hide_platform_branding`.
public struct PCFooter: View {
    @Environment(\.privacyCenterTheme) private var theme
    private let poweredBy: String
    private let logoLabel: String

    public init() {
        poweredBy = PCStrings.poweredBy
        logoLabel = PCStrings.redactoLogoAlt
    }

    public var body: some View {
        // React's footer: "Powered by" in 12 px bold, then its 18 px tall mark in a 28 px row.
        VStack(spacing: 8) {
            Text(poweredBy)
                .pcText(theme, size: 12, weight: .bold, lineHeight: 1.2)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
            if let logo = SDKResources.poweredByRedacto {
                Image(uiImage: logo)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 18 * theme.textScale)
                    .frame(minHeight: 28 * theme.textScale)
                    .accessibilityLabel(logoLabel)
            } else {
                Text("Redacto")
                    .font(theme.font(size: 12, weight: .bold))
                    .foregroundColor(theme.text)
            }
        }
        .frame(maxWidth: .infinity)
        // React's footer pads 0.25rem; PCSettingsFooter adds the 12 px band round it.
        .padding(.vertical, 4)
    }
}

extension View {
    /// `fillsViewport` keeps the footer at the bottom of a short page, as React's
    /// shell does; a page that is not a scroll (a case's messages) skips it.
    func pcPageFooter(fillsViewport: Bool = true) -> some View {
        modifier(PCPageFooterModifier(fillsViewport: fillsViewport))
    }
}

private struct PCPageViewportHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var pcPageViewportHeight: CGFloat {
        get { self[PCPageViewportHeightKey.self] }
        set { self[PCPageViewportHeightKey.self] = newValue }
    }
}

private struct PCPageFooterModifier: ViewModifier {
    @Environment(\.pcPageViewportHeight) private var viewportHeight
    let fillsViewport: Bool

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content
            Spacer(minLength: 0)
            PCSettingsFooter()
        }
        .frame(minHeight: fillsViewport ? viewportHeight : 0, alignment: .top)
    }
}

/// The footer the published settings describe (React `ui/Footer.tsx`): links,
/// the privacy policy, contact lines and a copyright above "Powered by", which
/// the settings or a white-labelled workspace can drop.
struct PCSettingsFooter: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var store: PrivacyCenterStore

    private var content: PrivacyCenterFooterContent {
        PrivacyCenterFooterContent.make(
            footer: store.settings.footer,
            brandContact: store.brandContact,
            brandingPrivacyPolicyUrl: store.branding?.privacyPolicyUrl,
            brandingDpoEmail: store.branding?.dpoEmail,
            hidePlatformBranding: store.branding?.hidePlatformBranding == true,
            privacyPolicyLabel: PCStrings.privacyPolicy,
            copyright: { store.copy($0) }
        )
    }

    var body: some View {
        let content = self.content
        if !content.isEmpty {
            VStack(spacing: 10) {
                if !content.links.isEmpty {
                    links(content.links)
                }
                if content.showsContact {
                    contactLines(content)
                }
                if let copyright = content.copyright {
                    Text(copyright)
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                if content.showsPoweredBy {
                    PCFooter()
                }
            }
            // React's 12 px band around the footer.
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
        }
    }

    /// Wraps onto more rows on a narrow screen. Keyed by label and address,
    /// as two links may share an address.
    private func links(_ links: [PrivacyCenterFooterLink]) -> some View {
        FlowLayoutCompat(spacing: 12, centered: true) {
            ForEach(links, id: \.pcFooterKey) { link in
                if let url = URL(string: link.url) {
                    Button(link.label) { openURL(url) }
                        .font(theme.font(size: 12, weight: .medium))
                        .foregroundColor(theme.link)
                        .buttonStyle(.plain)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PCStrings.footerLinks)
    }

    @ViewBuilder
    private func contactLines(_ content: PrivacyCenterFooterContent) -> some View {
        VStack(spacing: 4) {
            if content.grievanceEmail != nil || content.grievanceUrl != nil {
                HStack(spacing: 4) {
                    Text(PCStrings.footerGrievanceOfficer)
                        .foregroundColor(theme.textSecondary)
                    if let email = content.grievanceEmail, let url = URL(string: "mailto:\(email)") {
                        Button(email) { openURL(url) }
                            .foregroundColor(theme.link)
                            .buttonStyle(.plain)
                    }
                    if content.grievanceEmail != nil, content.grievanceUrl != nil {
                        Text("·").foregroundColor(theme.textSecondary)
                    }
                    if let form = content.grievanceUrl.flatMap(URL.init(string:)) {
                        Button(PCStrings.footerGrievanceForm) { openURL(form) }
                            .foregroundColor(theme.link)
                            .buttonStyle(.plain)
                    }
                }
            }
            if let board = content.dpBoardUrl.flatMap(URL.init(string:)) {
                Button(PCStrings.footerDataProtectionBoard) { openURL(board) }
                    .foregroundColor(theme.link)
                    .buttonStyle(.plain)
                    .multilineTextAlignment(.center)
            } else {
                Text(PCStrings.footerDataProtectionBoard)
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .font(theme.font(size: 12))
    }
}

private extension PrivacyCenterFooterLink {
    var pcFooterKey: String {
        "\(label)|\(url)"
    }
}
