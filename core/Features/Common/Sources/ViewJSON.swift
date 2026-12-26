import enum RIBsChannel.JSONValue

/// 플랫폼 뷰에 넘기는 화면 계약의 JSON 값(ADR-0018). 모양의 원본은 `web/support/view-state.ts`다.
/// 웹 브리지·Android 브리지·터미널 기록이 이 값 하나로 화면 상태를 주고받는다.
public indirect enum ViewJSON: Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case string(String)
    case array([ViewJSON])
    case object([String: ViewJSON])

    public subscript(key: String) -> ViewJSON? {
        guard case .object(let fields) = self else { return nil }
        return fields[key]
    }

    public var string: String? { if case .string(let value) = self { value } else { nil } }
    public var int: Int? { if case .int(let value) = self { value } else { nil } }
    public var bool: Bool? { if case .bool(let value) = self { value } else { nil } }
    public var array: [ViewJSON]? { if case .array(let value) = self { value } else { nil } }
    public var isNull: Bool { self == .null }

    /// `kind` 필드를 가진 객체. 나머지 필드는 그대로 둔다.
    public static func kind(_ kind: String, _ fields: [String: ViewJSON] = [:]) -> ViewJSON {
        .object(fields.merging(["kind": .string(kind)]) { _, kind in kind })
    }

    public static func optional(_ value: String?) -> ViewJSON { value.map(ViewJSON.string) ?? .null }
    public static func optional(_ value: Int?) -> ViewJSON { value.map(ViewJSON.int) ?? .null }
    public static func optional(_ value: Bool?) -> ViewJSON { value.map(ViewJSON.bool) ?? .null }
    public static func strings(_ values: [String]) -> ViewJSON { .array(values.map(ViewJSON.string)) }
    public static func ints(_ values: [Int]) -> ViewJSON { .array(values.map(ViewJSON.int)) }

    /// 값이 null이면 nil, 문자열이면 그 값. 다른 모양이면 읽기 실패(이중 Optional의 바깥 nil).
    public func optionalString(_ key: String) -> String?? {
        switch self[key] {
        case nil, .null?: .some(nil)
        case .string(let value)?: .some(value)
        default: nil
        }
    }

    public func optionalInt(_ key: String) -> Int?? {
        switch self[key] {
        case nil, .null?: .some(nil)
        case .int(let value)?: .some(value)
        default: nil
        }
    }

    public func strings(_ key: String) -> [String]? {
        self[key]?.array?.compactMap(\.string)
    }

    public func ints(_ key: String) -> [Int]? {
        self[key]?.array?.compactMap(\.int)
    }
}

extension ViewJSON: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([ViewJSON].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: ViewJSON].self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

extension ViewJSON {
    /// JSON 글. 키는 정렬한다(같은 상태면 같은 글).
    public var text: String { jsonValue.serialized }

    /// 읽지 못하면 nil. 정수가 아닌 수는 화면 계약에 없어 읽지 못한 것으로 본다.
    public init?(text: String) {
        guard let json = try? JSONValue.parse(text), let value = ViewJSON(json) else { return nil }
        self = value
    }

    private var jsonValue: JSONValue {
        switch self {
        case .null: .null
        case .bool(let value): .bool(value)
        case .int(let value): .number(String(value))
        case .string(let value): .string(value)
        case .array(let values): .array(values.map(\.jsonValue))
        case .object(let fields): .object(fields.mapValues(\.jsonValue))
        }
    }

    private init?(_ json: JSONValue) {
        switch json {
        case .null: self = .null
        case .bool(let value): self = .bool(value)
        case .number(let digits):
            // `1.0`처럼 쓴 정수도 정수로 읽는다.
            guard let value = Int(digits) ?? Double(digits).flatMap(Int.init(exactly:)) else { return nil }
            self = .int(value)
        case .string(let value): self = .string(value)
        case .array(let items):
            let values = items.compactMap(ViewJSON.init)
            guard values.count == items.count else { return nil }
            self = .array(values)
        case .object(let fields):
            let values = fields.compactMapValues(ViewJSON.init)
            guard values.count == fields.count else { return nil }
            self = .object(values)
        }
    }
}

/// 화면 계약 JSON으로 오가는 값.
public protocol ViewJSONConvertible {
    var viewJSON: ViewJSON { get }
    init?(viewJSON: ViewJSON)
}

public extension Array where Element: ViewJSONConvertible {
    var viewJSON: ViewJSON { .array(map(\.viewJSON)) }

    /// 하나라도 읽지 못하면 nil.
    init?(viewJSON: ViewJSON?) {
        guard let array = viewJSON?.array else { return nil }
        var values: [Element] = []
        for element in array {
            guard let value = Element(viewJSON: element) else { return nil }
            values.append(value)
        }
        self = values
    }
}

public extension Optional where Wrapped: ViewJSONConvertible {
    var viewJSON: ViewJSON { map(\.viewJSON) ?? .null }

    /// null이면 `.some(nil)`, 읽지 못하면 nil.
    static func from(_ value: ViewJSON?) -> Wrapped?? {
        guard let value, value != .null else { return .some(nil) }
        return Wrapped(viewJSON: value).map { .some($0) }
    }
}
