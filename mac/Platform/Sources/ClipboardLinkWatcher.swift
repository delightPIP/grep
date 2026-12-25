import AppKit
import TimeInfrastructure

/// 클립보드를 읽는 쪽. 기본 구현은 `NSPasteboard.general`.
@MainActor
public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    var types: [NSPasteboard.PasteboardType] { get }
    func string() -> String?
}

@MainActor
public final class SystemPasteboard: PasteboardReading {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int { pasteboard.changeCount }
    public var types: [NSPasteboard.PasteboardType] { pasteboard.types ?? [] }
    public func string() -> String? { pasteboard.string(forType: .string) }
}

/// 복사한 링크 알림(COM-003). 맥은 클립보드가 바뀌어도 알려 주지 않아 `changeCount`를 주기적으로 본다.
/// #317 PO 확인 전: COM-003 규칙 9(주기적으로 읽지 않음)와 부딪힌다. 메뉴에서 켰을 때만 내용을 읽는다.
@MainActor
public final class ClipboardLinkWatcher {
    public static let interval: Duration = .seconds(1)
    /// 비밀번호 관리자 등이 기록하지 말라고 표시한 내용(nspasteboard.org). Windows `excluded_from_monitoring`에 해당한다.
    static let excludedTypes: Set<NSPasteboard.PasteboardType> = [
        NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
        NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
    ]

    private let pasteboard: any PasteboardReading
    private let sleeper: any Sleeper
    private let isOn: @MainActor () -> Bool
    private let onLink: @MainActor (String) -> Void
    private var lastChangeCount = 0
    private var loop: Task<Void, Never>?

    public init(
        pasteboard: any PasteboardReading,
        sleeper: any Sleeper = TaskSleeper(),
        isOn: @escaping @MainActor () -> Bool,
        onLink: @escaping @MainActor (String) -> Void
    ) {
        self.pasteboard = pasteboard
        self.sleeper = sleeper
        self.isOn = isOn
        self.onLink = onLink
    }

    /// 시작하기 전에 복사해 둔 것은 알리지 않는다.
    public func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        loop = Task { [weak self, sleeper] in
            while !Task.isCancelled {
                await sleeper.sleep(for: Self.interval)
                guard !Task.isCancelled else { return }
                self?.check()
            }
        }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
    }

    private func check() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        guard isOn(), Self.excludedTypes.isDisjoint(with: pasteboard.types) else { return }
        guard let text = pasteboard.string(), let link = LinkText.asLink(text) else { return }
        onLink(link)
    }
}
