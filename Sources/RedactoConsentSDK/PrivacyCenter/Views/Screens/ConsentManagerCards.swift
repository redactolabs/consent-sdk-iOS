import SwiftUI

/// A product's card on a phone (React ConsentManagerProductCards): the
/// product, its consent count, status chips, the latest activity, then its
/// purposes behind a bordered toggle row.
struct ConsentProductCard: View {
    @Environment(\.privacyCenterTheme) private var theme
    let display: ConsentManagerViewModel.DisplayGroup
    @ObservedObject var vm: ConsentManagerViewModel
    let onModify: (UserConsent) -> Void

    var body: some View {
        let group = display.group
        let name = group.productName.isEmpty ? "-" : group.productName
        let isExpanded = vm.expandedCards.contains(display.key)
        let purposes = vm.purposes(in: display)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                PCInitialsAvatar(
                    text: PCInitialsAvatar.initials(name),
                    seed: group.productUuid.isEmpty ? name : group.productUuid,
                    size: 24,
                    cornerRadius: 7
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(PCBidi.paragraph(name))
                        .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                        .foregroundColor(theme.text)
                    if let desc = group.productDescription, !desc.isEmpty {
                        ConsentSubtleText(desc)
                    }
                    if let nominator = display.nominator {
                        (Text("\(PCStrings.nominatedBy) ") + Text(nominator.displayLabel).font(theme.font(size: 11, weight: .semibold)))
                            .pcText(theme, size: 11, lineHeight: 1.2)
                            .foregroundColor(theme.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 4)
                countPill(group.totalPurposes)
            }
            let chips = statusChips
            if !chips.isEmpty {
                HStack(spacing: 6) {
                    ForEach(chips) { chip in
                        Text(PCBidi.paragraph(chip.label))
                            .pcText(theme, size: 10.5, weight: .semibold, lineHeight: 1.5)
                            .foregroundColor(chip.color)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(chip.color.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
            }
            activity
            Button(action: { withAnimation { vm.toggleCard(display.key) } }) {
                HStack {
                    Text(PCBidi.paragraph("\(purposes.count) \(PCStrings.purpose)"))
                        .pcText(theme, size: 12, weight: .semibold, lineHeight: 1.5)
                    Spacer()
                    PCIcon(.chevronDown, size: 14)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .foregroundColor(theme.text)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                // React's --pc-bg-secondary.
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                // React's 1 px border sits outside the padding.
                .padding(1)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isExpanded ? .isSelected : [])
            if isExpanded {
                VStack(spacing: 8) {
                    ForEach(purposes) { purposeItem($0) }
                    if vm.hasMorePurposes(in: group) {
                        let loading = vm.loadingMoreCards.contains(display.key)
                        PCButton(loading ? PCStrings.loading : PCStrings.loadMorePurposes, variant: .outline, size: .compact, fullWidth: false, isDisabled: loading) {
                            Task { await vm.loadMorePurposes(in: group) }
                        }
                        .padding(8)
                    }
                }
                .padding(.top, 2)
            }
        }
        .consentMobileCard()
    }

    /// React's count badge: the number in the primary colour, then "Consent".
    /// React's inline-flex badge drops the space between them, so it reads "1Consent".
    private func countPill(_ count: Int) -> some View {
        (Text(PCBidi.paragraph("")) + Text("\(count)").font(theme.font(size: 11, weight: .bold)).foregroundColor(theme.primary) + Text(PCStrings.consent))
            .pcText(theme, size: 11, weight: .semibold, lineHeight: 1)
            .foregroundColor(theme.text)
            .lineLimit(1)
            // React's phone badge padding, 0.2rem by 0.4rem, inside a 1 px border.
            .padding(.horizontal, 7.4)
            .padding(.vertical, 4.2)
            .background(theme.surfaceElevated)
            .overlay(Capsule().strokeBorder(theme.border, lineWidth: 1))
            .clipShape(Capsule())
            .fixedSize()
            // VoiceOver keeps reading "1 Consent", as before.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(count) \(PCStrings.consent)")
    }

    private struct StatusChip: Identifiable {
        let label: String
        let color: Color
        var id: String { label }
    }

    private var statusChips: [StatusChip] {
        var chips: [StatusChip] = []
        if display.activeCount > 0 { chips.append(StatusChip(label: "\(display.activeCount) \(PCStrings.statusActive)", color: theme.success)) }
        if display.withdrawnCount > 0 { chips.append(StatusChip(label: "\(display.withdrawnCount) \(PCStrings.statusWithdrawn)", color: theme.error)) }
        if display.expiredCount > 0 { chips.append(StatusChip(label: "\(display.expiredCount) \(PCStrings.statusExpired)", color: theme.warning)) }
        if display.declinedCount > 0 { chips.append(StatusChip(label: "\(display.declinedCount) \(PCStrings.statusDeclined)", color: theme.warning)) }
        return chips
    }

    /// The newest given date as "Dec 5, 2026 • 9:57 AM" over dayjs's relative time.
    /// React: the label's 3 px margin plus the row's 2 px gap, then the date
    /// over the relative time with a 1 px gap and its 2 px margin.
    private var activity: some View {
        VStack(alignment: .leading, spacing: 0) {
            ConsentMetaLabel(PCStrings.activity)
                .padding(.bottom, 5)
            if let latest = display.latestGivenDate {
                Text(PCBidi.paragraph(PrivacyCenterDateFormatters.formatDateBulletTime(latest)))
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    .foregroundColor(theme.text)
                ConsentSubtleText(PCBidi.paragraph(PrivacyCenterDateFormatters.relativeTime(latest)))
                    .padding(.top, 3)
            } else {
                Text("-")
                    .pcText(theme, size: 13, lineHeight: 1.5)
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    private func purposeItem(_ consent: UserConsent) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ConsentPurposeHead(consent: consent)
            ConsentPurposeDetails(consent: consent, onModify: onModify, regrantsDeclined: vm.regrantsDeclined)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        // React's 1 px border sits outside the padding.
        .padding(1)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

/// A purpose's card in the Purpose view (React ConsentManagerPurposeCards).
struct ConsentPurposeCard: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent
    let onModify: (UserConsent) -> Void
    var regrantsDeclined = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ConsentPurposeHead(consent: consent)
            labelled(PCStrings.product, PCBidi.paragraph(consent.productName.pcNonEmpty ?? "-"))
            if let nominator = consent.nominatorInfo {
                labelled(PCStrings.nominatedBy, nominator.displayLabel)
            }
            ConsentPurposeDetails(consent: consent, onModify: onModify, regrantsDeclined: regrantsDeclined)
        }
        .consentMobileCard()
    }

    private func labelled(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ConsentMetaLabel(label)
            Text(value)
                .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                .foregroundColor(theme.text)
        }
    }
}

/// The purpose's name and description beside its status pill.
private struct ConsentPurposeHead: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(PCBidi.paragraph(consent.purpose))
                    .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                    .foregroundColor(theme.text)
                if !consent.purposeDescription.isEmpty {
                    ConsentSubtleText(consent.purposeDescription)
                }
            }
            Spacer(minLength: 6)
            PCConsentStatusPill(consent: consent)
        }
        // React's `.pc-consent-mobile-purpose-head`: 6 px under it.
        .padding(.bottom, 6)
    }
}

/// React's phone meta list: GIVEN DATE, VALID TILL, METHOD and ACTION,
/// each label stacked over its value.
private struct ConsentPurposeDetails: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent
    let onModify: (UserConsent) -> Void
    let regrantsDeclined: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            cell(PCStrings.givenDate) { givenDate }
            cell(PCStrings.validTill) {
                Text(ConsentManagerViewModel.validTillLabel(consent))
                    .pcText(theme, size: 13, lineHeight: 1.5)
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            cell(PCStrings.method) { ConsentMethodChip(method: consent.method) }
            cell(PCStrings.action) { modifyLink }
        }
    }

    private func cell<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ConsentMetaLabel(label)
            value()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var givenDate: some View {
        if consent.givenDate.isEmpty {
            Text("-").pcText(theme, size: 13, lineHeight: 1.5).foregroundColor(theme.text)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(PCBidi.paragraph(PrivacyCenterDateFormatters.formatDateTime(consent.givenDate)))
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.25)
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(PCBidi.paragraph(PrivacyCenterDateFormatters.relativeTime(consent.givenDate)))
                    .pcText(theme, size: 10.5, lineHeight: 1.2)
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    /// React's text-style "Modify"; a declined consent has no action unless
    /// the ledger regrants it under its notice.
    private var modifyLink: some View {
        let isDisabled = consent.status == .declined
            && !ModifyConsentViewModel.regrantsDeclined(consent, onLedger: regrantsDeclined)
        return Button(action: { onModify(consent) }) {
            Text(PCStrings.modifyButton)
                .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                .foregroundColor(isDisabled ? Color(hex: "#9ca3af") : theme.primary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

/// React `renderMethod`: the channel in a small bordered badge, with a laptop
/// for the web and a phone for an app.
struct ConsentMethodChip: View {
    @Environment(\.privacyCenterTheme) private var theme
    let method: String

    private var icon: PCIconName? {
        switch method.uppercased() {
        case "WEB": return .laptopMinimal
        case "MOBILE", "ANDROID", "IOS": return .smartphone
        default: return nil
        }
    }

    var body: some View {
        if method.isEmpty {
            Text("-").pcText(theme, size: 13, lineHeight: 1.5).foregroundColor(theme.text)
        } else {
            HStack(spacing: 4) {
                if let icon {
                    PCIcon(icon, size: 12)
                        .foregroundColor(theme.textSecondary)
                }
                Text(method)
                    .pcText(theme, size: 11, weight: .semibold, lineHeight: 1.5)
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            // React's 1 px border sits outside the padding; min-width 48 includes it.
            .padding(1)
            .frame(minWidth: 48, alignment: .leading)
            .background(theme.surfaceElevated)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }
}

/// React `.pc-consent-mobile-meta-label`: small uppercase tertiary text.
private struct ConsentMetaLabel: View {
    @Environment(\.privacyCenterTheme) private var theme
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .pcText(theme, size: 10, lineHeight: 1.5)
            .tracking(0.5)
            .foregroundColor(theme.textTertiary)
    }
}

/// React `.pc-consent-mobile-subtle-text`: secondary text clamped to two lines.
private struct ConsentSubtleText: View {
    @Environment(\.privacyCenterTheme) private var theme
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .pcText(theme, size: 11, lineHeight: 1.2)
            .foregroundColor(theme.textSecondary)
            .lineLimit(2)
    }
}

extension View {
    /// React `.pc-consent-mobile-card`.
    func consentMobileCard() -> some View {
        modifier(ConsentMobileCard())
    }
}

private struct ConsentMobileCard: ViewModifier {
    @Environment(\.privacyCenterTheme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            // React's 1 px border sits outside the padding.
            .padding(1)
            .background(theme.isGlass ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(theme.surfaceElevated))
            .overlay(RoundedRectangle(cornerRadius: theme.isGlass ? theme.panelRadius : 10).strokeBorder(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: theme.isGlass ? theme.panelRadius : 10))
    }
}
