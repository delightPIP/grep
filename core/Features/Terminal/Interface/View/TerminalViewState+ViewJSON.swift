import BundleDomain
import CommonDomain
import ConnectionDomain
import HandoffDomain
import ItemDomain
import PresentationCommon
import SearchDomain
import TerminalDomain

// 터미널 화면 계약의 JSON(ADR-0018). 필드 이름과 문자열 값의 원본은 `web/support/view-state.ts`의 `LoggedInState`·`TerminalLine`이다.
// 줄 종류를 더하면 여기 인코드·디코드 두 곳과 각 플랫폼 화면만 고친다.

extension CommandName {
    /// 화면 계약의 명령 이름(case 이름 그대로).
    public var viewName: String {
        switch self {
        case .keep: "keep"
        case .recent: "recent"
        case .seek: "seek"
        case .pick: "pick"
        case .handoff: "handoff"
        case .guide: "guide"
        case .about: "about"
        case .signOut: "signOut"
        case .revise: "revise"
        case .drop: "drop"
        case .revive: "revive"
        case .bin: "bin"
        case .pack: "pack"
        case .peek: "peek"
        case .gather: "gather"
        case .bring: "bring"
        case .plug: "plug"
        }
    }

    public init?(viewName: String) {
        guard let found = Self.allCases.first(where: { $0.viewName == viewName }) else { return nil }
        self = found
    }
}

extension SaveRecovery: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        switch self {
        case .inputKept: .kind("inputKept")
        case .retry(let command): .kind("retry", ["command": .string(command)])
        case .file(let name): .kind("file", ["name": .string(name)])
        }
    }

    public init?(viewJSON json: ViewJSON) {
        switch json["kind"]?.string {
        case "inputKept": self = .inputKept
        case "retry":
            guard let command = json["command"]?.string else { return nil }
            self = .retry(command: command)
        case "file":
            guard let name = json["name"]?.string else { return nil }
            self = .file(name: name)
        default: return nil
        }
    }
}

extension Revising: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["number": .int(number), "title": .string(title), "summary": .string(summary)])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let number = json["number"]?.int, let title = json["title"]?.string, let summary = json["summary"]?.string else {
            return nil
        }
        self.init(number: number, title: title, summary: summary)
    }
}

extension Mole: ViewJSONConvertible {
    public var viewJSON: ViewJSON { .object(["action": .string(action.rawValue), "seq": .int(seq)]) }

    public init?(viewJSON json: ViewJSON) {
        guard let action = json["action"]?.string.flatMap(Action.init(rawValue:)), let seq = json["seq"]?.int else {
            return nil
        }
        self.init(action: action, seq: seq)
    }
}

extension TerminalLimits {
    public var viewJSON: ViewJSON {
        .object([
            "handoffInstant": .int(handoffInstant),
            "handoffFirstPage": .int(handoffFirstPage),
            "importMax": .int(importMax),
            "uploadMaxMegabytes": .int(uploadMaxMegabytes),
        ])
    }
}

extension TerminalViewState: ViewJSONConvertible {
    /// `LoggedInState`의 터미널 칸. 보관함·설정 칸은 그 피처가 더한다.
    public var viewJSON: ViewJSON {
        .object([
            "itemCount": .optional(itemCount),
            "lines": lines.viewJSON,
            "input": .string(input),
            "selection": selection.viewJSON,
            "processingCount": .int(processingCount),
            "isOffline": .bool(isOffline),
            "revising": revising.viewJSON,
            "mole": mole.viewJSON,
            "limits": TerminalLimits.current.viewJSON,
        ])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let itemCount = json.optionalInt("itemCount"), let lines = [Line](viewJSON: json["lines"]),
              let input = json["input"]?.string, let selection = [ItemRef](viewJSON: json["selection"]),
              let processingCount = json["processingCount"]?.int, let isOffline = json["isOffline"]?.bool,
              let revising = Revising?.from(json["revising"]), let mole = Mole?.from(json["mole"]) else { return nil }
        self.init(
            itemCount: itemCount, lines: lines, input: input, selection: selection, processingCount: processingCount,
            isOffline: isOffline, revising: revising, mole: mole
        )
    }
}

extension TerminalViewState.Line: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        switch self {
        case .prompt(let text): .kind("prompt", ["text": .string(text)])
        case .unknownCommand(let name, let suggestion):
            .kind("unknownCommand", ["name": .string(name), "suggestion": .optional(suggestion)])
        case .missingArgument(let command, let sub, let suggestion):
            .kind("missingArgument", [
                "command": .string(command.viewName), "sub": .optional(sub?.rawValue), "suggestion": .optional(suggestion),
            ])
        case .missingTag: .kind("missingTag")
        case .saved(let item): .kind("saved", ["item": item.viewJSON])
        case .alreadySaved(let item): .kind("alreadySaved", ["item": item.viewJSON])
        case .inTrash(let number): .kind("inTrash", ["number": .int(number)])
        case .saveFailed(let reason, let recovery):
            .kind("saveFailed", ["reason": reason.viewJSON, "recovery": recovery.viewJSON])
        case .recentList(let items, let hasMore, let total, let period):
            .kind("recentList", [
                "items": items.viewJSON, "hasMore": .bool(hasMore), "total": .optional(total), "period": period.viewJSON,
            ])
        case .searchResult(let query, let total, let items, let hasMore, let period, let isSavedSearch):
            .kind("searchResult", [
                "query": query.viewJSON, "total": .int(total), "items": items.viewJSON, "hasMore": .bool(hasMore),
                "period": period.viewJSON, "isSavedSearch": .optional(isSavedSearch),
            ])
        case .noResults(let query, let recent, let period, let related):
            .kind("noResults", [
                "query": query.viewJSON, "recent": recent.viewJSON, "period": period.viewJSON, "related": related.viewJSON,
            ])
        case .picked(let items): .kind("picked", ["items": items.viewJSON])
        case .notFound(let numbers): .kind("notFound", ["numbers": .ints(numbers)])
        case .invalidNumber(let input): .kind("invalidNumber", ["input": .string(input)])
        case .handedOff(let result): .kind("handedOff", ["result": result.viewJSON])
        case .handoffFailed(let reason, let preview):
            .kind("handoffFailed", ["reason": .string(reason.viewName), "preview": .optional(preview)])
        case .commandFailed(let command, let reason, let retry):
            .kind("commandFailed", [
                "command": .string(command.viewName), "reason": .string(reason.viewName), "retry": .string(retry),
            ])
        case .handoffConfirm(let total): .kind("handoffConfirm", ["total": .int(total)])
        case .cancelled: .kind("cancelled")
        case .welcome: .kind("welcome")
        case .guide: .kind("guide")
        case .about(let command): .kind("about", ["command": .string(command.viewName)])
        case .reconnected: .kind("reconnected")
        case .dropConfirm(let total): .kind("dropConfirm", ["total": .int(total)])
        case .dropped(let items): .kind("dropped", ["items": items.viewJSON])
        case .revived(let items): .kind("revived", ["items": items.viewJSON])
        case .binList(let total, let items, let hasMore):
            .kind("binList", ["total": .int(total), "items": items.viewJSON, "hasMore": .bool(hasMore)])
        case .binEmptyConfirm(let total): .kind("binEmptyConfirm", ["total": .int(total)])
        case .binEmptied(let count): .kind("binEmptied", ["count": .int(count)])
        case .revised(let item): .kind("revised", ["item": item.viewJSON])
        case .tagsRemoved(let item, let tags): .kind("tagsRemoved", ["item": item.viewJSON, "tags": .strings(tags)])
        case .tagsNotFound(let number, let tags): .kind("tagsNotFound", ["number": .int(number), "tags": .strings(tags)])
        case .samplesSaved(let firstNumber, let lastNumber, let items):
            .kind("samplesSaved", ["firstNumber": .int(firstNumber), "lastNumber": .int(lastNumber), "items": items.viewJSON])
        case .samplesFailed: .kind("samplesFailed")
        case .unpicked(let items, let remaining):
            .kind("unpicked", ["items": items.viewJSON, "remaining": .int(remaining)])
        case .pickCleared(let count): .kind("pickCleared", ["count": .int(count)])
        case .signOutEverywhereConfirm(let connectionCount):
            .kind("signOutEverywhereConfirm", ["connectionCount": .optional(connectionCount)])
        case .bundleList(let bundles): .kind("bundleList", ["bundles": bundles.viewJSON])
        case .bundleAdded(let name, let count, let alreadyCount):
            .kind("bundleAdded", ["name": .string(name), "count": .int(count), "alreadyCount": .int(alreadyCount)])
        case .bundleView(let name, let total, let items, let hasMore):
            .kind("bundleView", [
                "name": .string(name), "total": .int(total), "items": items.viewJSON, "hasMore": .bool(hasMore),
            ])
        case .bundleNotFound(let name): .kind("bundleNotFound", ["name": .string(name)])
        case .bundleUnpicked(let name, let remaining):
            .kind("bundleUnpicked", ["name": .string(name), "remaining": .int(remaining)])
        case .notInBundle(let name, let numbers): .kind("notInBundle", ["name": .string(name), "numbers": .ints(numbers)])
        case .bundleDeleteConfirm(let name, let itemCount):
            .kind("bundleDeleteConfirm", ["name": .string(name), "itemCount": .int(itemCount)])
        case .bundleDeleted(let name): .kind("bundleDeleted", ["name": .string(name)])
        case .bundleNameInvalid(let reason): .kind("bundleNameInvalid", ["reason": .string(reason.rawValue)])
        case .folderHint: .kind("folderHint")
        case .itemDetail(let detail): .kind("itemDetail", ["detail": detail.viewJSON])
        case .oneNumberOnly(let command): .kind("oneNumberOnly", ["command": .string(command.viewName)])
        case .searchSaved(let query, let total, let already):
            .kind("searchSaved", ["query": .string(query), "total": .int(total), "already": .bool(already)])
        case .savedSearchList(let searches): .kind("savedSearchList", ["searches": searches.viewJSON])
        case .savedSearchPeriod(let period, let suggestion):
            .kind("savedSearchPeriod", ["period": .string(period), "suggestion": .string(suggestion)])
        case .savedSearchTooLong: .kind("savedSearchTooLong")
        case .savedSearchDeleteConfirm(let query): .kind("savedSearchDeleteConfirm", ["query": .string(query)])
        case .savedSearchDeleted(let query): .kind("savedSearchDeleted", ["query": .string(query)])
        case .savedSearchNotFound(let query): .kind("savedSearchNotFound", ["query": .string(query)])
        case .connectionList(let mcpUrl, let connections):
            .kind("connectionList", ["mcpUrl": .string(mcpUrl), "connections": connections.viewJSON])
        case .disconnectConfirm(let number, let client):
            .kind("disconnectConfirm", ["number": .int(number), "client": .string(client)])
        case .disconnected(let client, let already):
            .kind("disconnected", ["client": .string(client), "already": .bool(already)])
        case .connectionNotFound(let number): .kind("connectionNotFound", ["number": .int(number)])
        case .connectionEnded(let client, let reason):
            .kind("connectionEnded", ["client": .string(client), "reason": .string(reason.rawValue)])
        case .shareFailed(let notices): .kind("shareFailed", ["items": notices.viewJSON])
        case .importPrompt: .kind("importPrompt")
        case .importProgress(let done, let total): .kind("importProgress", ["done": .int(done), "total": .int(total)])
        case .importFinished(let saved, let skipped, let failed, let overLimit, let failedUrls):
            .kind("importFinished", [
                "saved": .int(saved), "skipped": .int(skipped), "failed": .int(failed), "overLimit": .int(overLimit),
                "failedUrls": .strings(failedUrls),
            ])
        case .importTooLarge(let bytes, let limitMegabytes):
            .kind("importTooLarge", ["bytes": .int(bytes), "limitMegabytes": .int(limitMegabytes)])
        case .importSuggest(let fileName): .kind("importSuggest", ["fileName": .string(fileName)])
        }
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    public init?(viewJSON json: ViewJSON) {
        guard let kind = json["kind"]?.string else { return nil }
        let j = json
        func str(_ key: String) -> String? { j[key]?.string }
        func num(_ key: String) -> Int? { j[key]?.int }
        func flag(_ key: String) -> Bool? { j[key]?.bool }
        func item(_ key: String) -> ItemSummary? { j[key].flatMap(ItemSummary.init(viewJSON:)) }
        func items(_ key: String) -> [ItemSummary]? { [ItemSummary](viewJSON: j[key]) }
        func refs(_ key: String) -> [ItemRef]? { [ItemRef](viewJSON: j[key]) }
        func command(_ key: String) -> CommandName? { str(key).flatMap(CommandName.init(viewName:)) }
        func failure(_ key: String) -> CommandFailure? { str(key).flatMap(CommandFailure.init(viewName:)) }
        func query(_ key: String) -> SearchQuery? { j[key].flatMap(SearchQuery.init(viewJSON:)) }
        func period() -> Period?? { Period?.from(j["period"]) }

        switch kind {
        case "prompt":
            guard let text = str("text") else { return nil }
            self = .prompt(text: text)
        case "unknownCommand":
            guard let name = str("name"), let suggestion = j.optionalString("suggestion") else { return nil }
            self = .unknownCommand(name: name, suggestion: suggestion)
        case "missingArgument":
            guard let command = command("command"), let sub = j.optionalString("sub"),
                  let suggestion = j.optionalString("suggestion") else { return nil }
            self = .missingArgument(command: command, sub: sub.flatMap(MissingArgumentSub.init(rawValue:)), suggestion: suggestion)
        case "missingTag": self = .missingTag
        case "saved":
            guard let item = item("item") else { return nil }
            self = .saved(item: item)
        case "alreadySaved":
            guard let item = item("item") else { return nil }
            self = .alreadySaved(item: item)
        case "inTrash":
            guard let number = num("number") else { return nil }
            self = .inTrash(number: number)
        case "saveFailed":
            guard let reason = j["reason"].flatMap(SaveFailure.init(viewJSON:)),
                  let recovery = j["recovery"].flatMap(SaveRecovery.init(viewJSON:)) else { return nil }
            self = .saveFailed(reason: reason, recovery: recovery)
        case "recentList":
            guard let items = items("items"), let hasMore = flag("hasMore"), let total = j.optionalInt("total"),
                  let period = period() else { return nil }
            self = .recentList(items: items, hasMore: hasMore, total: total, period: period)
        case "searchResult":
            guard let query = query("query"), let total = num("total"), let items = items("items"),
                  let hasMore = flag("hasMore"), let period = period() else { return nil }
            self = .searchResult(
                query: query, total: total, items: items, hasMore: hasMore, period: period,
                isSavedSearch: j["isSavedSearch"]?.bool
            )
        case "noResults":
            guard let query = query("query"), let recent = items("recent"), let period = period() else { return nil }
            self = .noResults(query: query, recent: recent, period: period, related: items("related") ?? [])
        case "picked":
            guard let refs = refs("items") else { return nil }
            self = .picked(items: refs)
        case "notFound":
            guard let numbers = j.ints("numbers") else { return nil }
            self = .notFound(numbers: numbers)
        case "invalidNumber":
            guard let input = str("input") else { return nil }
            self = .invalidNumber(input: input)
        case "handedOff":
            guard let result = j["result"].flatMap(HandoffResult.init(viewJSON:)) else { return nil }
            self = .handedOff(result: result)
        case "handoffFailed":
            guard let reason = failure("reason"), let preview = j.optionalString("preview") else { return nil }
            self = .handoffFailed(reason: reason, preview: preview)
        case "commandFailed":
            guard let command = command("command"), let reason = failure("reason"), let retry = str("retry") else {
                return nil
            }
            self = .commandFailed(command: command, reason: reason, retry: retry)
        case "handoffConfirm":
            guard let total = num("total") else { return nil }
            self = .handoffConfirm(total: total)
        case "cancelled": self = .cancelled
        case "welcome": self = .welcome
        case "guide": self = .guide
        case "about":
            guard let command = command("command") else { return nil }
            self = .about(command: command)
        case "reconnected": self = .reconnected
        case "dropConfirm":
            guard let total = num("total") else { return nil }
            self = .dropConfirm(total: total)
        case "dropped":
            guard let refs = refs("items") else { return nil }
            self = .dropped(items: refs)
        case "revived":
            guard let refs = refs("items") else { return nil }
            self = .revived(items: refs)
        case "binList":
            guard let total = num("total"), let entries = [TrashEntry](viewJSON: j["items"]),
                  let hasMore = flag("hasMore") else { return nil }
            self = .binList(total: total, items: entries, hasMore: hasMore)
        case "binEmptyConfirm":
            guard let total = num("total") else { return nil }
            self = .binEmptyConfirm(total: total)
        case "binEmptied":
            guard let count = num("count") else { return nil }
            self = .binEmptied(count: count)
        case "revised":
            guard let item = item("item") else { return nil }
            self = .revised(item: item)
        case "tagsRemoved":
            guard let item = item("item"), let tags = j.strings("tags") else { return nil }
            self = .tagsRemoved(item: item, tags: tags)
        case "tagsNotFound":
            guard let number = num("number"), let tags = j.strings("tags") else { return nil }
            self = .tagsNotFound(number: number, tags: tags)
        case "samplesSaved":
            guard let first = num("firstNumber"), let last = num("lastNumber"), let items = items("items") else {
                return nil
            }
            self = .samplesSaved(firstNumber: first, lastNumber: last, items: items)
        case "samplesFailed": self = .samplesFailed
        case "unpicked":
            guard let refs = refs("items"), let remaining = num("remaining") else { return nil }
            self = .unpicked(items: refs, remaining: remaining)
        case "pickCleared":
            guard let count = num("count") else { return nil }
            self = .pickCleared(count: count)
        case "signOutEverywhereConfirm":
            guard let count = j.optionalInt("connectionCount") else { return nil }
            self = .signOutEverywhereConfirm(connectionCount: count)
        case "bundleList":
            guard let bundles = [BundleEntry](viewJSON: j["bundles"]) else { return nil }
            self = .bundleList(bundles: bundles)
        case "bundleAdded":
            guard let name = str("name"), let count = num("count"), let already = num("alreadyCount") else { return nil }
            self = .bundleAdded(name: name, count: count, alreadyCount: already)
        case "bundleView":
            guard let name = str("name"), let total = num("total"), let items = items("items"),
                  let hasMore = flag("hasMore") else { return nil }
            self = .bundleView(name: name, total: total, items: items, hasMore: hasMore)
        case "bundleNotFound":
            guard let name = str("name") else { return nil }
            self = .bundleNotFound(name: name)
        case "bundleUnpicked":
            guard let name = str("name"), let remaining = num("remaining") else { return nil }
            self = .bundleUnpicked(name: name, remaining: remaining)
        case "notInBundle":
            guard let name = str("name"), let numbers = j.ints("numbers") else { return nil }
            self = .notInBundle(name: name, numbers: numbers)
        case "bundleDeleteConfirm":
            guard let name = str("name"), let itemCount = num("itemCount") else { return nil }
            self = .bundleDeleteConfirm(name: name, itemCount: itemCount)
        case "bundleDeleted":
            guard let name = str("name") else { return nil }
            self = .bundleDeleted(name: name)
        case "bundleNameInvalid":
            guard let reason = str("reason").flatMap(BundleNameProblem.init(rawValue:)) else { return nil }
            self = .bundleNameInvalid(reason: reason)
        case "folderHint": self = .folderHint
        case "itemDetail":
            guard let detail = j["detail"].flatMap(ItemDetail.init(viewJSON:)) else { return nil }
            self = .itemDetail(detail: detail)
        case "oneNumberOnly":
            guard let command = command("command") else { return nil }
            self = .oneNumberOnly(command: command)
        case "searchSaved":
            guard let query = str("query"), let total = num("total"), let already = flag("already") else { return nil }
            self = .searchSaved(query: query, total: total, already: already)
        case "savedSearchList":
            guard let searches = [SavedSearchEntry](viewJSON: j["searches"]) else { return nil }
            self = .savedSearchList(searches: searches)
        case "savedSearchPeriod":
            guard let period = str("period"), let suggestion = str("suggestion") else { return nil }
            self = .savedSearchPeriod(period: period, suggestion: suggestion)
        case "savedSearchTooLong": self = .savedSearchTooLong
        case "savedSearchDeleteConfirm":
            guard let query = str("query") else { return nil }
            self = .savedSearchDeleteConfirm(query: query)
        case "savedSearchDeleted":
            guard let query = str("query") else { return nil }
            self = .savedSearchDeleted(query: query)
        case "savedSearchNotFound":
            guard let query = str("query") else { return nil }
            self = .savedSearchNotFound(query: query)
        case "connectionList":
            guard let mcpUrl = str("mcpUrl"), let connections = [ConnectionEntry](viewJSON: j["connections"]) else {
                return nil
            }
            self = .connectionList(mcpUrl: mcpUrl, connections: connections)
        case "disconnectConfirm":
            guard let number = num("number"), let client = str("client") else { return nil }
            self = .disconnectConfirm(number: number, client: client)
        case "disconnected":
            guard let client = str("client"), let already = flag("already") else { return nil }
            self = .disconnected(client: client, already: already)
        case "connectionNotFound":
            guard let number = num("number") else { return nil }
            self = .connectionNotFound(number: number)
        case "connectionEnded":
            guard let client = str("client"), let reason = str("reason").flatMap(ConnectionEndReason.init(rawValue:)) else {
                return nil
            }
            self = .connectionEnded(client: client, reason: reason)
        case "shareFailed":
            guard let notices = [ShareFailureNotice](viewJSON: j["items"]) else { return nil }
            self = .shareFailed(items: notices)
        case "importPrompt": self = .importPrompt
        case "importProgress":
            guard let done = num("done"), let total = num("total") else { return nil }
            self = .importProgress(done: done, total: total)
        case "importFinished":
            guard let saved = num("saved"), let skipped = num("skipped"), let failed = num("failed"),
                  let overLimit = num("overLimit"), let urls = j.strings("failedUrls") else { return nil }
            self = .importFinished(saved: saved, skipped: skipped, failed: failed, overLimit: overLimit, failedUrls: urls)
        case "importTooLarge":
            guard let bytes = num("bytes"), let limit = num("limitMegabytes") else { return nil }
            self = .importTooLarge(bytes: bytes, limitMegabytes: limit)
        case "importSuggest":
            guard let fileName = str("fileName") else { return nil }
            self = .importSuggest(fileName: fileName)
        default:
            return nil
        }
    }
}
