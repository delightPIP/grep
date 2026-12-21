import SwiftUI

// MARK: - Burrow (#233, 디자인 시스템 9절 `Burrow`, 시안 07·08)

/// 입력줄 위 땅 한 줄과 두더지. core가 준 동작(`cue`)은 `seq`가 바뀔 때만 다시 튼다.
/// 손쉬운 사용 "동작 줄이기"가 켜져 있으면 움직이지 않고 기본 모습만 보인다.
/// 맥 두더지 창(ADR-0021)도 이 그림을 쓴다.
public struct TerminalBurrowView: View {
    /// 틀 동작과 차례 번호. 번호가 바뀔 때만 다시 튼다.
    private struct Trigger: Equatable {
        let action: TerminalBurrowAction
        let seq: Int
    }

    private let trigger: Trigger?
    /// 두더지 한 변(pt). 16의 배수.
    var size: CGFloat = 48

    public init(cue: TerminalMoleCue?, size: CGFloat = 48) {
        self.trigger = cue.map { Trigger(action: TerminalBurrowAction($0.action), seq: $0.seq) }
        self.size = size
    }

    /// 맥 두더지 창처럼 core 신호(`cue`) 밖의 동작(끌어 오기·찌르기)도 틀 때 쓴다.
    public init(action: TerminalBurrowAction, seq: Int, size: CGFloat = 48) {
        self.trigger = Trigger(action: action, seq: seq)
        self.size = size
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = TerminalBurrowScene()
    @State private var playTask: Task<Void, Never>?
    /// 동작을 트는 동안에는 눈을 깜빡이지 않는다(웹은 같은 타이머 묶음으로 지운다).
    @State private var isPlaying = false

    private var px: CGFloat { size / 16 }
    private var skyHeight: CGFloat { size * 1.9 }

    public var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                sky(width: geometry.size.width)
            }
            .frame(height: skyHeight)
            .clipped()
            ground
        }
        .accessibilityElement(children: .contain)
        .onChange(of: trigger?.seq, initial: true) { _, _ in
            if let trigger { play(trigger.action) }
        }
        .task(id: reduceMotion) {
            // 동작 줄이기를 바꾸면 다시 시작한다. 켜져 있으면 깜빡이지 않는다.
            guard !reduceMotion else { return }
            await blinkLoop()
        }
        .onDisappear {
            // 땅속에 들어간 채 돌아오지 않게 하던 동작을 멈추고 서 있는 모습으로 둔다.
            playTask?.cancel()
            isPlaying = false
            scene = TerminalBurrowScene(x: scene.x)
        }
    }

    // MARK: 하늘(땅 위)

    private func sky(width: CGFloat) -> some View {
        let moleX = scene.x * width
        return ZStack(alignment: .topLeading) {
            if let mound = scene.mound {
                TerminalPixels(rows: TerminalMoleSprites.mound, px: px)
                    .position(x: mound * width, y: skyHeight - 2 * px)
                    .animation(.timingCurve(0.45, 0, 0.55, 1, duration: 1), value: scene.mound)
            }
            if scene.dust > 0 {
                // CSS처럼 흙 알의 왼쪽 아래 귀퉁이를 두더지 자리 땅에 둔다.
                BurrowDust(size: size)
                    .id(scene.dust)
                    .position(x: moleX + size / 24, y: skyHeight - size / 24)
            }
            if let mark = scene.mark {
                let rows = TerminalMoleSprites.mark(mark)
                TerminalPixels(rows: rows, px: px)
                    .position(x: moleX, y: skyHeight - size * 1.04 - CGFloat(rows.count) * px / 2)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if let doc = scene.doc {
                BurrowDoc(kind: doc, size: size)
                    .position(x: moleX, y: skyHeight - size * 0.25 - 2.5 * px)
            }
            moleButton
                .position(x: moleX, y: skyHeight - size / 2)
        }
        .animation(.easeOut(duration: 0.24), value: scene.mark)
    }

    private var moleButton: some View {
        Button {
            play(.poke)
        } label: {
            TerminalPixels(rows: TerminalMoleSprites.frame(scene.frame), px: px)
                .offset(y: CGFloat(scene.depth) * size)
                .animation(reduceMotion ? nil : .linear(duration: 0.28), value: scene.depth)
                .modifier(BurrowCheer(isOn: scene.cheer && !reduceMotion, size: size))
                .frame(width: size, height: size)
                .clipped()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: scene.shakes) { content, offset in
            content.offset(x: offset)
        } keyframes: { _ in
            let swing = size / 16
            LinearKeyframe(-swing, duration: 0.09)
            LinearKeyframe(swing, duration: 0.09)
            LinearKeyframe(-swing, duration: 0.09)
            LinearKeyframe(swing, duration: 0.09)
            LinearKeyframe(-swing, duration: 0.09)
            LinearKeyframe(swing, duration: 0.09)
            LinearKeyframe(-swing, duration: 0.09)
            LinearKeyframe(0, duration: 0.09)
        }
        .accessibilityLabel("그렙 두더지")
        .accessibilityHint("누르면 땅속으로 들어갔다 나온다")
    }

    // MARK: 땅

    private var ground: some View {
        Canvas { context, canvasSize in
            context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(TerminalMoleSprites.soil))
            let stripe = size / 4
            let gap = size / 12
            var x: CGFloat = stripe
            while x < canvasSize.width {
                context.fill(Path(CGRect(x: x, y: 0, width: gap, height: canvasSize.height)), with: .color(TerminalMoleSprites.soilDark))
                x += stripe + gap
            }
            context.fill(Path(CGRect(x: 0, y: 0, width: canvasSize.width, height: px)), with: .color(TerminalMoleSprites.soilDark))
        }
        .frame(height: size / 6)
        .accessibilityHidden(true)
    }

    // MARK: 동작

    private func play(_ action: TerminalBurrowAction) {
        guard !reduceMotion else { return }
        playTask?.cancel()
        let steps = TerminalBurrowScript.steps(for: action, from: scene)
        isPlaying = true
        playTask = Task { @MainActor in
            for step in steps {
                if step.delay > 0 {
                    try? await Task.sleep(for: .milliseconds(step.delay))
                }
                guard !Task.isCancelled else { return }
                scene = step.applied(to: scene)
            }
            isPlaying = false
        }
    }

    /// 가만히 서 있으면 가끔 눈을 깜빡인다.
    private func blinkLoop() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(TerminalBurrowScript.blinkEveryMilliseconds))
            guard !isPlaying, scene.frame == .up, scene.depth == 0, scene.mark == nil else { continue }
            scene.frame = .blink
            try? await Task.sleep(for: .milliseconds(TerminalBurrowScript.blinkForMilliseconds))
            // 그사이 동작이 시작됐으면 그 동작의 모습을 건드리지 않는다.
            if !isPlaying, scene.frame == .blink { scene.frame = .up }
        }
    }
}

/// 끌어 오기 만세: 몸을 조금 들썩인다.
private struct BurrowCheer: ViewModifier {
    let isOn: Bool
    let size: CGFloat

    func body(content: Content) -> some View {
        if isOn {
            content.phaseAnimator([false, true]) { view, lifted in
                view.offset(y: lifted ? -size / 16 : 0)
            } animation: { _ in .linear(duration: 0.25) }
        } else {
            content
        }
    }
}

/// 떨어지는 문서(저장)와 던지는 문서(넘기기).
private struct BurrowDoc: View {
    let kind: TerminalBurrowScene.Doc
    let size: CGFloat
    @State private var offset: CGSize = .zero
    @State private var opacity = 1.0

    var body: some View {
        TerminalPixels(rows: TerminalMoleSprites.doc, px: size / 16)
            .offset(offset)
            .opacity(opacity)
            .onAppear(perform: start)
    }

    private func start() {
        switch kind {
        case .fall:
            offset = CGSize(width: 0, height: -size * 1.1)
            opacity = 0.4
            withAnimation(.easeIn(duration: 0.42)) {
                offset = .zero
                opacity = 1
            }
        case .fly:
            // CSS `margin-left: 0.3 * size`는 왼쪽 끝을 옮기므로 문서 가운데는 두더지 자리에서 0.425 * size 오른쪽이다.
            let start = size * 0.425
            offset = CGSize(width: start, height: 0)
            withAnimation(.easeOut(duration: 0.3)) {
                offset = CGSize(width: start + size * 1.6, height: -size * 0.7)
            } completion: {
                withAnimation(.easeIn(duration: 0.45)) {
                    offset = CGSize(width: start + size * 4, height: -size * 0.2)
                    opacity = 0
                }
            }
        }
    }
}

/// 파고 들어갈 때 튀는 흙 네 알.
private struct BurrowDust: View {
    let size: CGFloat
    @State private var spread = false

    private static let directions: [(dx: CGFloat, dy: CGFloat, dark: Bool)] = [
        (-1.1, -0.9, false), (-0.6, -1.3, true), (0.7, -1.2, false), (1.2, -0.8, true),
    ]

    var body: some View {
        ZStack {
            ForEach(Self.directions.indices, id: \.self) { index in
                let direction = Self.directions[index]
                Rectangle()
                    .fill(direction.dark ? TerminalMoleSprites.soilDark : TerminalMoleSprites.soil)
                    .frame(width: size / 12, height: size / 12)
                    .offset(x: spread ? direction.dx * size : 0, y: spread ? direction.dy * size : 0)
                    .opacity(spread ? 0 : 1)
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { spread = true }
        }
    }
}

#Preview("땅굴 두더지") {
    struct Demo: View {
        @State private var cue: TerminalMoleCue?
        var body: some View {
            VStack(spacing: 12) {
                TerminalBurrowView(cue: cue)
                HStack {
                    ForEach([TerminalMoleCue.Action.seek, .save, .handoff, .error], id: \.self) { action in
                        Button(String(describing: action)) {
                            cue = TerminalMoleCue(action: action, seq: (cue?.seq ?? 0) + 1)
                        }
                    }
                }
            }
            .padding()
            .background(TerminalPalette.system.surface)
        }
    }
    return Demo()
}
