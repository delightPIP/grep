import Carbon.HIToolbox

/// 전역 단축키 하나(Carbon 키 코드와 수식키).
public struct HotKey: Equatable, Sendable {
    public let keyCode: UInt32
    public let modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// 빠른 창 열고 닫기(DSK-003 맥 기본 단축키, #331 9번). `⌘⇧G`는 Finder·Safari·Xcode와 겹쳐 쓰지 않는다.
    public static let quickDefault = HotKey(keyCode: UInt32(kVK_ANSI_G), modifiers: UInt32(controlKey | shiftKey))

    /// 카드에 보일 이름. 두더지 카드 문구(`MoleCopy`)와 같은 표기다.
    var label: String { self == .quickDefault ? "⌃⇧G" : "단축키" }
}

@MainActor
public protocol HotKeyRegistering: AnyObject {
    func register(_ key: HotKey, handler: @escaping @MainActor () -> Void) -> OSStatus
}

/// 빠른 창 단축키(DSK-003). 등록에 실패하면 두더지 카드에 보일 이유를 돌려준다(규칙 4).
@MainActor
public final class GlobalShortcut {
    private let registrar: any HotKeyRegistering

    public init(registrar: any HotKeyRegistering = CarbonHotKeyRegistrar()) {
        self.registrar = registrar
    }

    /// 성공하면 nil, 실패하면 이유 문구.
    public func start(_ key: HotKey, onPress: @escaping @MainActor () -> Void) -> String? {
        let status = registrar.register(key, handler: onPress)
        switch Int(status) {
        case Int(noErr): return nil
        case eventHotKeyExistsErr: return "다른 앱이 \(key.label)를 쓰는 중"
        default: return "\(key.label) 등록 오류 \(status)"
        }
    }
}

/// Carbon `RegisterEventHotKey`로 단축키를 건다. 손쉬운 사용 권한이 필요 없다.
@MainActor
public final class CarbonHotKeyRegistrar: HotKeyRegistering {
    private static let signature: OSType = 0x4752_4550 // "GREP"
    private static var handlers: [UInt32: @MainActor () -> Void] = [:]
    private static var eventHandlerInstalled = false
    private var nextID: UInt32 = 1
    private var refs: [EventHotKeyRef] = []

    public init() {}

    public func register(_ key: HotKey, handler: @escaping @MainActor () -> Void) -> OSStatus {
        let installStatus = Self.installEventHandler()
        guard installStatus == noErr else { return installStatus }
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            key.keyCode, key.modifiers, EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(), 0, &ref
        )
        guard status == noErr, let ref else { return status }
        refs.append(ref)
        Self.handlers[id] = handler
        return noErr
    }

    private static func installEventHandler() -> OSStatus {
        guard !eventHandlerInstalled else { return noErr }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            let read = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
            )
            guard read == noErr else { return read }
            // Carbon 단축키 소식은 메인 스레드로 온다.
            MainActor.assumeIsolated { CarbonHotKeyRegistrar.handlers[hotKeyID.id]?() }
            return noErr
        }, 1, &spec, nil, nil)
        eventHandlerInstalled = status == noErr
        return status
    }
}
