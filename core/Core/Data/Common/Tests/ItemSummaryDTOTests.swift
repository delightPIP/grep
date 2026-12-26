import CommonData
import ItemDomain
import Testing

/// 서버 자료 한 건 → 도메인 자료(api/openapi.yaml `ItemSummary`).
struct ItemSummaryDTOTests {
    @Test func 모든칸이있을때_도메인으로바꾸면_그대로옮기는지() {
        // given
        let dto = ItemSummaryDTO(
            number: 7, kind: .file, title: "poster.png", source: "png", status: .blocked, blockedReason: .noText,
            listSummary: "요약", summarySource: .user, partialNote: "앞부분만", tags: ["결제"], matchedIn: .imageText,
            savedAt: "2026-11-27T10:00:00+09:00", previewUrl: "https://storage.test/a.png"
        )

        // when
        let item = dto.toDomain()

        // then
        #expect(item == ItemSummary(
            number: 7, kind: .file, title: "poster.png", source: "png", status: .blocked, blockedReason: .noText,
            listSummary: "요약", summarySource: .user, partialNote: "앞부분만", tags: ["결제"], matchedIn: .imageText,
            savedAt: "2026-11-27T10:00:00+09:00", previewUrl: "https://storage.test/a.png"
        ))
    }

    /// 서버 값과 화면 값의 이름이 갈라지면 여기서 드러난다.
    @Test(arguments: [
        ("login_required", BlockedReason.loginRequired), ("access_denied", .accessDenied),
        ("disallowed_url", .disallowedURL), ("encrypted", .encrypted), ("no_text", .noText),
    ])
    func 막힌이유일때_도메인으로바꾸면_같은뜻인지(raw: String, expected: BlockedReason) throws {
        // given
        let reason = try #require(ItemSummaryDTO.BlockedReason(rawValue: raw))
        let dto = ItemSummaryDTO(number: 1, kind: .link, title: "t", status: .blocked, blockedReason: reason, savedAt: "")

        // when
        let item = dto.toDomain()

        // then
        #expect(item.blockedReason == expected)
    }
}
