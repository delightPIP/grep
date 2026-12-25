import ItemDomain
import PresentationCommon
import Testing

/// 목록 한 줄의 화면 계약 JSON에 담는 미리보기 주소(#305). 이미지만 서명 URL, 나머지는 null.
struct ItemSummaryViewJSONTests {
    private func item(previewUrl: String?) -> ItemSummary {
        ItemSummary(
            number: 1, kind: .file, title: "poster.png", source: "png", status: .ready, tags: [],
            savedAt: "2026-11-27T10:00:00+09:00", previewUrl: previewUrl
        )
    }

    @Test func 미리보기주소가있을때_화면JSON으로바꾸고되읽으면_주소가그대로인지() {
        // given
        let item = item(previewUrl: "https://storage.test/items/a.png?expires=600")

        // when
        let json = item.viewJSON
        let decoded = ItemSummary(viewJSON: json)

        // then
        #expect(json["previewUrl"] == .string("https://storage.test/items/a.png?expires=600"))
        #expect(decoded == item)
    }

    @Test func 미리보기주소가없을때_화면JSON으로바꾸면_previewUrl키가null인지() {
        // given
        let item = item(previewUrl: nil)

        // when / then
        #expect(item.viewJSON["previewUrl"] == .null)
    }
}
