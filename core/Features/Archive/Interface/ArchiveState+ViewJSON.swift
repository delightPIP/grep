import PresentationCommon
import SearchDomain

// 보관함 칸의 화면 계약 JSON. 원본은 `web/support/view-state.ts`의 `ArchiveState`다.

extension ArchiveFilter {
    public var viewJSON: ViewJSON {
        switch self {
        case .all: .kind("all")
        case .auto(let group, let value): .kind("auto", ["group": .string(group.rawValue), "value": .string(value)])
        case .bundle(let name): .kind("bundle", ["name": .string(name)])
        case .savedSearch(let query): .kind("savedSearch", ["query": .string(query)])
        }
    }
}

extension ArchiveState {
    public var viewJSON: ViewJSON {
        .object([
            "groups": .array(groups.map {
                .object(["group": .string($0.group.rawValue), "value": .string($0.value), "count": .int($0.count)])
            }),
            "bundles": bundles.viewJSON,
            "savedSearches": savedSearches.viewJSON,
            "filter": filter.viewJSON,
            "period": period.map(ViewJSON.string) ?? .null,
            "items": items.viewJSON,
            "hasMore": .bool(hasMore),
            "total": .optional(total),
            "pickError": pickError.map(ViewJSON.string) ?? .null,
            "status": .string(status.rawValue),
        ])
    }
}
