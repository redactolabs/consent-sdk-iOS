import XCTest
@testable import RedactoConsentSDK

/// A purpose's `additional_info`, ported from the JS SDK's
/// modal.additional-info.test.ts and purpose-text.test.ts: drawn below the
/// data elements once the purpose is open, translated, and read aloud after
/// them. A notice without it must draw and read exactly as before.
final class PurposeAdditionalInfoTests: XCTestCase {
    private static let info = "Kept for:\n• 7 years after the account closes\n• then deleted"
    private static let hindiInfo = "रखा जाता है:\n• खाता बंद होने के 7 साल बाद तक"
    private static let hindiInfoJSON = #""रखा जाता है:\n• खाता बंद होने के 7 साल बाद तक""#

    private static func purpose(
        _ uuid: String,
        additionalInfo: String? = nil,
        elements: [String] = ["de-email", "de-phone"]
    ) -> ActiveConfigPurpose {
        ActiveConfigPurpose(
            uuid: uuid,
            name: "\(uuid) name",
            description: "\(uuid) description",
            industries: nil,
            dataElements: elements.map {
                ActiveConfigDataElement(uuid: $0, name: $0, description: nil, industries: nil, enabled: true, required: false)
            },
            additionalInfo: additionalInfo
        )
    }

    private static let orders = purpose("p-orders", additionalInfo: info)
    private static let marketing = purpose("p-marketing", elements: ["de-device"])

    private let untranslated: (String, String, String?) -> String = { _, fallback, _ in fallback }

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    /// A notice carrying the purposes and one Hindi translation, through the real decoder.
    private func makeConfig(_ purposes: [ActiveConfigPurpose], hindi: String = "{}") throws -> ActiveConfig {
        let encoded = String(decoding: try JSONEncoder().encode(purposes), as: UTF8.self)
        return try decode(
            ActiveConfig.self,
            #"{"purposes": \#(encoded), "supported_languages_and_translations": {"Hindi": \#(hindi)}}"#
        )
    }

    private func notice(_ config: ActiveConfig, _ language: String) -> (String, String, String?) -> String {
        { NoticeTranslation.text(config, language: language, key: $0, defaultText: $1, itemId: $2) }
    }

    private func assisted(_ config: ActiveConfig, _ language: String) -> (String, String, String?) -> String {
        { AssistedNotice.text(config, language: language, key: $0, fallback: $1, itemId: $2) }
    }

    // MARK: - Decoding

    func testAPurposeReadsItsAdditionalInformationWithItsLineBreaks() throws {
        let purpose = try decode(ActiveConfigPurpose.self, #"""
        {"uuid": "p-1", "name": "Orders", "description": "To deliver", "data_elements": [],
         "additional_info": "Kept for:\n• 7 years after the account closes\n• then deleted"}
        """#)

        XCTAssertEqual(purpose.additionalInfo, Self.info)
    }

    func testAPurposeWithoutItOrWithNullDecodesAsBefore() throws {
        let absent = try decode(
            ActiveConfigPurpose.self,
            #"{"uuid": "p-1", "name": "Orders", "description": "To deliver", "data_elements": []}"#
        )
        let null = try decode(
            ActiveConfigPurpose.self,
            #"{"uuid": "p-1", "name": "Orders", "description": "To deliver", "data_elements": [], "additional_info": null}"#
        )

        XCTAssertNil(absent.additionalInfo)
        XCTAssertNil(null.additionalInfo)
        XCTAssertEqual(null.name, "Orders")
        XCTAssertEqual(null.description, "To deliver")
    }

    func testATranslationCarriesItNextToTheNameAndDescription() throws {
        let hindi = try decode(LanguageTranslation.self, #"""
        {"purposes": {
          "p-1": {"name": "ऑर्डर", "description": "विवरण", "additional_info": \#(Self.hindiInfoJSON)},
          "p-2": {"name": "विपणन", "description": "विवरण"},
          "p-3": {"name": "डिवाइस", "description": "विवरण", "additional_info": null},
          "p-4": "केवल नाम"
        }}
        """#)

        XCTAssertEqual(hindi.purposeAdditionalInfo, ["p-1": Self.hindiInfo])
        XCTAssertEqual(hindi.purposes?["p-1"]?.nameValue, "ऑर्डर")
        XCTAssertEqual(hindi.purposes?["p-1"]?.descriptionValue, "विवरण")
        XCTAssertEqual(hindi.purposes?["p-2"]?.nameValue, "विपणन")
        XCTAssertEqual(hindi.purposes?["p-3"]?.descriptionValue, "विवरण")
        XCTAssertEqual(hindi.purposes?["p-4"]?.nameValue, "केवल नाम")
    }

    func testALanguageWithoutAnyOfItReadsAsBefore() throws {
        let hindi = try decode(
            LanguageTranslation.self,
            #"{"purposes": {"p-1": {"name": "ऑर्डर", "description": "विवरण"}, "p-2": "विपणन"}}"#
        )
        let none = try decode(LanguageTranslation.self, #"{"notice_text": "सूचना"}"#)

        XCTAssertNil(hindi.purposeAdditionalInfo)
        XCTAssertEqual(hindi.purposes?["p-1"]?.descriptionValue, "विवरण")
        XCTAssertNil(none.purposeAdditionalInfo)
        XCTAssertNil(none.purposes)
    }

    func testAMalformedTranslationOfItKeepsTheTranslatedNameAndDescription() throws {
        let hindi = try decode(
            LanguageTranslation.self,
            #"{"purposes": {"p-1": {"name": "ऑर्डर", "description": "विवरण", "additional_info": 7}}}"#
        )

        XCTAssertEqual(hindi.purposes?["p-1"]?.nameValue, "ऑर्डर")
        XCTAssertEqual(hindi.purposes?["p-1"]?.descriptionValue, "विवरण")
        XCTAssertNil(hindi.purposeAdditionalInfo)
    }

    func testThePurposeAudioCarriesItsClip() throws {
        let audio = try decode(TTSAudioDetail.self, #"""
        {"uuid": "a-1", "language": "English", "data_elements_audio": {}, "purposes_audio": {
          "p-1": {"name_audio_url": "a/name", "description_audio_url": "a/desc", "additional_info_audio_url": "a/info"},
          "p-2": {"name_audio_url": "a/name-2", "description_audio_url": "a/desc-2"},
          "p-3": {"name_audio_url": "a/name-3", "description_audio_url": "a/desc-3", "additional_info_audio_url": null}
        }}
        """#)

        XCTAssertEqual(audio.purposesAudio["p-1"]?.additionalInfoAudioUrl, "a/info")
        XCTAssertNil(audio.purposesAudio["p-2"]?.additionalInfoAudioUrl)
        XCTAssertEqual(audio.purposesAudio["p-2"]?.nameAudioUrl, "a/name-2")
        XCTAssertNil(audio.purposesAudio["p-3"]?.additionalInfoAudioUrl)
    }

    // MARK: - Where it is drawn

    func testItIsDrawnLastInTheOpenPurposeWithItsLineBreaksIntact() {
        let disclosure = PurposeDisclosure(Self.orders, translate: untranslated)

        XCTAssertEqual(disclosure.items, [.dataElements, .additionalInfo])
        XCTAssertEqual(disclosure.additionalInfo, Self.info)
        XCTAssertEqual(disclosure.additionalInfo.components(separatedBy: "\n").count, 3)
    }

    func testItFollowsADescriptionPlacedBehindTheChevron() {
        let disclosure = PurposeDisclosure(Self.orders, translate: untranslated, descriptionPlacement: .expanded)

        XCTAssertEqual(disclosure.items, [.description, .dataElements, .additionalInfo])
    }

    func testOnlyItsOuterBlankLinesAreTrimmed() {
        let padded = Self.purpose("p-1", additionalInfo: "\n  \(Self.info)\n \n")

        XCTAssertEqual(PurposeDisclosure(padded, translate: untranslated).additionalInfo, Self.info)
    }

    func testItIsNotDrawnWhenAbsentOrBlank() {
        for blank in [nil, "", "   ", "  \n \n"] as [String?] {
            let disclosure = PurposeDisclosure(Self.purpose("p-1", additionalInfo: blank), translate: untranslated)

            XCTAssertEqual(disclosure.items, [.dataElements])
            XCTAssertEqual(disclosure.additionalInfo, "")
        }
    }

    func testItKeepsAChevronWhenTheDataElementsAreHidden() {
        let withInfo = PurposeDisclosure(Self.orders, translate: untranslated, showsDataElements: false)
        let without = PurposeDisclosure(Self.marketing, translate: untranslated, showsDataElements: false)

        XCTAssertTrue(withInfo.drawsChevron)
        XCTAssertEqual(withInfo.items, [.additionalInfo])
        XCTAssertFalse(without.drawsChevron)
        XCTAssertEqual(without.items, [])
    }

    /// The assisted rows leave disabled data elements out, so a purpose can
    /// reach its row with none to draw.
    func testItIsTheWholeDisclosureOfAPurposeWithNoDataElements() {
        let bare = Self.purpose("p-1", additionalInfo: Self.info, elements: [])

        XCTAssertEqual(PurposeDisclosure(bare, translate: untranslated).items, [.additionalInfo])
        XCTAssertTrue(PurposeDisclosure(bare, translate: untranslated, showsDataElements: false).drawsChevron)
        XCTAssertEqual(PurposeDisclosure(Self.orders, translate: untranslated, showsDataElements: false).items, [.additionalInfo])
    }

    func testARowWithoutItOpensOntoWhatItDidBefore() {
        let rows: [(Bool, PurposeDescriptionPlacement, [PurposeDisclosure.Item], Bool)] = [
            (true, .always, [.dataElements], true),
            (true, .expanded, [.description, .dataElements], true),
            (true, .hidden, [.dataElements], true),
            (false, .always, [], false),
            (false, .expanded, [.description], true),
            (false, .hidden, [], false),
        ]
        for (showsDataElements, placement, items, chevron) in rows {
            let disclosure = PurposeDisclosure(
                Self.marketing,
                translate: untranslated,
                showsDataElements: showsDataElements,
                descriptionPlacement: placement
            )

            XCTAssertEqual(disclosure.items, items)
            XCTAssertEqual(disclosure.drawsChevron, chevron)
        }
        let blankDescription = ActiveConfigPurpose(
            uuid: "p-1", name: "Name", description: "  ", industries: nil, dataElements: []
        )
        XCTAssertFalse(
            PurposeDisclosure(blankDescription, translate: untranslated, showsDataElements: false, descriptionPlacement: .expanded)
                .drawsChevron
        )
    }

    // MARK: - Its language

    func testItIsShownInTheSelectedLanguage() throws {
        let config = try makeConfig(
            [Self.orders],
            hindi: #"{"purposes": {"p-orders": {"name": "ऑर्डर", "description": "विवरण", "additional_info": \#(Self.hindiInfoJSON)}}}"#
        )

        XCTAssertEqual(PurposeDisclosure(Self.orders, translate: notice(config, "Hindi")).additionalInfo, Self.hindiInfo)
        XCTAssertEqual(PurposeDisclosure(Self.orders, translate: assisted(config, "Hindi")).additionalInfo, Self.hindiInfo)
        XCTAssertEqual(PurposeDisclosure(Self.orders, translate: notice(config, "English")).additionalInfo, Self.info)
    }

    func testItFallsBackToTheNoticesOwnTextWhenTheLanguageLacksIt() throws {
        let config = try makeConfig([Self.orders], hindi: #"""
        {"purposes": {"p-orders": {"name": "ऑर्डर", "description": "विवरण"}}}
        """#)
        let blank = try makeConfig([Self.orders], hindi: #"""
        {"purposes": {"p-orders": {"name": "ऑर्डर", "description": "विवरण", "additional_info": "  \n "}}}
        """#)
        let legacy = try makeConfig([Self.orders], hindi: #"{"purposes": {"p-orders": "ऑर्डर"}}"#)

        for config in [config, blank, legacy] {
            XCTAssertEqual(PurposeAdditionalInfo.text(Self.orders, translate: notice(config, "Hindi")), Self.info)
            XCTAssertEqual(PurposeAdditionalInfo.text(Self.orders, translate: assisted(config, "Hindi")), Self.info)
        }
    }

    func testATranslationIsNeverDrawnWhenThePurposesOwnTextIsAbsent() throws {
        let hindi = #"{"purposes": {"p-1": {"name": "ऑर्डर", "description": "विवरण", "additional_info": \#(Self.hindiInfoJSON)}}}"#
        for own in [nil, "", "  \n "] as [String?] {
            let purpose = Self.purpose("p-1", additionalInfo: own)
            let config = try makeConfig([purpose], hindi: hindi)

            XCTAssertEqual(PurposeAdditionalInfo.text(purpose, translate: notice(config, "Hindi")), "")
            XCTAssertEqual(PurposeDisclosure(purpose, translate: notice(config, "Hindi")).items, [.dataElements])
        }
    }

    func testTheNameAndDescriptionTranslateAsBefore() throws {
        let config = try makeConfig([Self.orders, Self.marketing], hindi: #"""
        {"purposes": {
          "p-orders": {"name": "ऑर्डर", "description": "विवरण", "additional_info": \#(Self.hindiInfoJSON)},
          "p-marketing": "विपणन"
        }}
        """#)
        let hindi = notice(config, "Hindi")

        XCTAssertEqual(hindi("purposes.name", "Orders", "p-orders"), "ऑर्डर")
        XCTAssertEqual(hindi("purposes.description", "To deliver", "p-orders"), "विवरण")
        XCTAssertEqual(hindi("purposes.name", "Marketing", "p-marketing"), "विपणन")
        XCTAssertEqual(hindi("purposes.description", "Offers", "p-marketing"), "Offers")
        XCTAssertEqual(hindi("purposes.additional_info", "Own", "p-marketing"), "Own")
    }

    // MARK: - Read aloud

    private static let talkbackUrls = [
        "purpose_name_p-orders": "a/orders-name",
        "purpose_desc_p-orders": "a/orders-description",
        "element_de-email": "a/email",
        "element_de-phone": "a/phone",
        "purpose_additional_info_p-orders": "a/orders-info",
        "purpose_name_p-marketing": "a/marketing-name",
        "purpose_desc_p-marketing": "a/marketing-description",
        "element_de-device": "a/device",
        "purpose_additional_info_p-marketing": "a/marketing-info",
    ]

    private func talkback(_ purposes: [ActiveConfigPurpose], _ appearance: NoticeAppearance? = nil) -> [TTSQueueItem] {
        TTSQueueBuilder.buildQueue(
            urls: Self.talkbackUrls,
            purposes: purposes,
            hasAdditionalText: false,
            hasPrivacyCenterEntry: false,
            hasDpoInfo: false,
            options: NoticeChromeOptions(served: appearance)
        )
    }

    /// The marketing clip is served but its purpose carries no text to read.
    func testTalkbackReadsItAfterTheDataElementsAndBeforeTheNextPurpose() {
        XCTAssertEqual(talkback([Self.orders, Self.marketing]).map(\.url), [
            "a/orders-name",
            "a/orders-description",
            "a/email",
            "a/phone",
            "a/orders-info",
            "a/marketing-name",
            "a/marketing-description",
            "a/device",
        ])
    }

    /// Highlighted and opened like a description behind the chevron.
    func testTalkbackReadsItUnderItsOwnSegment() {
        let clip = talkback([Self.orders]).first { $0.url == "a/orders-info" }

        XCTAssertEqual(clip?.segmentKey, "purpose_additional_info_p-orders")
    }

    func testTalkbackStillReadsItWithTheDataElementsHidden() {
        XCTAssertEqual(talkback([Self.orders], NoticeAppearance(showDataElements: false)).map(\.url), [
            "a/orders-name",
            "a/orders-description",
            "a/orders-info",
        ])
    }

    func testTalkbackSkipsItForABlankOwnText() {
        let blank = Self.purpose("p-orders", additionalInfo: " \n ")

        XCTAssertFalse(talkback([blank]).map(\.url).contains("a/orders-info"))
    }

    func testAssistedNarrationReadsItAfterTheDataElementsAndOpensItsPurpose() throws {
        let audio = try decode(TTSAudioDetail.self, #"""
        {"uuid": "a-1", "language": "English",
         "purposes_audio": {
           "p-orders": {"name_audio_url": "a/orders-name", "description_audio_url": "a/orders-description", "additional_info_audio_url": "a/orders-info"},
           "p-marketing": {"name_audio_url": "a/marketing-name", "description_audio_url": "a/marketing-description", "additional_info_audio_url": "a/marketing-info"}
         },
         "data_elements_audio": {
           "de-email": {"name_audio_url": "a/email"},
           "de-phone": {"name_audio_url": "a/phone"},
           "de-device": {"name_audio_url": "a/device"}
         }}
        """#)
        let purposes = [Self.orders, Self.marketing]
        let clips = AssistedNarration.sequence(audio, config: try makeConfig(purposes), purposes: purposes)

        XCTAssertEqual(clips.map(\.elementId), [
            "purpose-name-p-orders",
            "purpose-description-p-orders",
            "data-element-p-orders-de-email",
            "data-element-p-orders-de-phone",
            "purpose-additional-info-p-orders",
            "purpose-name-p-marketing",
            "purpose-description-p-marketing",
            "data-element-p-marketing-de-device",
        ])
        XCTAssertEqual(clips.first { $0.elementId == "purpose-additional-info-p-orders" }?.url, "a/orders-info")
        XCTAssertEqual(AssistedNarration.purpose(for: "purpose-additional-info-p-orders", in: purposes)?.uuid, "p-orders")
    }
}

// MARK: - The notice view model

@MainActor
final class PurposeAdditionalInfoNoticeTalkbackTests: XCTestCase {
    func testReadingItOpensItsPurpose() {
        let viewModel = ConsentNoticeViewModel(
            noticeId: "notice-1",
            accessToken: "token",
            refreshToken: "refresh",
            baseUrl: NoticeFixtures.baseUrl,
            onAccept: {},
            onDecline: {}
        )
        var orders = NoticeFixtures.purpose(
            NoticeFixtures.orders,
            name: "Order Fulfilment",
            elements: [NoticeFixtures.element(NoticeFixtures.email, name: "Email Address")]
        )
        orders["additional_info"] = "Kept for:\n• 7 years"
        viewModel.content = NoticeFixtures.content(purposes: [orders])
        viewModel.collapsedPurposes[NoticeFixtures.orders] = true
        let segment = "purpose_additional_info_\(NoticeFixtures.orders)"
        viewModel.ttsAudioUrls = [segment: "https://audio.test/info.mp3"]

        viewModel.toggleAudio()

        XCTAssertEqual(viewModel.activeTTSSegmentKey, segment)
        XCTAssertEqual(viewModel.collapsedPurposes[NoticeFixtures.orders], false)
        viewModel.stopAudio()
    }
}
