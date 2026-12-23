# Changelog

All notable changes to `RedactoConsentSDK` are documented in this file.

The format is based on Keep a Changelog and this project follows Semantic Versioning.

## [2.8.2] - 2026-12-23

### Fixed

- The account letter of a person who signs in with only an ID (no email or mobile) is the first character of that ID, as React draws it, in the account button and next to the ID in the account menu. It was the brand's initials. A workspace icon still replaces the letter on the button.

## [2.8.1] - 2026-12-22

### Fixed

- The Privacy Center header no longer shows "?" or a letter before the logo. The branding is now fetched alongside the profile and data checks instead of after them, and until it answers the top bar's logo and the side menu's header stay empty and the account button shows an empty ring. A branding request that fails still falls back to the initials, and settings with their own logo never wait.
- The account button's workspace icon is round, as in React and on Android: the icon is fitted 3pt inside the ring and cut to the circle. It was a smaller square inside the ring. While the icon loads only the ring shows; the initials come in only if it fails to load.
- The account menu shows the signed-in contact even when it is the `org_user_id`, as React and Android do: a person whose token carries no email or mobile sees their ID above "User ID: …" as well. It was left out.

## [2.8.0] - 2026-12-21

### Added

- Privacy Center settings for the revoke confirm step, as on React. `withdraw_confirm_enabled: false` revokes in one tap, with no "Are you sure?" step; absent or anything but a boolean keeps the step. `withdraw_confirm_title` and `withdraw_confirm_message` replace the step's built-in title and message, and `withdraw_reason_label` and `withdraw_reason_placeholder` replace the reason box's. Each fills `{purpose}` with the purpose's name, besides `{brand}`, `{legal}`, `{year}`, `{contact}` and `{name}`, and an empty or null one keeps the built-in, translated text. A revoke made on someone's behalf keeps the built-in message that names them. `{purpose}` also works in the withdraw warning. The same fields can be set from the host through `PrivacyCenterSettings.Portal`, and `ConsentManagerViewModel.withdrawCopy(for:)` returns the copy for a consent.
- `ConsentSettings.dataElementLayout` (`.comma` or `.list`) lets an app set the data element layout in code. It wins over the console's `data_element_layout` and, like it, applies only while the data elements have no checkbox of their own; unset keeps the console's choice, else the comma line. `DataElementLayout` is now public so an app can name it.
- `description_line_spacing` and `description_blank_lines` on the served appearance, for the purpose descriptions and additional information in `RedactoNoticeConsent`. `description_line_spacing` sets their line height: `"compact"` 1.25, `"normal"` 1.5 or `"relaxed"` 1.75 times the text size, following the text scale and Dynamic Type. SwiftUI's `.lineSpacing` cannot go negative, so with a tall font `"compact"` stops at the font's natural line height. `description_blank_lines` decides what a blank line in them draws as: `"full"` a whole line, as before; `"half"` half a line for each run of blank lines, with the parts still one element for VoiceOver and highlighted whole while read aloud; `"hide"` nothing, the next line following on. With either, blank lines at the start or end go, and single line breaks and bullet lines stay. Absent or anything else keeps today's look, so every published notice renders as it did. `ConsentSettings.descriptionLineSpacing` and `ConsentSettings.descriptionBlankLines` let an app set them in code and win over the console's, key by key; `DescriptionLineSpacing` and `DescriptionBlankLines` are public so an app can name them.
- `RedactoNoticeConsent(declaredAdult:)` (and `ConsentNoticeViewModel(declaredAdult:)`) for an app that has already asked the age. Pass `true` for a person who declared themselves 18 or over: on a notice that asks for the age (`is_minor`), the age screen is skipped and the consent is submitted as a self-declared adult, exactly as if they had pressed "Yes, I am 18 or older". It has no effect on a notice that does not ask the age, nor on a guardian verification already under way. A change while the notice is open applies without reading the notice again (`ConsentNoticeViewModel.updateDeclaredAdult(_:)`); if it changes while a confirmation or a code check is open, that accept is dropped and the person accepts again.
- A child who answers "No, I am under 18" on a notice read from the ledger (`ledgerBaseUrl`) now asks a parent or guardian by email instead of opening the DigiLocker guardian form. The child enters their name, their date of birth (a date picker that stops at today, India time) and the guardian's name, then the guardian's email on a screen of its own. The notice opens the child consent request with the ledger's age gate, invites the guardian, and checks every ten seconds whether the guardian has decided; the check stops when the screen goes away. Once the guardian grants consent the child sees "Your guardian has given consent", and Continue calls `onAccept`. An expired link can be sent again, and Close calls `onDecline`. A new `accessToken` for the same person keeps the flow; another person's token starts it over from the age screen. A notice served by the consent server (`applicationId`, the sandbox `token`, or no ledger) keeps the DigiLocker form. A development ledger's guardian link is shown under the invite, when it is an `http` or `https` address, and opens like the DigiLocker link.
- The guardian can give consent on the child's device, when the workspace allows it (the ledger's `guardian_methods`). When it allows both, the child chooses "They are here with me" or "Send them a link"; when it allows only one, that screen opens directly, so a workspace with links turned off no longer fails. On the device, the guardian types their own email or mobile (a number without a country code takes +91), confirms the 6-digit code sent to it ("Send a new code", "Use a different email or number"), then taps "Open the guardian page", which opens in the browser through the same `openURL` as DigiLocker, to verify with DigiLocker and choose what to allow. The notice waits as it does for a link, checks once more when the app returns to the foreground, and Continue calls `onAccept` once the guardian grants. A guardian who proved an email can have a link sent to it instead until they verify. An attempt that ran out (or that the ledger no longer has) offers "Start again", which goes back to the child's details as typed. A wrong, expired or rate-limited code, and an age gate that finds a request already open (409), each get their own message. The attempt is kept in memory while the notice is open. Against a ledger that names no guardian page, the screen offers the link instead, or says when the child can start again.
- The Privacy Center lets a guardian manage their children's consents. The profile picker shows a guardian's profiles as a tree: each of the visitor's own profiles, shared-contact ones included, leads a group, with the children it is guardian of nested under it and the date the guardian's authority ends. A guardian can move between their own profiles and each child's. While acting for a child, a banner under the top bar names the child, says that changes apply to the child rather than the guardian, and gives the date the access ends; it offers "Switch to my account" (`PrivacyCenterStore.switchBackToSelf()`), and "Switch profile" when there are other profiles to move to. If the guardian's authority ends during the session (`GUARDIAN_AUTHORITY_ENDED`), the Privacy Center signs out to the session-expired screen.
- A child whose consents a guardian manages cannot manage them in the Privacy Center until they turn 18. When every profile their contact holds is under guardianship, or when a request is refused with `CHILD_UNDER_GUARDIANSHIP`, the Privacy Center shows who manages the consents and until when (`ProfileGatePhase.guardianManaged`, `PrivacyCenterStore.guardianManagedUntil`), in place of the consents, with the host's back action (`onBack`) or "Sign in with another account". A profile of the visitor's own under guardianship appears locked in the picker. `IdentityCandidate` gains `relationship` (`ProfileRelationship.ownProfile` or `.child`), `guardianPrincipalUuid`, `adulthoodAt` and `underGuardianship`, all optional in the response. This needs the consent server and ledger release that adds `CHILD_UNDER_GUARDIANSHIP` and the new identity fields; against an older server the picker reads as before.
- The Decline button on `RedactoNoticeConsent` records the refusal (`declined: true`, every purpose and optional data element unselected, one row per product and purpose as an accept sends) before it calls `onDecline`, so the ledger can tell a refusal from a person who never saw the notice. It records only when the notice is read from and written to the ledger (`ledgerBaseUrl`, or the API host as `baseUrl`, with an `accessToken`); a magic link (`applicationId`), the sandbox `token` and a setup without a ledger read the notice from the consent server, which cannot show that nothing is granted, so their Decline closes without recording as before. It also records only when the notice is read with `validateAgainst` `.all`; the read carries `purpose_selections` and no entry, flat or under a product, is selected or `ACTIVE`, and the notice is not a review or reconsent of granted purposes; any OTP gate has passed, its new token has arrived and it belongs to the person who entered the code; the person is not a minor, guardian-verified or not, while an adult who answered "Yes, I am 18 or older" on an age-check notice can record; no accept was sent on this notice for this person in this session, successful or not; and, on a notice with several products, the per-product state is known or no entry holds recorded state (a status other than `INACTIVE`, stored data elements, or selected). A notice read served from the SDK's cache never records; only a read that reached the ledger when the notice opened or changed does. A decline therefore never withdraws a consent the person already gave. Otherwise Decline closes and calls `onDecline` as before, so `onDecline` means the notice was declined or dismissed, not that a refusal was recorded. A failed write keeps the notice open, shows "We couldn't record that you declined. Press Decline again to close." and calls `onError`; the next Decline closes without recording. A write that settles after the notice, the person or the ledger changed leaves the new one alone, even if it changed back, and a Decline pressed while the notice is being read again for a new notice or person closes without recording. The person is the identity the notice acts for (the sandbox UCIC first, else email, else mobile), with the `applicationId` and the organisation and workspace; a refreshed token for the same person keeps the session. The notice read is no longer served from the SDK's cache when the notice opens, and the cache is dropped before an accept is sent, so a notice reopened after an accept that failed but may have landed reads the person's grants again. The close buttons (the error card, the age screen, the guardian form and the guardian waiting screens) never record and call `onDecline` as before. While an accept or a decline is being sent, the other buttons and every close are ignored, and a Decline confirmation still open when the notice is read again (a new notice, person, language or endpoint) is dropped.
- A consent declined on a notice can be given again from the Privacy Center's Modify, as a withdrawn one is, when the Privacy Center writes to the ledger (`ledgerBaseUrl`, or the API host as `baseUrl`) and the consent names its notice (`notice_uuid`). Otherwise a declined consent keeps no action, as before.

### Changed

- `ProfileGatePhase` has a new case, `.guardianManaged`. A `switch` over it with no `default` needs the new case.

### Fixed

- "No, I am under 18" starts the guardian request on the ledger only when the notice read says `child_consent_enabled: true`. Without it the notice keeps the DigiLocker guardian form, so a ledger that does not run child consent never gets a guardian request it cannot answer.
- Export on the Consent Manager writes the file with only its column headers when no consent matches the filters, as the Kotlin SDK does. It used to write nothing, so a filter with a count of 0 gave no file.
- An empty notification category shows only "No notifications in this category.", as the other SDKs do. The "We'll let you know when something needs your attention." line under it is gone.
- The Activity and My Receipt pages keep React's phone spacing. Activity's first date starts 8 pt lower, with 14 pt under it and 20 pt between days; each entry's title is 13 pt, its relative time 12 pt, and its badge 18 pt high. My Receipt's filter card and table sit 14 pt apart, every text has React's line height (so each receipt row is as tall as React's), Clear filters is medium weight, and the pager sits 18 pt under the table. The pager's two rows no longer have a gap between them, in the Consent Manager too.
- The Privacy Center request form labels the contact "User ID", "Email" or "Mobile" when `form/data` sends `contact_type`, instead of always "Contact". A server that sends no type, or a form showing the stored contact, keeps "Contact". `PrivacyFormData.contactType` and `DSRFormViewModel.contactLabel` are new.
- A value filled into Privacy Center copy (a brand, contact or purpose name) is inserted exactly as written. The spacing clean-up used to run after the values went in, so a name such as "Offers , partners" lost its space.

## [2.7.3] - 2026-12-08

### Added

- `PCBadgeSize` (`.regular`, `.compact`) and an optional `size` on `PCBadge`. The default is `.regular`, so existing badges are unchanged.

### Fixed

- Case details use React's compact status badge and grievance chip.
- "No messages yet" keeps React's 48pt under the text instead of sitting on the divider.
- In the classic theme a focused field keeps its grey border, as React's does. The glass theme keeps the primary border.
- The Managing tab's empty card is React's 137pt tall.
- The activity timeline line continues past the last entry and fades out.
- Scrolling tables size every column to its widest cell, so My Receipt shows Event, Product, Date and Time.
- The bell badge text no longer grows with Dynamic Type, so it doesn't run into the avatar at large sizes.

## [2.7.2] - 2026-12-07

### Fixed

- Notification Hub rows: a title wider than its row takes the whole row, so the unread dot and status chip wrap below it, as React's title line does.
- The Privacy Requests pager puts "Rows per page" at the start.
- The notice title breaks greedily, as the browser does, instead of balancing its lines.
- The drawer casts one shadow off the panel's edge instead of a shadow under every row and icon.

## [2.7.1] - 2026-12-07

### Changed

- The Privacy Center draws in Inter, React's Privacy Center font, unless the host sets `fontFamily`. The font is bundled under the SIL OFL licence and adds about 880 KB. Text uses React's line boxes and letter spacing.
- React's own Lucide, Ionicons, Feather and Phosphor icons replace SF Symbols. The old symbol names stay as accessibility identifiers, so UI tests that find them still work.

### Fixed

- Dialogs, menus, dropdowns, Consent Manager cards and toolbar, Privacy Requests, the request form, the case page, messages, notifications, activity and My Receipt follow React's sizes, padding and borders.
- The notice has React's right inset, 24pt language chip and speaker, error banner, and footer lines that break where the browser breaks them.
- Dates use dayjs month names and English AM/PM in every language, as React does.
- Urdu, Sindhi and Kashmiri keep React's left-to-right order for dates, counts and product names while the layout is not mirrored.
- Search keeps the case typed, and with large text the rows-per-page box and page label no longer truncate.

## [2.7.0] - 2026-12-07

### Added

- `PCFieldSize` (`.regular`, `.small`, `.toolbar`) and an optional `size` on `PCInput` and `PCSelect`. The default is `.regular`, so existing fields are unchanged.

### Fixed

- The Privacy Center footer shows "Powered by" over the Redacto mark at the end of each page, as React does, and follows a language change (Urdu stayed English).
- Dialog footers are white with a divider; secondary and outline buttons show their full 1pt border (Cancel looked grey).
- The drawer's selected row is light grey and the Grievance icon is React's round speech bubble.
- Notifications open with the "Notification Hub" heading and subtitle, and the unread dot sits at the end of the title.
- Request submitted uses React's text sizes; search fields don't autocapitalise; the Consent Manager toolbar and My Receipt filters use React's heights and text sizes.
- The "N Purpose" row is light grey, grievance checkboxes are compact (with a 28pt touch area), case details keep the request type in lowercase, and the latest activity is not tinted.
- Rows per page grows with large text, the Privacy Requests pager puts "Page X of Y" on the left and the arrows on the right, and My Receipt's empty table is React's height.
- The notice's speaker shows React's outlined pause bars while it talks.

## [2.6.0] - 2026-12-07

### Added

- `PCInput.isClearable`, `PCInput.isReadOnly`, `PCSelect.clearable` and `PrivacyCenterSettings.Portal.withdrawReasonEnabled`.

### Changed

- The Privacy Center matches React 11.8.0 on the points QA's 7 Dec retest found:
  - Request submitted, case details, messages and the notifications page follow React's layout, with "Back to manage consent" above the notification counts.
  - The request form uses React's request type and field order, product chips, a compact grievance list, one Submit button and one upload box.
  - The Export dialog, toasts (top right, solid green, white text), empty tables ("No Data"), pagination and the session-expired screen follow React.
  - The default palette, error and warning colours, placeholders, badges, and 36 pt buttons and inputs with smaller corners follow React.
  - Translations match React in every language, dates follow React's patterns and the Privacy Center supports Dynamic Type.
- Revoking a consent asks "Are you sure?" with an optional "Reason for revoking" box, as React 11.8.0 does, and sends it as `withdrawal_reason`.

## [2.5.0] - 2026-12-06

### Added

- `data_element_layout` on the served appearance: with `show_data_element_controls: false`, `"list"` puts each of a purpose's data elements on its own line after a `•` bullet, in the same order, text and inset as the comma-separated line, and a wrapped name stays indented after its bullet. Each line keeps the required marker and the talkback highlight, and VoiceOver reads the name, a mandatory one said so, without the bullet. A purpose's tick grants the same data elements in either layout. `"comma"`, absent or anything else keeps the one comma-separated line, and the key is ignored while the data elements keep their ticks, so every published notice renders as it did.

### Changed

- The Consent Manager reads as React's does: it opens with the "Manage Consent" heading and its subtitle above the welcome banner, the search hint is "Search Consent, Product, Purpose..." and the status filter's first option is "All Status". All three are built from keys already translated in every language (`manageConsent`, `manageConsentSubtitle`, `search`, `consent`, `product`, `purpose`, `all`, `status`), as React builds them.
- The Privacy Requests list's first status chip reads "All Requests" (`allRequests`), as on React. It read "All".
- The Privacy Center follows React's phone layout. The header shows the logo without the brand name, the language as its short code ("EN") with a chevron, and a plain round avatar with the signed-in person's initial. A menu button at the top left opens the sections in a drawer (a bottom sheet on glass), in place of the bottom tab bar. The account menu is headed "Privacy Center" and shows the person's email in bold over the User ID in monospace, and the notifications preview spans the width of the screen.
- The Consent Manager shows the person's status ("Active") beside its heading, the Product / Purpose switch on its own line, a count on both tabs, a funnel on the status filter and a full-width Export button in place of the refresh and download icons (pull to refresh still works). Product cards have a square avatar, a "1 Consent" count, the latest activity with its relative time, and a bordered purposes row. Each purpose lists its given date (with relative time), valid till ("Dec 07, 2026"), method badge and a "Modify" link, each label over its value.
- The Modify Consent dialog has a divider under its title, a Cancel button outlined in the primary colour, and grey data elements.
- Privacy Requests has its subtitle, a full-width New Request button, the statuses in one grey bar, a Filter button with a funnel, and the requests in a table (Case ID, Request Type, Status, Submitted On) that shows "No Data" when empty. The request form opens under "Your Privacy Center", with a Back to homepage link, the introduction, red required marks and a collapsible Request Details panel.
- Activity has its heading and subtitle, highlights the latest entry and reads "Just now". My Receipt lists receipts in a table (Event, Product, Date, Time, Download) with a coloured event badge and the product's initials, and its filters have a funnel heading, a centred Clear filters and a calendar on the date range.
- A notice's language chip opens React's small list just under it, lined up with its right edge, with the current language on a grey row in semibold, in place of the system menu with a tick. The list takes the notice's language colours (`language_bg`, `language_text`, `language_selected_bg`, `language_selected_text`), and the chip and each language keep their VoiceOver labels.
- The Privacy Center's Managing (and My Consents) tab with nothing in it shows "No Data" alone in a bordered card, as React does, without the shield icon or the pagination bar.
- The request form's upload area shows React's filled blue cloud.
- The account menu has a divider under the signed-in person's row, and a long email is cut at its end. Avatar initials are set at React's sizes.

### Fixed

- A notice's Accept Selected button, while it waits for required data elements, shows its blue border and text at half strength, as on the web. It was dimmed twice and nearly invisible.
- A purpose's chevron is centred on the first line of its title. It was centred on the title and description together, so a description of several lines left it halfway down the row. This holds for a wrapped title, any text size and the tick on either side, on the notice (product sections included) and on the inline and assisted rows. The tick and the product section chevrons are unchanged.
- The first tap after a dialog or menu closes is no longer lost. The Privacy Center's dialogs (Modify Consent and the others), the account, notifications and language menus and the select dropdowns left in an animated UIKit dismissal, which takes no touches and refuses a new presentation, so for about a third of a second a tap did nothing, and the account menu or another dialog opened then did not appear. They now open and close at once and fade in and out by themselves, so the screen and the controls in a newly opened menu take a tap straight away.
- Talkback moves on to the next part of a notice when one part's audio fails to load or play, as React does, so the reading and its yellow highlight no longer stop there.
- A centred Privacy Center logo sits on the middle of the whole header, as on React. The menu button pushed it 24pt off centre.
- The requests table's download control is drawn disabled, as on React, and a tap on it no longer opens the case; the rest of the row still does. The Meitei account menu heading is in Meitei script.

## [2.4.2] - 2026-12-04

### Fixed

- A notice with no logo set shows the Redacto mark, as the Android and React SDKs do. It showed no logo at all. The mark ships in the SDK's resource bundle (SPM and CocoaPods), and a notice that hides its logo (`show_logo: false`) still shows none.

## [2.4.1] - 2026-12-01

### Fixed

- Sign out and Back in the account menu run after the menu has closed. They ran while it was still closing, so UIKit could drop the host's dismissal and leave the Privacy Center on screen after sign-out. The header's dropdowns also close on a rotation or resize instead of drifting away from their control.
- The language list, the account menu and the bell's notifications preview open just under their control, in a layer over the whole screen, as Android's dropdowns do. The language list and account menu opened upward past the status bar, so most languages and the top of the account card could not be reached; the bell opened a bottom sheet. Content taller than the room below scrolls.
- The New Request form closes the keyboard on a tap outside a field or a scroll, and makes room for the keyboard while it is up, so Submit stays reachable after typing an Additional Note.
- The account pill showed the brand's initial for a token that carries the person's name but no email or mobile. It now uses the first name first, as Android does.
- Form checkbox rows (grievances, purposes, corrections, the confirm box) are full width with a 44pt minimum height. Grievance rows were about 21pt tall.
- A withdrawn receipt reads "Consent withdrawn" in English, as on Android. The other languages already said withdrawn.
- Grievance list status chips use Android's colours (initiated grey, approved green, suspended/revoked/withdrawn/failed red, pending amber), and notification status badges are blue, as on Android.
- The request-submitted screen no longer shows an extra "Privacy Requests" title.

## [2.4.0] - 2026-11-27

### Added

- The opt-in confirmation dialog takes its title and detail from the notice when it carries them: six optional fields on `active_config` and on each language's entry in `supported_languages_and_translations`, a title and a detail for each of accept all, accept selected and decline, so an admin can word the question in the client's own voice and have it translated with the rest of the notice. Resolution follows the footer button labels: the selected language's translation, then the notice's base text, then the SDK's own copy. Absent or empty is no override, so a notice already published renders exactly what it renders today in all 23 languages, and the dialog still appears only when `confirm_before_submit` is set.

### Changed

- The request-submitted text no longer promises 30 days: `processRequest` and `requestSubmittedNotice` read "We will process your request as per laws" in every language, the React SDK's wording.
- Nine Privacy Center strings that existed only in `en.lproj` are translated in all 22 languages: `allCaughtUp`, `filtersApplied`, `noMatchingRequests`, `refresh`, `noMessagesYetSubtitle`, `noNotificationsHint`, `noCasesYet`, `submitFirstRequest` and `noResultsForSearch`.

### Fixed

- `RedactoNoticeConsentInline` drew its confirmation dialog in English under a translated notice. It now follows the notice's language, as the modal notice already did.
- A Privacy Center sign-in by mobile number for an organisation that has not enabled SMS now says "SMS service isn't enabled. Please contact the organisation." It said "We couldn't send your code right now", which read like an outage. consent-server sends the new `SMS_LOGIN_DISABLED` code for this case (`otpErrorSmsDisabled`, English in every language like the other OTP errors).

## [2.3.0] - 2026-11-25

### Changed

- The Privacy Center top bar matches the Android SDK: the workspace logo and name on the left, then the language pill, the bell and the account pill on the right. The account pill shows the brand icon (or the brand's initial) with a chevron; it showed the contact's initials, and a token with no email or mobile leaves the `org_user_id` as the contact, so a UUID read as "04". The language pill gains a chevron.
- The close (✕) button is gone from the top bar. Back or Sign out sits in the account menu, which now offers Back when the host passed only `onDismiss`. `PrivacyCenterStore.handleBackOrSignout()`, which the button called, is deprecated and still dismisses; call `performExitAction()` instead.

### Fixed

- Back no longer shows where it can do nothing. With `onBack: .back` and no `onDismiss`, the account menu and the session-expired screen offered a Back that left nothing, which stranded the user on an expired session. Back now needs `onDismiss`; without it the session-expired screen offers signing in again when the built-in sign-in is on. `.signout` still shows on its own, as it ends the session and tells the host.
- The top bar's logo and the account icon no longer flash a placeholder each time the bar redraws. They loaded through `AsyncImage`, which keeps nothing, so every rebuild refetched them; a loaded image is now kept in memory for the session.
- A revoke, regrant or renew in the Privacy Center now sends `source` (`MOBILE`, `ConsentSource.current`, the value the notices already send), so the ledger keeps the consent's method. It sent none, so the ledger recorded `WEB` once a consent given in the app was changed in the app. The Consent Manager also shows the phone icon for `ANDROID` and `IOS`. The legacy consent-server path (no ledger) ignores `source` and still records `WEB`; that needs a backend change.

## [2.2.0] - 2026-11-21

Brings the SDK to parity with the React SDK `11.4.0`.

### Added

- Nine notice chrome switches on the served appearance (React 4b72e8d, f44f962, 608ebf4, bb7f419, a919f40): `show_product_section: false` drops the product row on a one-product notice; `show_data_elements: false` drops the data elements and the chevron that opened them; `purpose_description` places the description `always` (the default), `expanded` (only once the purpose is opened) or `hidden`; `show_purpose_section_heading: false` drops the purposes heading; `control_position: "left"` moves every tick to the leading edge and the chevron to the far one; `header_align: "center"` centres the title and notice text and drops talkback and the language menu to their own row; `show_logo`, `show_title` and `show_audio_button` set to `false` drop those pieces of the header. A hidden title still names the dialog for VoiceOver. A purpose keeps its chevron only while something sits behind it, read-aloud follows the same switches, and the submitted payload is unchanged. Each one absent draws the notice as before.
- `logo_align` in the published Privacy Center branding (React dcd46aa), and `PrivacyCenterSettings.Branding.logoAlign` to override it: `center` centres the logo over the top bar, `right` puts it at the far edge with the actions ahead of it, `left` and `auto` (the default) keep it at the leading edge as before. An unknown value reads as `auto`.
- `privacy_policy_inline` on the served appearance: `true` runs the privacy policy line on from the notice text, one space apart, instead of starting it on its own line. Absent or anything else keeps the line where it was, so every published notice renders as it did. Talkback highlights the joined line while either segment is read. `RedactoNoticeAssisted` reads it too, as React's assisted notice does.
- `show_required_hint` on the served appearance: `false` stops drawing the "Accept the required purposes to confirm." hint above the actions, and its "…for <product> to confirm." form. Other hints still draw, Accept Selected stays held until the required purposes are accepted, and the button carries the reason as its accessibility value, so VoiceOver reads it even with Speak Hints off. Absent or anything else draws it, so every published notice renders as it did.
- `privacy_center_as_text` on the served appearance: `true` draws the translated `privacy_center_anchor_text` as plain text where the Privacy Center link goes (for example "Account Centre > Privacy Centre"), with no link and no tap action, and shows it without a `privacy_center_url`. Blank text hides it. Talkback reads and highlights it as it did the link. Absent or anything else keeps the link, so every published notice renders as it did.
- `show_data_element_controls` on the served appearance: `false` lists each purpose's data elements on one comma-separated line with no tick of their own, and a purpose's tick (or its product's) then takes every enabled data element instead of only the mandatory ones, as does the `MANDATORY` preselection. Absent or anything else keeps a tick on every data element, so every published notice renders and records as it did. The inline and assisted notices are unchanged.

### Changed

- **No loader before the decision** (React 9235732): `RedactoNoticeConsent` draws no card, spinner or glass loader pill while it reads the notice. The read answers "already consented" with a 409, so the loader flashed for one round trip at principals who were then never shown the notice. While the read is in flight the modal draws only a transparent backdrop that still blocks the host's screen; with `blockUI: false` it draws nothing. The card, its dim and its entrance arrive together with the notice (or with its error or configuration dialog), and an already-consented principal gets `onAccept` with nothing painted. A Refresh after a failed read goes back to the transparent backdrop until the new read answers.
- **The idempotency key travels in the request body** (React 162d3a1) as `idempotency_key`, not in the `Idempotency-Key` header, because some proxies strip custom headers. The key is reused across retries exactly as before.

### Fixed

- **A centred Privacy Center logo could cover the top bar's controls.** With `logo_align: center` the logo now stays centred only while it clears the language, bell, account and close controls on both sides; when they leave too little room it moves to the leading edge, in the width that is left, so a tap on a control never lands on the logo. A `right`-aligned logo now sits flush with the far edge, and a centred one on the bar's centre, rather than at the leading side of its 160-point box.
- **The Privacy Center's workspace icon was cropped, and an icon that failed to load left nothing** (React 05b3452). The icon in the top bar is now fitted inside its circle, so even a square icon keeps its corners, on a neutral surface with a thin ring, and the initials show while it loads and if it fails. The sign-in screen shows the icon too when the workspace has no logo, as React's does, instead of going straight to the initials.
- **Activity rows could share an identity** (React 10.1.0). A row is keyed by the `id` the server returns; a row without one, or with an id another row already has, falls back to its position, so the timeline never hands SwiftUI the same key twice and every row draws.
- **A mobile-only sign-in could leave the Privacy Center without a contact** (React 61d18e8). The built-in sign-in by mobile number, and choosing a shared-contact profile, read the contact from the new token with a different rule than the rest of the centre: it skipped `user_data.primary_mobile` and could settle on the token's `user_uuid` or `sub`. Both now resolve it as React does, `contact`, then `primary_email`, then `user_data.primary_email`, `user_data.primary_mobile` and `user_data.org_user_id`, with the top-level `email` and `user_data.email` / `user_data.contact` claims still read ahead of the mobile and the id, so withdraw, regrant, renew and data requests work for a principal with no email. A chosen profile still prefers its own email or mobile to its `org_user_id`.
- **A Privacy Center consent change made in English was recorded in the notice's default language** (React cec0260). The centre leaves `language` off its reads while it is in English, and revoke, regrant and renew reused that value, so an English change carried none and the server stored the notice's default (for example Tamil). They now send the language the visitor acted in, `en` included. Reads are unchanged.

## [2.1.0] - 2026-10-21

Brings the SDK to parity with the React SDK on staging (`10.4.0-beta.1`).

### Added

- **Published Privacy Center settings** (React #737): `RedactoPrivacyCenter` fetches the settings published in the Redacto console for the organisation and the visitor's language, again on each language switch, cached for five minutes. It never waits for them and never fails because of them: with nothing published, or if the request fails, it renders as before. They drive the branding (style, colours, font, display name, logo, logo height, corner radius), the menu (order, labels, enabled sections; a section switched off can't be opened, and notifications off removes the bell), a welcome message, the request types, grievance categories and revoke-on-erasure choice in the request form, the default withdraw warning, enabled languages and the default one, the footer (links, which wrap onto more rows, privacy policy, contact lines, copyright, "Powered by") and the sign-in screen. A response for an organisation or language the visitor has since left is dropped, and new host tokens for another organisation go back to the defaults until its settings arrive. Once settings are published, Urdu, Sindhi and Kashmiri render right to left; switching direction keeps the screen's state.
- **`PrivacyCenterSettings` overrides**: `branding`, `signIn`, `portal`, `languages` and `footer` groups, merged field by field over what was published and validated like it. `theme` still works as an alias for `branding.style`. A `languages` override applies from the first screen, whether or not anything is published or the fetch succeeds; a language the visitor switches to later is never undone by a fetch.
- **Built-in OTP sign-in** (`builtInSignIn`, off by default): with no access token, the Privacy Center asks for a mobile number or email, sends a one-time code (resend after 50 seconds) and signs in with the issued tokens through the existing token store. Layout (card, split or minimal), background, copy, channels, default country code, notice line and support link come from the settings; the organisation and workspace from `organisationUuid` and `workspaceUuid`, both needed without a token (without them it says the organisation is unavailable and sends nothing). The session-expired screen offers signing in again when the host passed no `onBack`.
- **Lifecycle callbacks**: `onReady` (once; a centre opened before the host has a token reports it when the token arrives), `onConsentChange` (withdraw, regrant or renew, with the purpose, product, data elements and nominator), `onRequestSubmit` (case id, case uuid, request type and product) and `onSignOut` (`.user`, `.timeout`, `.sessionExpired`). The closures from the latest render are the ones called.
- **Inactivity sign-out**: with `portal.session_timeout_minutes` set, the visitor is signed out after that long without activity, including on return from the background past the deadline, and lands on the session-expired screen. Touches anywhere in the Privacy Center's window, sheets included, and typing in its text fields count as activity. A session the host brings back with new tokens is timed again; a timeout under half a minute rounds to 0 and leaves the timer off.
- **The notice's chrome is translated** (React 432d9f3, 49ceb7c): the yes/no controls, the confirm dialog, the verification panel, the privacy policy label and the confirm hints follow the notice's language, in English and the 22 languages of the 8th Schedule. A language code matches whatever its case, and a bare or region-tagged code finds its bundle.
- **The selection control reaches the data elements** (React 46e5506): a notice set to radio or dropdown draws that control on every answerable data element row.
- **The inline notice runs the confirm step** (React 80c68a0, 4bd8ef2, 6f98d02, 349de4f): with confirm-before-submit on, `RedactoNoticeConsentInline` asks before its automatic submission. Declining holds that selection back without silencing a later change, it never asks again about a submission it made, a failed submission asks again, and a new access token releases a refusal.
- **`baseUrl` takes the Redacto API host** (for example `https://api.redacto.io`) on `RedactoNoticeConsent`, `RedactoNoticeConsentInline`, `RedactoNoticeAssisted`, `RedactoPrivacyCenter`, `ConsentNoticeViewModel`, `ConsentInlineViewModel`, `PrivacyCenterStore`, `PrivacyCenterAPI`, `PrivacyCenterHTTPClient`, `TokenStore` and the `ConsentAPI` parameter types. From the host the SDK derives the consent server (`{host}/consent`), the consent ledger (`{host}/consent-ledger`) and the user service for Privacy Center branding (`{host}/user/api/0`). Requests route as they do with the consent server URL and a ledger configured, except that sandbox notice audio comes from the ledger, as a JWT session's does. A `baseUrl` ending in `/consent-ledger` is read as its host.
- With the host, `PrivacyCenterStore.baseUrl` and `ledgerBaseUrl` report the derived consent server and ledger URLs.
- A one-time warning per process (`os.Logger`, subsystem `io.redacto.RedactoConsentSDK`, category `baseUrl`) when a deprecated form below is used.
- **`slug` is optional**: `RedactoPrivacyCenter` takes `slug: String? = nil` and `PrivacyCenterStore` defaults it to `""`. The branding is read only by organisation, for the one in the access token, the sandbox config or `organisationUuid`, from `{host}/user/api/0/public/org-branding/{organisation_uuid}`, which returns the same branding (`PublicBrandConfigOut`) as the by-slug route. With no organisation known, none is requested; a token that arrives later loads it. Existing calls compile unchanged.

### Changed

- **The Privacy Center applies the organisation's font** (React 437cad5, 827b196), resolved through the font catalogue the notice uses, when the family is installed on the device. An organisation with no font keeps the system font.
- **Ticking a purpose or a product heading grants only the purpose's mandatory data elements** (React 69505da, 6e9016a), or every live one when it has none. Ticking a product used to grant every enabled element under it, recording consent for optional data the visitor never chose.
- **The part-answered dropdown row reads "Partly"**, not "Mixed" (React d3d3875), in every language.
- **A product section opens from its whole heading row** (React d5efc34), not only its chevron and name.
- **A switch has two positions** (React 6146b05): a partly ticked product section drawn as switches shows off, and the next tap asks for all of it. Checkboxes keep the dash.
- **Accept All behind the verification step shows what it will record** (React b851342, dae7b52, d81fab9): the rows tick while the code is typed, and Accept Selected puts the visitor's own ticks back.
- `AppearanceStyle` is `Sendable`, and `PrivacyCenterTheme` gains `accent`, `fontFamily`, `cornerRadius` and `font(size:weight:)`.

### Deprecated

- **The consent server URL as `baseUrl`** (`https://api.redacto.io/consent`). It keeps working exactly as before: the same requests, including the consent-server fallbacks when no `ledgerBaseUrl` is passed. Pass the API host instead.
- **`ledgerBaseUrl`.** It is ignored with the API host as `baseUrl` (a one-time warning says so) and still works as before with the consent server URL. Swift cannot deprecate a single parameter, so this is documented on each initializer and logged at runtime; existing code compiles unchanged.
- **`slug` on `RedactoPrivacyCenter` and `PrivacyCenterStore`.** It is ignored: passing it logs a one-time warning and changes nothing. The organisation comes from the access token, or from `organisationUuid` and `workspaceUuid`. It will be removed in a future major release.

### Fixed

- **The Privacy Center sent custom domains, proxies and localhost to the staging user service** (React c0b296c, 14ff2cf, 9e2b52c). The user service (branding) is now taken from the origin of the `baseUrl` you pass, falling back to production, never staging.

### Not ported

- Custom CSS, the `data-redacto-part` hooks, the CSS theme variables and the `seo` settings are web-only and have no native equivalent. `RedactoNoticePreview` (the console's live preview) and the JS SDK's hosted Privacy Center iframe are web-only too.
- The inline notice's confirm step is a system alert in English, as React's inline notice draws its dialog in English.

## [2.0.0] - 2026-09-29

The first release published since `1.1.0`: it ships everything under `[1.2.0-beta.0]` and `[1.2.0]` below, plus the changes here. It brings every surface to parity with the React SDK, which is the reference implementation. It is a major version: `baseUrl` is now required, errors arrive as `RedactoAPIError.api`, `ConsentStatus` gains a case and the modal draws its own backdrop. See _Migrating from 1.x_ in the README.

### Added

- **Console-set appearance** (React #703): colours, style (classic, minimal, soft, glass), radii, layout, position, backdrop, max width, logo size and position, text scale, motion, phone footer, collapsible sections, switches, TTS highlight and dark mode, applied to the modal, inline and assisted notices. Host `settings` override the console; the console overrides the defaults. CSS-only features (custom CSS, CSS variables) have no native equivalent and are ignored.
- **Consent language on the record**: the modal and assisted submits send the BCP-47 code of the language the notice was read in.
- **Assisted notice**: its own copy in all 23 languages React ships, audio narration with highlighting, product policy links and the DPO footer.
- **Privacy Center**:
  - DSR form: product step; erasure "revoke consent on fulfilment" choice; nomination by email or mobile; correction by field with both values required; access time period.
  - Notification hub: bell, sheet and full page.
  - Case pages: request-details tab, document-request uploads, opening attachments, and a composer locked on finalised cases.
  - Consent Manager: My Consents / Managing tabs, product and purpose views, CSV export, TRANSFERRED chip, and nominator error messages.
  - Shell: activity timeline, receipts paging, workspace branding, account menu with sign-out, session-expired screen, and token re-sync with `onTokensRefreshed`.
  - Localisation: all 23 string bundles regenerated from React's translations.

### Changed

- **Breaking:** `baseUrl` is required on `RedactoNoticeConsent`, `RedactoNoticeConsentInline` and `RedactoNoticeAssisted`, and there is no built-in host: a missing or blank value fails with "baseUrl is required" before any request. `RedactoConstants.defaultConsentAPIBaseURL` is removed.
- **Breaking (visual):** the modal fills its container, dims it and places the card from the appearance, as React does.
- The modal re-reads when `noticeId`, the tokens, `language`, `applicationId`, `ledgerBaseUrl`, `validateAgainst`, `includeFullyConsentedData` or the sandbox inputs change. A failed load shows React's error dialog with Refresh, and bad props show a configuration error.
- Locking follows React. On a reconsent, purposes already consented are locked and listed first. Otherwise, rows lock only in fully-consented review mode, which now needs only every row to be `selected`.
- The saved purpose order applies to single-product notices (rows, payload and narration). The additional-text footer shows without a privacy-center link. Language labels are native, and TTS falls back to the default language.
- Assisted: one flat purpose list in product order, submitted one row per purpose, as React does. Purpose pre-selection is seeded on load and reset, and the notice is re-read when the organisation, workspace, notice or `baseUrl` changes.
- Modify consent follows React: revoke when active, regrant when withdrawn or revoked, renew when expired, nothing when declined.
- Privacy Center dates are formatted in the chosen language and accept timestamps without a timezone. Users no longer see raw decoding errors. A dead refresh token stops retrying.
- Guardian (DigiLocker) initiate and status each make one request; a URL that cannot be built throws instead of crashing.
- A request the server redirects (for example `/notifications` to `/notifications/`) keeps its credential. URLSession drops `Authorization` on a redirect where a browser keeps it, so the notification list answered 401.
- The inline notice reads from the ledger when `ledgerBaseUrl` is set, as the modal does. A magic link (`applicationId`) and a read with no token stay on the consent server, which alone serves `specific_uuid` and the tokenless `get-notice`.
- The notice's text sits at the web's 1.5x line height, its buttons are the web's 39pt, a medium weight the font lacks (Arial) draws regular as the browser does, and the phone card uses the full safe area. The notice now measures the same as the React SDK's at the same width.
- The notice follows the user's text-size setting. At the default size it measures exactly as the React SDK's; a larger setting grows its text along iOS's body-text curve, up to twice the default. The guardian form now uses the notice's font too.
- The Privacy Center keeps the language the reader picked when the host re-renders (for example after a token refresh); its store is now built once.
- A guardian (DigiLocker) request started for one principal is cancelled when the host swaps the token, and its response is ignored; status polling no longer keeps a dismissed notice alive.
- The notification bell stops polling once the Privacy Center is gone.
- A slower Consent Manager response can no longer replace the list of a newer filter, tab or page.
- A same-host redirect keeps the credential only on the same port.
- An SVG logo renders on iPad, where web views default to desktop layout.
- The Privacy Center keeps its own colour scheme for placeholders and bars when the host prefers the other one.
- A select field shows its value on one left-aligned line.
- Opening the notice requests its audio once, not twice.
- The modal card is as tall as its content, up to its cap. The age check, guardian form and short notices no longer stretch to full height, and a logo lines up with the text instead of centring in a wide box.

### Fixed

- The SDK builds with Xcode 15.4 (Swift 5.10) again: two tasks read a weakly captured `self` from their enclosing closure, which only Xcode 16 accepts. A new iOS CI workflow builds and tests every iOS change on the release runner's toolchain.
- **A notice with any blank field never rendered.** The ledger and the consent server both send a blank `logo_url`, `privacy_center_url`, colour, font, heading, button label or purpose `description` as `null`, and the notice decoder required every one of them, so the read threw a decoding error and nothing appeared. Those fields now decode `null` or absent as empty, which the views already treat as "not set"; the modal falls back to its default heading and button labels for an empty one. A legacy recorded grant with no `status`, `needs_reconsent` or `data_elements`, and a malformed `dpo_info` or `products` block, no longer fail the notice either.
- **The modal notice showed a spinner forever for a user who had already consented.** On a 409 it called `onAccept` but never left the loading state. It now renders nothing, as React does.
- **The review-mode button reopened the consent form instead of handing back to the host.** For a fully consented user (`includeFullyConsentedData`) the button now calls `onAccept`, and its default label is "Continue", matching React.
- **The inline notice never told the host it was valid until the user tapped something.** `onValidationChange` and auto-submit now run as soon as the notice loads, so a notice with nothing required (or satisfied by pre-selection) reports `true` and submits without a tap. `onValidationChange` fires only when the value changes.
- **The inline notice ignored the notice's pre-selection setting.** `MANDATORY` and `ALL` now seed the ticks, as in React.
- **The inline notice re-read itself, and dropped the reader's ticks, every time its view reappeared** (a List row scrolling back, a navigation pop). It now reads once per identity.
- **The inline notice ignored a new `applicationId`, `noticeUuid`, `language`, org or workspace on a mounted view**, so a 409 for one application kept the notice hidden for the next and the old `specific_uuid` was submitted. A change to any of them now resets the notice and reads again. A new access token also re-reads, so the next principal's 409 and ledger check govern.
- **Privacy Center attachments failed with 422.** Neither upload sent the `payload` part the endpoints require; the DSR upload now carries `organization_uuid`, `uuid`, `is_public`, `allow_ai_processing` and its metadata (and the sandbox identity), and a case upload carries `{"metadata": null}`, as React sends.
- **One unexpected consent status blanked the whole Consent Manager.** `REVOKED` and `WITHDRAWN` now read as the withdrawn state and any other unknown value as `ConsentStatus.unknown`, which renders with no actions.
- **A case thread failed to load, and reported an error every 10 seconds, when a document request had null fields** or a message had an unknown `message_type` or `sender_role`. Null text fields decode as empty, an unknown message type as a plain message.
- An upload response without `file_name` or `file_size` no longer fails an upload that succeeded.
- A case message from a `sender_role` this release does not know is kept as `SenderRole.other` and shown on the received side under the sender's email (or the time alone), never attributed to "You" or "Privacy team".
- An inline submit still in flight when the identity or access token changes no longer calls `onAccept` or submits the previous notice under the new identity; the old configuration is dropped at once and the new identity still auto-submits once its read lands.

### Changed

- **Breaking:** `ConsentStatus` gains an `unknown` case; an exhaustive `switch` over it needs one more branch.
- **Breaking:** a failed HTTP response from the notice and inline APIs now throws `RedactoAPIError.api(status:code:message:)`, instead of `.unauthorized`, `.forbidden`, `.notFound`, `.alreadyConsented`, `.invalidRequest`, `.validationError` or `.serverError` with fixed SDK copy. Those cases stay in the enum but are no longer thrown for an HTTP status. `message` is the server's `message` or `detail` when the body has one, otherwise a status-based SDK message (401, 403, 5xx) or the caller's fallback; `errorCode` is the server's `error_code` when present and `nil` otherwise. Match on `error.statusCode` (for example `error.statusCode == 409` for an existing consent) and `error.errorCode` instead; `statusCode` returns the same value for the old cases, so a `statusCode` check works against both.

## [1.2.0-beta.0] - 2026-08-13

Never published: the release workflow rejected a pre-release version, so the public repo and CocoaPods stayed at `1.1.0`. Everything here and under `[1.2.0]` ships in `2.0.0`.

### Added

- Sandbox mode for `RedactoNoticeConsent` and `RedactoPrivacyCenter` via a pasted static token, reaching parity with the React / React Native / Flutter SDKs (#552). A new `SandboxConfig` carries the org/workspace and acting test identity; the notice and Privacy Center send the static `X-Consent-Token` instead of a live JWT when configured.
- "Accept All" button on the notice, alongside a re-laid-out footer (#588). Required data elements start unchecked, so the accept button was disabled until each was ticked by hand; Accept All is a one-click shortcut that submits the full explicit purpose list. The footer switches layout on `horizontalSizeClass` and emits actions in visual order so focus order follows. Host API and payload shape are unchanged.

### Fixed

- Privacy Center now sends the acting sandbox identity (`org_user_id` / `primary_email` / `primary_mobile`) on requested-document submit, receipts and document uploads (#598). In sandbox mode the static token carries no identity, so these principal-scoped calls previously failed with "Sandbox request requires a user identifier". The live JWT path is unchanged.

## [1.2.0] - 2026-07-28

### Added

- Per-purpose revoke warning message in the Privacy Center, reaching parity with the React SDK. `PurposeItem` and `UserConsent` decode a new optional `revoke_warning_message` (surfaced as `revokeWarningMessage`) from the Privacy Center user-consents response, and `ConsentManagerNormalization` threads it through. The revoke confirmation modal shows the admin's custom message when present and non-empty, otherwise the localized default. Mirrors the React SDK's `revoke_warning_message || t('revokeConsentWarning')`.

### Changed

- Aligned the default revoke-warning copy with the React SDK. A new localized `revokeConsentWarning` string (English: "If you revoke this consent, you may lose access to certain features that rely on this data.") is now the fallback shown in the revoke confirmation modal when no custom message is set, replacing the previous `revokeConfirmBody` copy at that site. Localized across all 23 Privacy Center languages, sourced from the React SDK's translations. `revokeConfirmBody` is retained.

### Fixed

- `RedactoConsentInline` reads the notice from the authenticated `notices/{notice_uuid}` endpoint whenever an access token is available, instead of the tokenless `notices/get-notice/{notice_uuid}`. Only the consent server serves the tokenless path, so pointing `baseUrl` at the Go consent ledger failed with 404 `Resource not found`; `notices/{notice_uuid}` is served by both backends and returns the caller's consent overlay (and 409 `CONSENT_ALREADY_PROVIDED`). `ConsentAPI.FetchInlineConsentContentParams` takes a new optional `accessToken`; without one the tokenless path is unchanged.
- `ConsentInlineViewModel.updateAccessToken(_:)` re-reads the notice when the first read was tokenless, so a token that arrives after the view appears switches to the authenticated endpoint instead of leaving the unauthenticated content on screen. A later token change does not refetch. `performFetch()` also clears `hasAlreadyConsented`, so a 409 for one principal cannot blank the view for the next one.

## [1.1.0] - 2026-06-15

> Aligns the published release line. `RedactoConsentSDK` was already on CocoaPods and SPM at `1.0.0` (a pre–Privacy Center cut). This is the first 1.x release to ship the Privacy Center, and it also adds the My Receipt screen and the "no data" empty state. The Privacy Center work was previously tracked internally as `0.1.0`, which was never published.

### Added

- `RedactoPrivacyCenter` SwiftUI module with full feature parity with the React Native SDK:
  - Consent Manager screen (direct/nominated tabs, search, product filters, paginated list, modify/revoke/regrant/renew via modal).
  - DSR Form screen (request type selector, purposes/data elements, correction fields, grievance types, nomination, time period, supporting docs upload, success screen with case ID).
  - Activity Log screen (paginated, status badges, timestamps).
  - Case History + Case Details screens (status tabs, message thread with 10s polling, attachments, document request cards).
- My Receipt (consent receipts) screen: a new "Receipts" tab that lists a user's consent receipts and lets them export/share a receipt via the system share sheet. Backed by the `Receipt` model, `ReceiptListViewModel`, and new receipt endpoints on `PrivacyCenterAPI`.
- Privacy Center "no data" empty state: the Privacy Center now checks data availability on load (`PrivacyCenterStore.checkDataAvailability()`), showing a loader while checking and a dedicated empty state — with the tab bar hidden — when the user has no consent or request data.
- `PrivacyCenterTheme` with light/dark token sets, injected via SwiftUI environment.
- `PrivacyCenterAPI` actor with single-flight token refresh (`TokenStore`) and 401 retry interceptor.
- `MultipartFormBuilder` for document upload via `URLSession.upload(for:from:)`.
- Localization bundles for 24 languages (English plus Assamese, Bhojpuri, Bengali, Bodo, Dogri, Konkani, Gujarati, Hindi, Kannada, Kashmiri, Maithili, Malayalam, Manipuri, Marathi, Nepali, Odia, Punjabi, Sanskrit, Santali, Sindhi, Tamil, Telugu, Urdu).
- Public re-exports: `RedactoPrivacyCenter`, `PrivacyCenterTheme`, `PrivacyCenterThemeMode`, `PrivacyCenterAPI`, `TokenStore`, `PCStrings`.

### Changed

- `Package.swift` declares `defaultLocalization: "en"` and processes Privacy Center resources.
- `RedactoConsentSDK.podspec` adds `resource_bundles` for shipped strings.
- `RedactoJwtPayload` gains optional `email`, `contact`, `primary_email`, `organisation_name`, `sub` for Privacy Center auth flows.
- Consent Manager aligned to the `GET user-consents` API contract (updated `UserConsent`, `RedactoJwtPayload`, `PrivacyCenterAPI`, and `ConsentManagerViewModel`).
- Removed the status filter from the native Consent Manager / receipts list to match the other platform SDKs.

### Fixed

- Keep revoked-consent purposes raisable in Privacy Center DSAR forms.
- Hardened Privacy Center JSON decoding: lenient `CaseMessage` (optional `documents`/`document_uuids`, uuids derived from documents), `Receipt` (accepts `uuid`/`receipt_uuid`/`id`, optional display fields, `ReceiptDetail` `skip`/`limit` pagination), and optional `dpo_url`.
- Show an error empty state in the receipts list when receipt loading fails.
- Resolve the localized-strings resource bundle under CocoaPods (`Bundle.module` is SwiftPM-only), so the Privacy Center builds and localizes correctly when installed via CocoaPods.

## [0.0.4] - 2026-03-30

### Added

- Initial public iOS SDK dry-run release baseline for Swift Package Manager and CocoaPods.
