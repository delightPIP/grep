import BundleDomain
import CommonData

/// 묶음 목록(api/openapi.yaml `listBundles`).
public struct BundleListDTO: Decodable, Equatable, Sendable {
    struct Entry: Decodable, Equatable, Sendable {
        let name: String
        let count: Int
    }

    let bundles: [Entry]

    func toDomain() -> [BundleEntry] {
        bundles.map { BundleEntry(name: $0.name, count: $0.count) }
    }
}

/// 묶음 한 쪽(api/openapi.yaml `getBundle`).
public struct BundlePageDTO: Decodable, Equatable, Sendable {
    let name: String
    let total: Int
    let items: [ItemSummaryDTO]
    let nextCursor: String?

    func toDomain() -> BundlePage {
        BundlePage(name: name, total: total, items: items.map { $0.toDomain() }, nextCursor: nextCursor)
    }
}

/// 묶음에 담은 결과(api/openapi.yaml `addToBundle`).
public struct BundleAddedDTO: Decodable, Equatable, Sendable {
    let name: String
    let count: Int
    let alreadyCount: Int

    func toDomain() -> BundleAdded {
        BundleAdded(name: name, count: count, alreadyCount: alreadyCount)
    }
}
