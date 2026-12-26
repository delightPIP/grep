import CommonData
import ItemDomain

/// 자세히 보기 응답(api/openapi.yaml `ItemDetail`).
public struct ItemDetailDTO: Decodable, Equatable, Sendable {
    let item: ItemSummaryDTO
    let url: String?
    let handoffSummary: String?
    let allTags: [String]
    let bundles: [String]
    let bodyLength: Int?
    let body: String?
    let bodyFromImage: Bool
    let originalUrl: String?
    let previewUrl: String?

    func toDomain() -> ItemDetail {
        ItemDetail(
            item: item.toDomain(), url: url, handoffSummary: handoffSummary, allTags: allTags, bundles: bundles,
            bodyLength: bodyLength, body: body, bodyFromImage: bodyFromImage, originalUrl: originalUrl, previewUrl: previewUrl
        )
    }
}

/// 고치기 요청(api/openapi.yaml `reviseItem`). nil인 칸은 보내지 않는다.
public struct ItemRevisionDTO: Encodable, Equatable, Sendable {
    let title: String?
    let summary: String?
    let removeTags: [String]?
}
