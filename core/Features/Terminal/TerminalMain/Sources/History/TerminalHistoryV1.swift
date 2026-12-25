#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import BundleDomain
import CommonDomain
import ConnectionDomain
import FeatureTerminalInterface
import HandoffDomain
import ItemDomain
import PresentationCommon
import SearchDomain
import TerminalDomain

/// 버전 1 기록의 모양. `decode`만 한다.
enum TerminalHistoryV1 {
    private struct Payload: Decodable {
        let input: String
        let selection: [StoredRef]
        let lines: String
    }

    static func decode(_ payload: String) -> TerminalHistory.Snapshot? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(payload.utf8)),
              let lines = try? JSONDecoder().decode([StoredLine].self, from: Data(payload.lines.utf8)) else { return nil }
        return TerminalHistory.Snapshot(
            lines: lines.compactMap(\.line), input: payload.input, selection: payload.selection.map(\.ref)
        )
    }
}

// 버전 1 기록(#68~#179)을 읽는다. 쓰지는 않는다(새 기록은 버전 2, 코어 화면 계약 JSON).
// 읽기만 하므로 줄 종류를 더해도 고치지 않는다. 읽지 못하는 줄은 버린다.

private struct StoredRef: Decodable {
    let number: Int
    let title: String
    /// #179 전에 남긴 기록에는 없다. 없으면 글로 되살린다.
    let kind: ItemKind?
    let source: String?

    var ref: ItemRef { ItemRef(number: number, title: title, kind: kind ?? .text, source: source) }
}

private struct StoredQuery: Decodable {
    let text: String
    let words: String
    let tags: [String]

    var query: SearchQuery { SearchQuery(text: text, words: words, tags: tags) }
}

private struct StoredHandoff: Decodable {
    let items: [StoredRef]
    /// 계약 2. 그 전 기록에는 없다.
    let bundle: String?
    let removedCount: Int?
    let charCount: Int
    let missingSummaryCount: Int
    let text: String

    var result: HandoffResult {
        HandoffResult(
            items: items.map(\.ref),
            bundle: bundle,
            removedCount: removedCount ?? 0,
            charCount: charCount,
            missingSummaryCount: missingSummaryCount,
            text: text
        )
    }
}

private struct StoredSaveFailure: Decodable {
    enum Kind: String, Codable {
        case disconnected, timedOut, serverError, unsupportedFormat, tooLarge
    }

    let kind: Kind
    var fileExtension: String?
    var fileName: String?
    var bytes: Int?

    var failure: SaveFailure? {
        switch kind {
        case .disconnected: .disconnected
        case .timedOut: .timedOut
        case .serverError: .serverError
        case .unsupportedFormat: fileExtension.map { .unsupportedFormat(fileExtension: $0) }
        case .tooLarge:
            if let fileName, let bytes { .tooLarge(fileName: fileName, bytes: bytes) } else { nil }
        }
    }
}

private struct StoredRecovery: Decodable {
    enum Kind: String, Codable {
        case inputKept, retry, file
    }

    let kind: Kind
    var text: String?

    var recovery: SaveRecovery? {
        switch kind {
        case .inputKept: .inputKept
        case .retry: text.map { .retry(command: $0) }
        case .file: text.map { .file(name: $0) }
        }
    }
}

private struct StoredImportCounts: Decodable {
    let saved: Int
    let skipped: Int
    let failed: Int
    let overLimit: Int
}

/// 출력 한 줄. 줄 종류마다 쓰는 칸만 채운다.
private struct StoredLine: Decodable {
    enum Kind: String, Codable {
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
    var text: String?
    var suggestion: String?
    var command: String?
    var reason: String?
    var number: Int?
    var numbers: [Int]?
    var total: Int?
    var hasMore: Bool?
    var items: [ItemSummary]?
    var refs: [StoredRef]?
    var trashEntries: [TrashEntry]?
    var period: Period?
    var tags: [String]?
    var firstNumber: Int?
    var lastNumber: Int?
    var count: Int?
    var query: StoredQuery?
    var handoff: StoredHandoff?
    var saveFailure: StoredSaveFailure?
    var recovery: StoredRecovery?
    var name: String?
    var extraCount: Int?
    var bundles: [BundleEntry]?
    var detail: ItemDetail?
    /// 참·거짓 하나를 쓰는 줄의 값(찾아둔 여부, 이미 찾아둠·이미 끊김).
    var flag: Bool?
    var searches: [SavedSearchEntry]?
    var importCounts: StoredImportCounts?
    var urls: [String]?
    var connections: [ConnectionEntry]?
    /// 0건 줄의 뜻이 가까운 자료(#128). 그 전 기록에는 없다.
    var related: [ItemSummary]?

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
            guard let failure = saveFailure?.failure, let recovery = recovery?.recovery else { return nil }
            return .saveFailed(reason: failure, recovery: recovery)
        case .recentList:
            guard let items, let hasMore else { return nil }
            return .recentList(items: items, hasMore: hasMore, total: total, period: period)
        case .searchResult:
            guard let query, let total, let items, let hasMore else { return nil }
            return .searchResult(
                query: query.query, total: total, items: items, hasMore: hasMore, period: period,
                isSavedSearch: flag
            )
        case .noResults:
            guard let query, let items else { return nil }
            return .noResults(query: query.query, recent: items, period: period, related: related ?? [])
        case .picked: return refs.map { .picked(items: $0.map(\.ref)) }
        case .notFound: return numbers.map { .notFound(numbers: $0) }
        case .invalidNumber: return text.map { .invalidNumber(input: $0) }
        case .handedOff: return handoff.map { .handedOff(result: $0.result) }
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
        case .dropped: return refs.map { .dropped(items: $0.map(\.ref)) }
        case .revived: return refs.map { .revived(items: $0.map(\.ref)) }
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
            return .unpicked(items: refs.map(\.ref), remaining: count)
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
            guard let importCounts, let urls else { return nil }
            return .importFinished(
                saved: importCounts.saved, skipped: importCounts.skipped, failed: importCounts.failed,
                overLimit: importCounts.overLimit, failedUrls: urls
            )
        default: return nil
        }
    }
}
