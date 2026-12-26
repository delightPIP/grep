import CommonData
import Foundation
import Testing

/// 목록 한 줄의 미리보기 주소(#305, openapi `ItemSummary.previewUrl`). 이미지만 서명 URL, 나머지는 null.
struct ItemSummaryPreviewTests {
    private let imageJSON = #"{"number":1,"kind":"file","title":"poster.png","source":"png","status":"ready","blockedReason":null,"listSummary":null,"summarySource":null,"partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00","previewUrl":"https://storage.test/items/a.png?expires=600"}"#
    private let oldJSON = #"{"number":2,"kind":"link","title":"링크","source":"example.com","status":"ready","blockedReason":null,"listSummary":null,"summarySource":null,"partialNote":null,"tags":[],"matchedIn":null,"savedAt":"2026-11-27T10:00:00+09:00"}"#

    @Test func 서버가미리보기주소를주면_디코드하면_그주소를담는지() throws {
        // given / when
        let item = try JSONDecoder().decode(ItemSummaryDTO.self, from: Data(imageJSON.utf8)).toDomain()

        // then
        #expect(item.previewUrl == "https://storage.test/items/a.png?expires=600")
    }

    @Test func 미리보기필드가없는예전응답이면_디코드하면_nil인지() throws {
        // given / when
        let item = try JSONDecoder().decode(ItemSummaryDTO.self, from: Data(oldJSON.utf8)).toDomain()

        // then
        #expect(item.previewUrl == nil)
    }
}
