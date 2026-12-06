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
                    Text(name)
                        .font(theme.font(size: 13, weight: .semibold))
                        .foregroundColor(theme.text)
                    if let desc = group.productDescription, !desc.isEmpty {
                        ConsentSubtleText(desc)
                    }
                    if let nominator = display.nominator {
                        (Text("\(PCStrings.nominatedBy) ") + Text(nominator.displayLabel).fontWeight(.semibold))
                            .font(theme.font(size: 11))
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
                        Text(chip.label)
                            .font(theme.font(size: 10.5, weight: .semibold))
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
                    Text("\(purposes.count) \(PCStrings.purpose)")
                        .font(theme.font(size: 12, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .foregroundColor(theme.text)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 7))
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
    private func countPill(_ count: Int) -> some View {
        (Text("\(count)").fontWeight(.bold).foregroundColor(theme.primary) + Text(" \(PCStrings.consent)"))
            .font(theme.font(size: 12, weight: .semibold))
            .foregroundColor(theme.text)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(theme.background)
            .overlay(Capsule().stroke(theme.border, lineWidth: 1))
            .clipShape(Capsule())
            .fixedSize()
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
    private var activity: some View {
        VStack(alignment: .leading, spacing: 2) {
            ConsentMetaLabel(PCStrings.activity)
            if let latest = display.latestGivenDate {
                Text(PrivacyCenterDateFormatters.formatDateBulletTime(latest))
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
                ConsentSubtleText(PrivacyCenterDateFormatters.relativeTime(latest))
            } else {
                Text("-")
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    private func purposeItem(_ consent: UserConsent) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ConsentPurposeHead(consent: consent)
            ConsentPurposeDetails(consent: consent, onModify: onModify)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

/// A purpose's card in the Purpose view (React ConsentManagerPurposeCards).
struct ConsentPurposeCard: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent
    let onModify: (UserConsent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ConsentPurposeHead(consent: consent)
            labelled(PCStrings.product, consent.productName.pcNonEmpty ?? "-")
            if let nominator = consent.nominatorInfo {
                labelled(PCStrings.nominatedBy, nominator.displayLabel)
            }
            ConsentPurposeDetails(consent: consent, onModify: onModify)
        }
        .consentMobileCard()
    }

    private func labelled(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ConsentMetaLabel(label)
            Text(value)
                .font(theme.font(size: 13, weight: .medium))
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
                Text(consent.purpose)
                    .font(theme.font(size: 13, weight: .semibold))
                    .foregroundColor(theme.text)
                if !consent.purposeDescription.isEmpty {
                    ConsentSubtleText(consent.purposeDescription)
                }
            }
            Spacer(minLength: 6)
            PCConsentStatusPill(consent: consent)
        }
    }
}

/// React's two-column meta grid: GIVEN DATE, VALID TILL, METHOD and ACTION,
/// each label over its value.
private struct ConsentPurposeDetails: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent
    let onModify: (UserConsent) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 10, alignment: .topLeading),
        GridItem(.flexible(), spacing: 10, alignment: .topLeading),
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            cell(PCStrings.givenDate) { givenDate }
            cell(PCStrings.validTill) {
                Text(ConsentManagerViewModel.validTillLabel(consent))
                    .font(theme.font(size: 13))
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
            Text("-").font(theme.font(size: 13)).foregroundColor(theme.text)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(PrivacyCenterDateFormatters.formatDateTime(consent.givenDate))
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(PrivacyCenterDateFormatters.relativeTime(consent.givenDate))
                    .font(theme.font(size: 10.5))
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    /// React's text-style "Modify"; a declined consent has no action.
    private var modifyLink: some View {
        let isDisabled = consent.status == .declined
        return Button(action: { onModify(consent) }) {
            Text(PCStrings.modifyButton)
                .font(theme.font(size: 13, weight: .semibold))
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

    private var icon: String? {
        switch method.uppercased() {
        case "WEB": return "laptopcomputer"
        case "MOBILE", "ANDROID", "IOS": return "iphone"
        default: return nil
        }
    }

    var body: some View {
        if method.isEmpty {
            Text("-").font(theme.font(size: 13)).foregroundColor(theme.text)
        } else {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10))
                        .foregroundColor(theme.textSecondary)
                }
                Text(method)
                    .font(theme.font(size: 11, weight: .semibold))
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .frame(minWidth: 48, alignment: .leading)
            .background(theme.background)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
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
            .font(theme.font(size: 10))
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
            .font(theme.font(size: 11))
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
            .background(theme.isGlass ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(theme.surfaceElevated))
            .overlay(RoundedRectangle(cornerRadius: theme.isGlass ? theme.panelRadius : 10).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: theme.isGlass ? theme.panelRadius : 10))
    }
}
