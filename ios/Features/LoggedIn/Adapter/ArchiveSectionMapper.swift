import FeatureArchiveInterface
import FeatureLoggedInUI
import Foundation

/// core `ArchiveState`의 구역 값을 보관함 구역 화면 모델로 바꾼다(#213, ARC-007).
/// 차례·낱말은 웹 `web/features/archive/archive.tsx`와 같다: 전체 → 묶음 → 저장한 찾기 → 형식 → 출처 → 날짜 → 태그.
enum ArchiveSectionMapper {
    private static let formatLabel = ["link": "링크", "text": "글", "image": "이미지", "file": "파일"]
    private static let dateLabel = ["today": "오늘", "week": "이번 주", "month": "이번 달", "earlier": "그 전"]
    private static let groupOrder: [AutoGroup] = [.format, .source, .date, .tag]

    /// 구역과, 칸 열쇠에서 거르기 조건을 찾는 표.
    static func sections(for state: ArchiveState) -> (sections: [ArchiveSection], filters: [String: ArchiveFilter]) {
        var filters: [String: ArchiveFilter] = [:]
        func entry(_ filter: ArchiveFilter, label: String, count: Int?) -> ArchiveSectionEntry {
            let id = key(filter)
            filters[id] = filter
            return ArchiveSectionEntry(id: id, label: label, count: count, isCurrent: state.filter == filter)
        }

        var sections = [ArchiveSection(id: "all", title: nil, entries: [entry(.all, label: "전체", count: nil)])]
        // 묶음은 0건도 보인다(ARC-003 규칙 18). 묶음이 하나도 없으면 구역을 뺀다.
        if !state.bundles.isEmpty {
            sections.append(ArchiveSection(id: "bundle", title: "묶음", entries: state.bundles.map {
                entry(.bundle(name: $0.name), label: $0.name, count: $0.count)
            }))
        }
        // 0건 저장한 찾기는 숨긴다(ARC-012).
        let searches = state.savedSearches.filter { $0.count > 0 }
        if !searches.isEmpty {
            sections.append(ArchiveSection(id: "savedSearch", title: "저장한 찾기", entries: searches.map {
                entry(.savedSearch(query: $0.query), label: $0.query, count: $0.count)
            }))
        }
        for group in groupOrder {
            let entries = state.groups.filter { $0.group == group && $0.count > 0 }
            guard !entries.isEmpty else { continue }
            sections.append(ArchiveSection(id: group.rawValue, title: groupTitle(group), entries: entries.map {
                entry(.auto(group: group, value: $0.value), label: autoLabel(group: group, value: $0.value), count: $0.count)
            }))
        }
        return (sections, filters)
    }

    /// 날짜 낱말(ARC-007 규칙 12, 웹 `periodChoices`). 지난달보다 오래된 것은 그 앞 두 달을 `N월`로 보인다.
    static func periodChoices(now: Date, calendar: Calendar = .current) -> [String] {
        let month = calendar.component(.month, from: now)
        func monthBack(_ back: Int) -> String { "\((month - back + 11) % 12 + 1)월" }
        return ["오늘", "어제", "이번주", "지난주", "이번달", "지난달", monthBack(2), monthBack(3)]
    }

    /// 날짜를 겹쳐 걸 수 있는 조건(웹 `canAddPeriod`). 묶음·저장한 찾기는 core가 날짜를 고르면 전체로 바꾸고, 날짜 묶음은 이미 날짜다.
    static func canAddPeriod(_ filter: ArchiveFilter) -> Bool {
        switch filter {
        case .all: true
        case .auto(let group, _): group != .date
        case .bundle, .savedSearch: false
        }
    }

    /// 첫 화면인가(웹 `isArchiveHome`). 아무 조건도 날짜도 걸리지 않았을 때다.
    static func isHome(_ state: ArchiveState) -> Bool {
        state.filter == .all && state.period == nil
    }

    /// 걸린 조건의 건수(웹 `knownCount`). 날짜가 겹치면 모르고, 전체는 위 상태줄이 보인다.
    static func knownCount(_ state: ArchiveState) -> Int? {
        guard state.period == nil else { return nil }
        switch state.filter {
        case .all:
            return nil
        case .auto(let group, let value):
            return state.groups.first { $0.group == group && $0.value == value }?.count
        case .bundle(let name):
            return state.bundles.first { $0.name == name }?.count
        case .savedSearch(let query):
            return state.savedSearches.first { $0.query == query }?.count
        }
    }

    /// 찾기 결과 머리줄 끝에 둘 것(ARC-012 규칙 10·11). 찾기 칸으로 찾은 것이면 저장됐는지만 알리고, 구역에서 연 것이면 `지우기`를 둔다.
    static func savedSearchControl(_ state: ArchiveState, typedQuery: String?) -> ArchiveSavedSearchControl? {
        guard case .savedSearch(let query) = state.filter else { return nil }
        let isSaved = state.savedSearches.contains { spaceNormalized($0.query) == spaceNormalized(query) }
        guard isSaved else { return .save }
        return query == typedQuery ? .saved : .delete
    }

    /// 같은 검색어인지는 앞뒤 공백을 지우고 낱말 사이 공백을 하나로 줄여 본다(ARC-012 규칙 2).
    private static func spaceNormalized(_ query: String) -> String {
        query.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// 형식 이미지 묶음이면 격자로 그린다(웹 `isImageFilter`).
    static func isImageGrid(_ filter: ArchiveFilter) -> Bool {
        filter == .auto(group: .format, value: "image")
    }

    /// 목록 머리 이름에 걸린 날짜를 붙인다(웹 `archiveTitle`).
    static func title(for filter: ArchiveFilter, period: String?) -> String {
        guard let period else { return title(for: filter) }
        return filter == .all ? period : "\(title(for: filter)) · \(period)"
    }

    /// 목록 머리 이름(웹 `filterTitle`).
    static func title(for filter: ArchiveFilter) -> String {
        switch filter {
        case .all: "전체"
        case .auto(let group, let value): "\(groupTitle(group)) · \(autoLabel(group: group, value: value))"
        case .bundle(let name): "묶음 \(name)"
        case .savedSearch(let query): "찾기 \(query)"
        }
    }

    private static func groupTitle(_ group: AutoGroup) -> String {
        switch group {
        case .format: "형식"
        case .source: "출처"
        case .date: "날짜"
        case .tag: "태그 (AI 추정)"
        }
    }

    /// ARC-007 값의 낱말. 형식·날짜는 정책 값, 출처의 `direct`는 `직접 넣음`, 태그는 `#`을 붙인다.
    private static func autoLabel(group: AutoGroup, value: String) -> String {
        switch group {
        case .format: formatLabel[value] ?? value
        case .date: dateLabel[value] ?? value
        case .source: value == "direct" ? "직접 넣음" : value
        case .tag: "#\(value)"
        }
    }

    private static func key(_ filter: ArchiveFilter) -> String {
        switch filter {
        case .all: "all"
        case .auto(let group, let value): "auto:\(group.rawValue):\(value)"
        case .bundle(let name): "bundle:\(name)"
        case .savedSearch(let query): "savedSearch:\(query)"
        }
    }
}
