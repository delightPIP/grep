import Foundation

// 땅굴 두더지의 동작 순서(#233). 웹 `web/ui/burrow.tsx`의 `stepsFor`를 옮겼다.
// 화면 그리기와 떼어 두어 순서만 단위 테스트한다.

/// 일곱 동작. 끌어 오기·누르기·기본은 뷰가 스스로 정하고, 나머지는 core가 `mole`로 넘긴다.
public enum TerminalBurrowAction: Equatable, Sendable {
    case idle
    case seek
    case dragover
    case save
    case handoff
    case error
    case poke

    init(_ cue: TerminalMoleCue.Action) {
        switch cue {
        case .seek: self = .seek
        case .save: self = .save
        case .handoff: self = .handoff
        case .error: self = .error
        }
    }
}

/// 땅굴 한 칸의 지금 모습.
struct TerminalBurrowScene: Equatable, Sendable {
    enum Frame: Equatable, Sendable {
        case up
        case blink
        case `catch`
        case hold
        case give
    }

    enum Mark: Equatable, Sendable {
        case bang
        case ask
    }

    enum Doc: Equatable, Sendable {
        case fall
        case fly
    }

    /// 땅 위 가로 위치(0~1).
    var x: Double = TerminalBurrowScript.seekLeft
    /// 0이면 땅 위, 1이면 땅속.
    var depth = 0
    var frame: Frame = .up
    /// 땅속을 지나는 흙 둔덕의 가로 위치. 없으면 nil.
    var mound: Double?
    var mark: Mark?
    var doc: Doc?
    /// 흙 튀김을 다시 틀 때마다 1씩 는다.
    var dust = 0
    var shake = false
    /// 고개 젓기를 틀 때마다 1씩 는다. 틀림이 잇달아 와도 다시 젓게 한다.
    var shakes = 0
    var cheer = false
}

/// `delay` 밀리초를 기다린 뒤 장면을 바꾼다.
struct TerminalBurrowStep: Sendable {
    let delay: Int
    let change: @Sendable (inout TerminalBurrowScene) -> Void

    func applied(to scene: TerminalBurrowScene) -> TerminalBurrowScene {
        var next = scene
        change(&next)
        return next
    }
}

enum TerminalBurrowScript {
    static let center = 0.5
    static let seekLeft = 0.14
    static let seekRight = 0.86
    /// 누르면 지금 자리에서 이만큼은 떨어진 곳에서 나온다.
    static let pokeMinJump = 0.3
    static let blinkEveryMilliseconds = 3400
    static let blinkForMilliseconds = 140
    private static let pokeTries = 20

    /// 동작 하나의 차례. 맨 앞은 늘 앞 동작의 흔적을 지우는 단계다.
    static func steps(
        for action: TerminalBurrowAction,
        from scene: TerminalBurrowScene,
        random: () -> Double = { Double.random(in: 0..<1) }
    ) -> [TerminalBurrowStep] {
        [reset] + actionSteps(action, from: scene, random: random)
    }

    /// 차례를 모두 밟았을 때의 장면들(테스트와 미리보기용). 시작 장면은 넣지 않는다.
    static func scenes(for action: TerminalBurrowAction, from scene: TerminalBurrowScene) -> [TerminalBurrowScene] {
        var current = scene
        return steps(for: action, from: scene).map { step in
            current = step.applied(to: current)
            return current
        }
    }

    private static let reset = TerminalBurrowStep(delay: 0) {
        $0.doc = nil
        $0.mound = nil
        $0.shake = false
        $0.mark = nil
        $0.cheer = false
        $0.depth = 0
    }

    private static func actionSteps(
        _ action: TerminalBurrowAction,
        from scene: TerminalBurrowScene,
        random: () -> Double
    ) -> [TerminalBurrowStep] {
        switch action {
        case .seek:
            let target = scene.x < center ? seekRight : seekLeft
            return dig(from: scene.x, to: target) + [
                step(320) { $0.frame = .hold; $0.mark = .bang },
                step(1100) { $0.frame = .up; $0.mark = nil },
            ]
        case .dragover:
            if isAtCenter(scene) {
                return [step(0) { $0.frame = .catch; $0.cheer = true }]
            }
            return pop(at: center, frame: .catch) + [step(0) { $0.cheer = true }]
        case .save:
            let lead = isAtCenter(scene) ? [step(0) { $0.frame = .catch }] : pop(at: center, frame: .catch)
            return lead + [
                step(200) { $0.doc = .fall; $0.cheer = false },
                step(420) { $0.doc = nil; $0.frame = .hold },
                step(500) { $0.frame = .blink },
                step(120) { $0.depth = 1; $0.dust += 1 },
                step(520) { $0.frame = .up },
                step(80) { $0.depth = 0 },
            ]
        case .handoff:
            return [
                step(0) { $0.frame = .give },
                step(260) { $0.doc = .fly; $0.frame = .up },
                step(760) { $0.doc = nil },
            ]
        case .error:
            return [
                step(0) { $0.frame = .blink; $0.mark = .ask; $0.shake = true; $0.shakes += 1 },
                step(760) { $0.shake = false; $0.mark = nil; $0.frame = .up },
            ]
        case .poke:
            return dig(from: scene.x, to: pokeTarget(from: scene.x, random: random))
        case .idle:
            return [step(0) { $0.frame = .up }]
        }
    }

    /// 파고 들어가 땅속으로 target까지 가서 나온다.
    private static func dig(from: Double, to target: Double) -> [TerminalBurrowStep] {
        [
            step(0) { $0.frame = .blink; $0.cheer = false; $0.mark = nil },
            step(120) { $0.depth = 1; $0.dust += 1 },
            step(320) { $0.mound = from },
            step(60) { $0.mound = target },
            step(1050) { $0.x = target; $0.mound = nil; $0.frame = .up },
            step(40) { $0.depth = 0 },
        ]
    }

    /// 쏙 들어갔다 x에서 나온다.
    private static func pop(at x: Double, frame: TerminalBurrowScene.Frame) -> [TerminalBurrowStep] {
        [
            step(0) { $0.depth = 1; $0.mark = nil },
            step(280) { $0.x = x; $0.frame = frame },
            step(40) { $0.depth = 0 },
        ]
    }

    /// 지금 자리에서 `pokeMinJump` 이상 떨어진 곳. 운 나쁘게 계속 가까우면 반대쪽 끝으로 간다.
    private static func pokeTarget(from x: Double, random: () -> Double) -> Double {
        for _ in 0..<pokeTries {
            let next = 0.1 + random() * 0.8
            if abs(next - x) >= pokeMinJump { return next }
        }
        return x < center ? seekRight : seekLeft
    }

    private static func isAtCenter(_ scene: TerminalBurrowScene) -> Bool {
        scene.depth == 0 && abs(scene.x - center) < 0.02
    }

    private static func step(_ delay: Int, _ change: @escaping @Sendable (inout TerminalBurrowScene) -> Void) -> TerminalBurrowStep {
        TerminalBurrowStep(delay: delay, change: change)
    }
}
