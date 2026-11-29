import CoreGraphics
import Foundation

/// 맥 두더지 설정과 자리(Windows `settings.rs`·`mole-position.json`과 같은 값). UserDefaults에 둔다.
@MainActor
public final class MoleSettings {
    private enum Key {
        static let clipboardLinks = "clipboardLinks"
        static let autostartInitialized = "autostartInitialized"
        static let molePosition = "molePosition"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// 복사한 링크 알림(COM-003). 처음에는 꺼져 있다.
    public var clipboardLinks: Bool {
        get { defaults.bool(forKey: Key.clipboardLinks) }
        set { defaults.set(newValue, forKey: Key.clipboardLinks) }
    }

    /// 켤 때 시작을 처음 한 번 켰는지(DSK-001).
    public var autostartInitialized: Bool {
        get { defaults.bool(forKey: Key.autostartInitialized) }
        set { defaults.set(newValue, forKey: Key.autostartInitialized) }
    }

    /// 두더지 창 원점(AppKit 좌표). 없거나 값이 깨졌으면 nil.
    public var molePosition: CGPoint? {
        get {
            guard let value = defaults.dictionary(forKey: Key.molePosition),
                  let x = value["x"] as? Double, let y = value["y"] as? Double
            else { return nil }
            return CGPoint(x: x, y: y)
        }
        set {
            guard let newValue else {
                defaults.removeObject(forKey: Key.molePosition)
                return
            }
            defaults.set(["x": Double(newValue.x), "y": Double(newValue.y)], forKey: Key.molePosition)
        }
    }
}
