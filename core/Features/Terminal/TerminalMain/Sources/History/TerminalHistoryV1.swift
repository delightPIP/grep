import BundleDomain
import CommonDomain
import ConnectionDomain
import FeatureTerminalInterface
import HandoffDomain
import ItemDomain
import PresentationCommon
import SearchDomain
import TerminalDomain

/// 버전 1 기록(#68~#179)의 줄을 읽는다. 쓰지는 않는다(새 기록은 버전 2, 코어 화면 계약 JSON).
/// 읽기만 하므로 줄 종류를 더해도 고치지 않는다. 값 하나하나의 모양은 화면 계약 JSON과 같다.
enum TerminalHistoryV1 {
    private static let blockedReasonKey = "blockedReason"

    /// 읽지 못하는 줄이면 nil.
    static func line(_ json: ViewJSON) -> TerminalViewState.Line? {
        StoredLine(json: withViewNames(json))?.line
    }

    /// 버전 1은 막힌 이유만 API 값(`login_required`)으로 남겼다. 화면 계약 이름(`loginRequired`)으로 바꾼다.
    private static func withViewNames(_ json: ViewJSON) -> ViewJSON {
        switch json {
        case .array(let values):
            .array(values.map(withViewNames))
        case .object(let fields):
            .object(Dictionary(uniqueKeysWithValues: fields.map { key, value in
                (key, key == blockedReasonKey ? blockedReasonName(value) : withViewNames(value))
            }))
        case .null, .bool, .int, .string:
            json
        }
    }

    private static func blockedReasonName(_ json: ViewJSON) -> ViewJSON {
        json.string.flatMap(BlockedReason.init(rawValue:)).map { .string($0.viewName) } ?? json
    }
}

/// 출력 한 줄. 줄 종류마다 쓰는 칸만 채운다.
private struct StoredLine {
    enum Kind: String {
        case prompt, unknownCommand, missingArgument, missingTag, saved, alreadySaved, inTrash, saveFailed
        case recentList, searchResult, noResults, picked, notFound, invalidNumber, handedOff, handoffFailed
        case commandFailed, handoffConfirm, cancelled, welcome, guide, about, reconnected
        case dropConfirm, dropped, revived, binList, binEmptyConfirm, binEmptied
        case revised, tagsRemoved, samplesSaved, unpicked, pickCleared, signOutEverywhereConfirm
        case bundleList, bundleAdded, bundleView, bundleNotFound, bundleUnpicked, notInBundle
        case bundleDeleteConfirm, bundleDeleted, bundleNameInvalid, itemDetail, oneNumberOnly
        case searchSaved, savedSearchList, savedSearchPeriod, savedSearchTooLong, savedSearchDeleteConfirm
        case savedSearchDeleted, savedSearchNotFound, importPrompt, importProgress, importFinished, folderHint
        case connectionList, disconnectConfirm, disconnected, connectionNotFound, connectionEnded
        case importSuggest
    }

    let kind: Kind
    private let json: ViewJSON

    init?(json: ViewJSON) {
        guard let kind = json["kind"]?.string.flatMap(Kind.init(rawValue:)) else { return nil }
        self.kind = kind
        self.json = json
    }

    private var text: String? { json["text"]?.string }
    private var suggestion: String? { json["suggestion"]?.string }
    private var command: String? { json["command"]?.string }
    private var reason: String? { json["reason"]?.string }
    private var name: String? { json["name"]?.string }
    private var number: Int? { json["number"]?.int }
    private var total: Int? { json["total"]?.int }
    private var count: Int? { json["count"]?.int }
    private var extraCount: Int? { json["extraCount"]?.int }
    private var firstNumber: Int? { json["firstNumber"]?.int }
    private var lastNumber: Int? { json["lastNumber"]?.int }
    private var hasMore: Bool? { json["hasMore"]?.bool }
    /// 참·거짓 하나를 쓰는 줄의 값(찾아둔 여부, 이미 찾아둠·이미 끊김).
    private var flag: Bool? { json["flag"]?.bool }
    private var numbers: [Int]? { json.ints("numbers") }
    private var tags: [String]? { json.strings("tags") }
    private var urls: [String]? { json.strings("urls") }
    private var items: [ItemSummary]? { [ItemSummary](viewJSON: json["items"]) }
    /// 0건 줄의 뜻이 가까운 자료(#128). 그 전 기록에는 없다.
    private var related: [ItemSummary]? { [ItemSummary](viewJSON: json["related"]) }
    /// 종류가 없는 #179 전 기록은 글로 읽는다.
    private var refs: [ItemRef]? { [ItemRef](viewJSON: json["refs"]) }
    private var trashEntries: [TrashEntry]? { [TrashEntry](viewJSON: json["trashEntries"]) }
    private var bundles: [BundleEntry]? { [BundleEntry](viewJSON: json["bundles"]) }
    private var searches: [SavedSearchEntry]? { [SavedSearchEntry](viewJSON: json["searches"]) }
    private var connections: [ConnectionEntry]? { [ConnectionEntry](viewJSON: json["connections"]) }
    private var period: Period? { json["period"].flatMap(Period.init(viewJSON:)) }
    private var query: SearchQuery? { json["query"].flatMap(SearchQuery.init(viewJSON:)) }
    private var handoff: HandoffResult? { json["handoff"].flatMap(HandoffResult.init(viewJSON:)) }
    private var detail: ItemDetail? { json["detail"].flatMap(ItemDetail.init(viewJSON:)) }
    private var saveFailure: SaveFailure? { json["saveFailure"].flatMap(SaveFailure.init(viewJSON:)) }

    private var recovery: SaveRecovery? {
        let recovery = json["recovery"]
        let text = recovery?["text"]?.string
        return switch recovery?["kind"]?.string {
        case "inputKept": .inputKept
        case "retry": text.map { .retry(command: $0) }
        case "file": text.map { .file(name: $0) }
        default: nil
        }
    }

    /// 아직 남기지 않는 줄(계약 2, 각 이슈에서 더한다)이면 nil.
    var line: TerminalViewState.Line? {
        let commandName = command.flatMap(CommandName.init(viewName:))
        let failure = reason.flatMap(CommandFailure.init(viewName:))
        switch kind {
        case .prompt: return text.map { .prompt(text: $0) }
        case .unknownCommand: return text.map { .unknownCommand(name: $0, suggestion: suggestion) }
        case .missingArgument:
            return commandName.map { .missingArgument(command: $0, sub: reason.flatMap(MissingArgumentSub.init(rawValue:))) }
        case .missingTag: return .missingTag
        case .saved: return items?.first.map { .saved(item: $0) }
        case .alreadySaved: return items?.first.map { .alreadySaved(item: $0) }
        case .inTrash: return number.map { .inTrash(number: $0) }
        case .saveFailed:
            guard let saveFailure, let recovery else { return nil }
            return .saveFailed(reason: saveFailure, recovery: recovery)
        case .recentList:
            guard let items, let hasMore else { return nil }
            return .recentList(items: items, hasMore: hasMore, total: total, period: period)
        case .searchResult:
            guard let query, let total, let items, let hasMore else { return nil }
            return .searchResult(
                query: query, total: total, items: items, hasMore: hasMore, period: period,
                isSavedSearch: flag
            )
        case .noResults:
            guard let query, let items else { return nil }
            return .noResults(query: query, recent: items, period: period, related: related ?? [])
        case .picked: return refs.map { .picked(items: $0) }
        case .notFound: return numbers.map { .notFound(numbers: $0) }
        case .invalidNumber: return text.map { .invalidNumber(input: $0) }
        case .handedOff: return handoff.map { .handedOff(result: $0) }
        case .handoffFailed: return failure.map { .handoffFailed(reason: $0, preview: text) }
        case .commandFailed:
            guard let commandName, let failure, let text else { return nil }
            return .commandFailed(command: commandName, reason: failure, retry: text)
        case .handoffConfirm: return total.map { .handoffConfirm(total: $0) }
        case .cancelled: return .cancelled
        case .welcome: return .welcome
        case .guide: return .guide
        case .about: return commandName.map { .about(command: $0) }
        case .reconnected: return .reconnected
        case .dropConfirm: return total.map { .dropConfirm(total: $0) }
        case .dropped: return refs.map { .dropped(items: $0) }
        case .revived: return refs.map { .revived(items: $0) }
        case .binList:
            guard let total, let trashEntries, let hasMore else { return nil }
            return .binList(total: total, items: trashEntries, hasMore: hasMore)
        case .binEmptyConfirm: return total.map { .binEmptyConfirm(total: $0) }
        case .binEmptied: return count.map { .binEmptied(count: $0) }
        case .revised: return items?.first.map { .revised(item: $0) }
        case .tagsRemoved:
            guard let item = items?.first, let tags else { return nil }
            return .tagsRemoved(item: item, tags: tags)
        case .samplesSaved:
            guard let firstNumber, let lastNumber, let items else { return nil }
            return .samplesSaved(firstNumber: firstNumber, lastNumber: lastNumber, items: items)
        case .unpicked:
            guard let refs, let count else { return nil }
            return .unpicked(items: refs, remaining: count)
        case .pickCleared: return count.map { .pickCleared(count: $0) }
        case .signOutEverywhereConfirm: return .signOutEverywhereConfirm(connectionCount: count)
        default: return bundleLine
        }
    }

    private var bundleLine: TerminalViewState.Line? {
        switch kind {
        case .bundleList: return bundles.map { .bundleList(bundles: $0) }
        case .bundleAdded:
            guard let name, let count, let extraCount else { return nil }
            return .bundleAdded(name: name, count: count, alreadyCount: extraCount)
        case .bundleView:
            guard let name, let total, let items, let hasMore else { return nil }
            return .bundleView(name: name, total: total, items: items, hasMore: hasMore)
        case .bundleNotFound: return name.map { .bundleNotFound(name: $0) }
        case .bundleUnpicked:
            guard let name, let count else { return nil }
            return .bundleUnpicked(name: name, remaining: count)
        case .notInBundle:
            guard let name, let numbers else { return nil }
            return .notInBundle(name: name, numbers: numbers)
        case .bundleDeleteConfirm:
            guard let name, let count else { return nil }
            return .bundleDeleteConfirm(name: name, itemCount: count)
        case .bundleDeleted: return name.map { .bundleDeleted(name: $0) }
        case .bundleNameInvalid: return reason.flatMap(BundleNameProblem.init(rawValue:)).map { .bundleNameInvalid(reason: $0) }
        case .itemDetail: return detail.map { .itemDetail(detail: $0) }
        case .oneNumberOnly: return command.flatMap(CommandName.init(viewName:)).map { .oneNumberOnly(command: $0) }
        default: return savedSearchLine
        }
    }

    private var savedSearchLine: TerminalViewState.Line? {
        switch kind {
        case .searchSaved:
            guard let text, let total, let flag else { return nil }
            return .searchSaved(query: text, total: total, already: flag)
        case .savedSearchList: return searches.map { .savedSearchList(searches: $0) }
        case .savedSearchPeriod:
            guard let text, let suggestion else { return nil }
            return .savedSearchPeriod(period: text, suggestion: suggestion)
        case .savedSearchTooLong: return .savedSearchTooLong
        case .savedSearchDeleteConfirm: return text.map { .savedSearchDeleteConfirm(query: $0) }
        case .savedSearchDeleted: return text.map { .savedSearchDeleted(query: $0) }
        case .savedSearchNotFound: return text.map { .savedSearchNotFound(query: $0) }
        case .importPrompt: return .importPrompt
        case .folderHint: return .folderHint
        case .importSuggest: return name.map { .importSuggest(fileName: $0) }
        case .connectionList:
            guard let text, let connections else { return nil }
            return .connectionList(mcpUrl: text, connections: connections)
        case .disconnectConfirm:
            guard let number, let text else { return nil }
            return .disconnectConfirm(number: number, client: text)
        case .disconnected:
            guard let text, let flag else { return nil }
            return .disconnected(client: text, already: flag)
        case .connectionNotFound: return number.map { .connectionNotFound(number: $0) }
        case .connectionEnded:
            guard let text, let reason = reason.flatMap(ConnectionEndReason.init(rawValue:)) else { return nil }
            return .connectionEnded(client: text, reason: reason)
        case .importProgress:
            guard let count, let total else { return nil }
            return .importProgress(done: count, total: total)
        case .importFinished:
            guard let counts = json["importCounts"], let saved = counts["saved"]?.int, let skipped = counts["skipped"]?.int,
                  let failed = counts["failed"]?.int, let overLimit = counts["overLimit"]?.int, let urls else { return nil }
            return .importFinished(
                saved: saved, skipped: skipped, failed: failed, overLimit: overLimit, failedUrls: urls
            )
        default: return nil
        }
    }
}
