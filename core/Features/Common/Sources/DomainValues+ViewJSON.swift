import BundleDomain
import CommonDomain
import ConnectionDomain
import HandoffDomain
import ItemDomain
import SearchDomain

// 공용 값의 화면 계약 모양. 필드 이름과 문자열 값의 원본은 `web/support/view-state.ts`다.
// `BlockedReason`의 raw value는 API 값(`login_required`)이고, 화면 계약은 Swift case 이름(`loginRequired`)이다.

extension BlockedReason {
    public var viewName: String {
        switch self {
        case .loginRequired: "loginRequired"
        case .accessDenied: "accessDenied"
        case .disallowedURL: "disallowedURL"
        case .encrypted: "encrypted"
        case .noText: "noText"
        }
    }

    public init?(viewName: String) {
        switch viewName {
        case "loginRequired": self = .loginRequired
        case "accessDenied": self = .accessDenied
        case "disallowedURL": self = .disallowedURL
        case "encrypted": self = .encrypted
        case "noText": self = .noText
        default: return nil
        }
    }
}

extension CommandFailure {
    public var viewName: String {
        switch self {
        case .disconnected: "disconnected"
        case .timedOut: "timedOut"
        case .serverError: "serverError"
        case .clipboardDenied: "clipboardDenied"
        }
    }

    public init?(viewName: String) {
        switch viewName {
        case "disconnected": self = .disconnected
        case "timedOut": self = .timedOut
        case "serverError": self = .serverError
        case "clipboardDenied": self = .clipboardDenied
        default: return nil
        }
    }
}

extension ItemSummary: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object([
            "number": .int(number),
            "kind": .string(kind.rawValue),
            "title": .string(title),
            "source": .optional(source),
            "status": .string(status.rawValue),
            "blockedReason": .optional(blockedReason?.viewName),
            "listSummary": .optional(listSummary),
            "summarySource": .optional(summarySource?.rawValue),
            "partialNote": .optional(partialNote),
            "tags": .strings(tags),
            "matchedIn": .optional(matchedIn?.rawValue),
            "savedAt": .string(savedAt),
            "previewUrl": .optional(previewUrl),
        ])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let number = json["number"]?.int,
              let kind = json["kind"]?.string.flatMap(ItemKind.init(rawValue:)),
              let title = json["title"]?.string,
              let source = json.optionalString("source"),
              let status = json["status"]?.string.flatMap(ItemStatus.init(rawValue:)),
              let blocked = json.optionalString("blockedReason"),
              let listSummary = json.optionalString("listSummary"),
              let summarySource = json.optionalString("summarySource"),
              let partialNote = json.optionalString("partialNote"),
              let tags = json.strings("tags"),
              let matchedIn = json.optionalString("matchedIn"),
              let savedAt = json["savedAt"]?.string,
              let previewUrl = json.optionalString("previewUrl") else { return nil }
        self.init(
            number: number, kind: kind, title: title, source: source, status: status,
            blockedReason: blocked.flatMap(BlockedReason.init(viewName:)), listSummary: listSummary,
            summarySource: summarySource.flatMap(SummarySource.init(rawValue:)), partialNote: partialNote,
            tags: tags, matchedIn: matchedIn.flatMap(MatchLocation.init(rawValue:)), savedAt: savedAt,
            previewUrl: previewUrl
        )
    }
}

extension ItemRef: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["number": .int(number), "title": .string(title), "kind": .string(kind.rawValue), "source": .optional(source)])
    }

    /// `kind`가 없으면(#179 전 기록) 글로 읽는다.
    public init?(viewJSON json: ViewJSON) {
        guard let number = json["number"]?.int, let title = json["title"]?.string,
              let source = json.optionalString("source") else { return nil }
        let kind = json["kind"]?.string.flatMap(ItemKind.init(rawValue:)) ?? .text
        self.init(number: number, title: title, kind: kind, source: source)
    }
}

extension SearchQuery: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["text": .string(text), "words": .string(words), "tags": .strings(tags)])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let text = json["text"]?.string, let words = json["words"]?.string, let tags = json.strings("tags") else {
            return nil
        }
        self.init(text: text, words: words, tags: tags)
    }
}

extension Period: ViewJSONConvertible {
    public var viewJSON: ViewJSON { .object(["label": .string(label), "from": .string(from), "to": .string(to)]) }

    public init?(viewJSON json: ViewJSON) {
        guard let label = json["label"]?.string, let from = json["from"]?.string, let to = json["to"]?.string else {
            return nil
        }
        self.init(label: label, from: from, to: to)
    }
}

extension HandoffResult: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object([
            "items": items.viewJSON,
            "bundle": .optional(bundle),
            "removedCount": .int(removedCount),
            "charCount": .int(charCount),
            "missingSummaryCount": .int(missingSummaryCount),
            "text": .string(text),
        ])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let items = [ItemRef](viewJSON: json["items"]), let bundle = json.optionalString("bundle"),
              let charCount = json["charCount"]?.int, let missing = json["missingSummaryCount"]?.int,
              let text = json["text"]?.string else { return nil }
        self.init(
            items: items, bundle: bundle, removedCount: json["removedCount"]?.int ?? 0, charCount: charCount,
            missingSummaryCount: missing, text: text
        )
    }
}

extension SaveFailure: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        switch self {
        case .disconnected: .kind("disconnected")
        case .timedOut: .kind("timedOut")
        case .serverError: .kind("serverError")
        case .unsupportedFormat(let fileExtension): .kind("unsupportedFormat", ["fileExtension": .string(fileExtension)])
        case .tooLarge(let fileName, let bytes): .kind("tooLarge", ["fileName": .string(fileName), "bytes": .int(bytes)])
        case .textTooLarge(let bytes, let limitMegabytes):
            .kind("textTooLarge", ["bytes": .int(bytes), "limitMegabytes": .int(limitMegabytes)])
        case .unreadable: .kind("unreadable")
        }
    }

    public init?(viewJSON json: ViewJSON) {
        switch json["kind"]?.string {
        case "disconnected": self = .disconnected
        case "timedOut": self = .timedOut
        case "serverError": self = .serverError
        case "unsupportedFormat":
            guard let fileExtension = json["fileExtension"]?.string else { return nil }
            self = .unsupportedFormat(fileExtension: fileExtension)
        case "tooLarge":
            guard let fileName = json["fileName"]?.string, let bytes = json["bytes"]?.int else { return nil }
            self = .tooLarge(fileName: fileName, bytes: bytes)
        case "textTooLarge":
            guard let bytes = json["bytes"]?.int, let limit = json["limitMegabytes"]?.int else { return nil }
            self = .textTooLarge(bytes: bytes, limitMegabytes: limit)
        case "unreadable": self = .unreadable
        default: return nil
        }
    }
}

extension BundleEntry: ViewJSONConvertible {
    public var viewJSON: ViewJSON { .object(["name": .string(name), "count": .int(count)]) }

    public init?(viewJSON json: ViewJSON) {
        guard let name = json["name"]?.string, let count = json["count"]?.int else { return nil }
        self.init(name: name, count: count)
    }
}

extension SavedSearchEntry: ViewJSONConvertible {
    public var viewJSON: ViewJSON { .object(["query": .string(query), "count": .int(count)]) }

    public init?(viewJSON json: ViewJSON) {
        guard let query = json["query"]?.string, let count = json["count"]?.int else { return nil }
        self.init(query: query, count: count)
    }
}

extension ConnectionEntry: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object([
            "number": .int(number), "client": .string(client), "connectedAt": .string(connectedAt),
            "lastReadAt": .optional(lastReadAt),
        ])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let number = json["number"]?.int, let client = json["client"]?.string,
              let connectedAt = json["connectedAt"]?.string, let lastReadAt = json.optionalString("lastReadAt") else {
            return nil
        }
        self.init(number: number, client: client, connectedAt: connectedAt, lastReadAt: lastReadAt)
    }
}

extension TrashEntry: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["item": item.viewJSON, "trashedAt": .string(trashedAt), "daysLeft": .int(daysLeft)])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let item = json["item"].flatMap(ItemSummary.init(viewJSON:)), let trashedAt = json["trashedAt"]?.string,
              let daysLeft = json["daysLeft"]?.int else { return nil }
        self.init(item: item, trashedAt: trashedAt, daysLeft: daysLeft)
    }
}

extension ItemDetail: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object([
            "item": item.viewJSON,
            "url": .optional(url),
            "handoffSummary": .optional(handoffSummary),
            "allTags": .strings(allTags),
            "bundles": .strings(bundles),
            "bodyLength": .optional(bodyLength),
            "body": .optional(body),
            "bodyFromImage": .bool(bodyFromImage),
            "originalUrl": .optional(originalUrl),
            "previewUrl": .optional(previewUrl),
        ])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let item = json["item"].flatMap(ItemSummary.init(viewJSON:)), let url = json.optionalString("url"),
              let handoffSummary = json.optionalString("handoffSummary"), let allTags = json.strings("allTags"),
              let bundles = json.strings("bundles"), let bodyLength = json.optionalInt("bodyLength"),
              let body = json.optionalString("body"), let bodyFromImage = json["bodyFromImage"]?.bool,
              let originalUrl = json.optionalString("originalUrl"), let previewUrl = json.optionalString("previewUrl") else {
            return nil
        }
        self.init(
            item: item, url: url, handoffSummary: handoffSummary, allTags: allTags, bundles: bundles,
            bodyLength: bodyLength, body: body, bodyFromImage: bodyFromImage, originalUrl: originalUrl,
            previewUrl: previewUrl
        )
    }
}

extension ShareFailureNotice: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["name": .string(name), "reason": reason.viewJSON])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let name = json["name"]?.string,
              let reason = json["reason"].flatMap(SaveFailure.init(viewJSON:)) else { return nil }
        self.init(name: name, reason: reason)
    }
}
