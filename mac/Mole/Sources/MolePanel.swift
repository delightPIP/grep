import AppKit
import DesktopDomain
import GrepMacPlatform
import SwiftUI

/// 두더지 창(ADR-0021): 항상 위·투명·포커스를 뺏지 않는 패널. 자리 기억·가장자리 붙이기·클릭 통과·마우스 올림을 맡는다.
@MainActor
public final class MolePanel {
    /// 옮긴 뒤 이만큼 더 움직이지 않으면 붙이고 저장한다(Windows `SETTLE`).
    static let settle: Duration = .milliseconds(400)
    /// 마우스가 두더지·카드 위인지 보는 주기(Windows `HIT_POLL`).
    static let hitPoll: TimeInterval = 0.05

    public let controller: MoleController
    private let settings: MoleSettings
    private let scene = MoleScene()
    private let panel: NSPanel
    private let onMolePressed: () -> Void
    /// 놓은 것을 저장한다. 로그인 전이면 nil.
    private let saveDropped: ([DroppedThing]) async -> MoleDropResult?
    private var hitTimer: Timer?
    private var settleTask: Task<Void, Never>?
    private var isHovering = false
    /// 숨긴 이유들. 하나라도 있으면 숨긴다.
    private var hideReasons: Set<String> = []

    public init(
        controller: MoleController,
        settings: MoleSettings,
        onMolePressed: @escaping () -> Void,
        saveDropped: @escaping ([DroppedThing]) async -> MoleDropResult?
    ) {
        self.controller = controller
        self.settings = settings
        self.onMolePressed = onMolePressed
        self.saveDropped = saveDropped
        self.panel = Self.makePanel()
        let hosting = NSHostingView(rootView: MoleView(
            controller: controller,
            scene: scene,
            onMolePressed: { [weak self] in self?.molePressed() },
            onMoleDragged: { [weak self] in self?.dragWindow() },
            onDropTargeted: { [weak self] in self?.dropTargeted($0) },
            onDrop: { [weak self] in self?.dropped($0) ?? false }
        ))
        // 창 크기는 350×110 고정이다. SwiftUI 화면 크기에 창을 맞추지 않는다.
        hosting.sizingOptions = []
        panel.contentView = hosting
        panel.setContentSize(MoleLayout.windowSize)
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.windowMoved() }
        }
    }

    public func show() {
        let origin = MolePlacement.restore(saved: settings.molePosition, size: MoleLayout.windowSize, areas: Self.workAreas())
        panel.setFrameOrigin(origin)
        updateSide()
        panel.orderFrontRegardless()
        startHitTesting()
    }

    /// 빠른 창을 두더지 위에 둘 때 쓰는 두더지 그림 영역(화면 좌표).
    public var moleFrame: CGRect { moleRect(in: panel.frame) }

    /// [reason] 때문에 숨기거나 다시 보인다. 이유가 하나도 없을 때만 보인다.
    public func setHidden(_ hidden: Bool, reason: String) {
        if hidden { hideReasons.insert(reason) } else { hideReasons.remove(reason) }
        if hideReasons.isEmpty {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    // MARK: 창 만들기·옮기기

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: MoleLayout.windowSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // 전체 화면 앱(발표·게임·영상)의 Space에는 뜨지 않는다(DSK-001 규칙 3). `.fullScreenAuxiliary`를 넣지 않는 이유다.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        return panel
    }

    private static func workAreas() -> [CGRect] {
        NSScreen.screens.map(\.visibleFrame)
    }

    private func molePressed() {
        scene.play(.poke)
        onMolePressed()
    }

    private func dragWindow() {
        guard let event = NSApp.currentEvent, event.type == .leftMouseDragged || event.type == .leftMouseDown else { return }
        panel.performDrag(with: event)
    }

    private func windowMoved() {
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.settle)
            guard !Task.isCancelled else { return }
            self?.settle()
        }
    }

    private func settle() {
        let current = panel.frame.origin
        let snapped = MolePlacement.snap(current, size: MoleLayout.windowSize, areas: Self.workAreas())
        if snapped != current { panel.setFrameOrigin(snapped) }
        settings.molePosition = snapped
        updateSide()
    }

    private func updateSide() {
        scene.side = MolePlacement.cardSide(
            moleFrame: moleRect(in: CGRect(origin: panel.frame.origin, size: MoleLayout.windowSize)),
            areas: Self.workAreas(),
            cardWidth: MoleLayout.cardWidth
        )
    }

    // MARK: 놓기(DSK-002)

    private func dropTargeted(_ isTargeted: Bool) {
        controller.send(isTargeted ? .dragEntered : .dragLeft)
        scene.play(isTargeted ? .dragover : .idle)
    }

    private func dropped(_ providers: [NSItemProvider]) -> Bool {
        scene.play(.save)
        controller.send(.dropSaving)
        Task { [weak self] in
            let things = await MoleDrop.things(from: providers)
            guard let self else { return }
            guard !things.isEmpty else {
                // 읽을 수 있는 파일·링크·글이 없으면 `받지 않는 형식`(DSK-002).
                let unreadable = MoleDropResult(
                    saved: 0, already: 0, inTrash: 0, alreadyNumbers: [], failures: [.unsupportedFormat(fileExtension: "")]
                )
                controller.send(.dropFinished(unreadable))
                return
            }
            let result = await saveDropped(things)
            controller.send(result.map(MoleEvent.dropFinished) ?? .dropUnavailable)
        }
        return true
    }

    // MARK: 클릭 통과·마우스 올림

    private func startHitTesting() {
        hitTimer?.invalidate()
        hitTimer = Timer.scheduledTimer(withTimeInterval: Self.hitPoll, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.hitTest() }
        }
    }

    /// 두더지 위, 또는 카드가 떠 있을 때 카드 위면 클릭을 받고 아니면 아래 창으로 넘긴다(Windows `over_hit_area`).
    private func hitTest() {
        let mouse = NSEvent.mouseLocation
        let frame = panel.frame
        let overMole = moleRect(in: frame).contains(mouse)
        let overCard = controller.card != nil && cardRect(in: frame).contains(mouse)
        panel.ignoresMouseEvents = !(overMole || overCard)
        if overMole != isHovering {
            isHovering = overMole
            controller.send(.hoverChanged(overMole))
        }
    }

    private func moleRect(in frame: CGRect) -> CGRect {
        let x = scene.side == .left ? frame.maxX - MoleLayout.moleWidth : frame.minX
        return CGRect(x: x, y: frame.minY, width: MoleLayout.moleWidth, height: frame.height)
    }

    private func cardRect(in frame: CGRect) -> CGRect {
        let x = scene.side == .left ? frame.minX : frame.minX + MoleLayout.moleWidth
        return CGRect(x: x, y: frame.minY, width: MoleLayout.cardWidth, height: frame.height)
    }
}
