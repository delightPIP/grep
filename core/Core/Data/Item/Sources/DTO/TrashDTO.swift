import CommonData
import ItemDomain

/// 옮긴 자료(api/openapi.yaml `trashItems`·`restoreItems`).
public struct MovedItemsDTO: Decodable, Equatable, Sendable {
    struct Item: Decodable, Equatable, Sendable {
        let number: Int
        let title: String
    }

    let items: [Item]

    func toDomain() -> [ItemRef] {
        items.map { ItemRef(number: $0.number, title: $0.title) }
    }
}

/// 휴지통 한 쪽(api/openapi.yaml `listTrash`).
public struct TrashPageDTO: Decodable, Equatable, Sendable {
    struct Entry: Decodable, Equatable, Sendable {
        let item: ItemSummaryDTO
        let trashedAt: String
        let daysLeft: Int

        func toDomain() -> TrashEntry {
            TrashEntry(item: item.toDomain(), trashedAt: trashedAt, daysLeft: daysLeft)
        }
    }

    let items: [Entry]
    let total: Int
    let nextCursor: String?
}
