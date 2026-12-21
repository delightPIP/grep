import FeatureTerminalInterface
import FeatureTerminalUI
import GrepCore
import Observation
import RIBs
import RIBsSwiftUI
import SwiftUI

/// 터미널을 감싸는 호스트(하단 탭 컨테이너)와 주고받는 최소 컨텍스트.
@MainActor
public struct TerminalHostContext {
    public let isKeyboardVisible: Binding<Bool>
    public let scrollToBottomTrigger: Binding<Int>
    public let itemCount: Int?
    public let pickedNumbers: Set<Int>
    public let sendCommand: @MainActor (String) -> Void
    /// 입력줄에 글을 찍는다(실행하지 않음). 보관함 선택 바 `묶음 _`가 쓴다.
    public let stageInput: @MainActor (String) -> Void
    /// 지금 확인 질문(`버리기?`·`로그아웃?` 등)의 답을 기다리는지. 부를 때마다 최신 상태를 읽는다.
    public let isAwaitingAnswer: @MainActor () -> Bool
    /// 그 번호를 마지막으로 연 자세히 보기(#273). 아직 응답 전이면 nil.
    let itemDetail: @MainActor (Int) -> TerminalItemDetailPresentation?

    public init(
        isKeyboardVisible: Binding<Bool>,
        scrollToBottomTrigger: Binding<Int>,
        itemCount: Int?,
        pickedNumbers: Set<Int>,
        sendCommand: @escaping @MainActor (String) -> Void,
        stageInput: @escaping @MainActor (String) -> Void = { _ in },
        isAwaitingAnswer: @escaping @MainActor () -> Bool = { false },
        itemDetail: @escaping @MainActor (Int) -> TerminalItemDetailPresentation? = { _ in nil }
    ) {
        self.isKeyboardVisible = isKeyboardVisible
        self.scrollToBottomTrigger = scrollToBottomTrigger
        self.itemCount = itemCount
        self.pickedNumbers = pickedNumbers
        self.sendCommand = sendCommand
        self.stageInput = stageInput
        self.isAwaitingAnswer = isAwaitingAnswer
        self.itemDetail = itemDetail
    }

    /// 보관함에서 연 자세히 보기 새 화면(#273). 터미널의 마지막 `열기` 결과를 그리고, 처리가 끝나 다시 오면 새로 그린다.
    @MainActor
    public func itemDetailScreen(
        number: Int,
        onCommand: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) -> AnyView {
        AnyView(TerminalItemDetailScreen(detail: itemDetail(number), onCommand: onCommand, onClose: onClose))
    }
}

/// 터미널 피처의 어댑터를 만든다(ADR-0015).
@MainActor
public final class TerminalScreenFactory: TerminalViewFactory {
    private let wrapContent: (@MainActor (AnyView, TerminalHostContext) -> AnyView)?

    public init(wrapContent: (@MainActor (AnyView, TerminalHostContext) -> AnyView)? = nil) {
        self.wrapContent = wrapContent
    }

    public func makeTerminalView() -> any TerminalViewContract {
        TerminalScreen(wrapContent: wrapContent)
    }
}

/// 코어 `TerminalViewContract`를 구현하고 상태를 풀어 순수 뷰(`FeatureTerminalUI`)에 넘긴다.
@MainActor
final class TerminalScreen: StateViewContract, SwiftUIRenderable {
    var onAction: (@MainActor (TerminalViewAction) -> Void)?
    private let model = TerminalModel()
    private let wrapContent: (@MainActor (AnyView, TerminalHostContext) -> AnyView)?

    init(wrapContent: (@MainActor (AnyView, TerminalHostContext) -> AnyView)? = nil) {
        self.wrapContent = wrapContent
    }

    func render(_ state: TerminalViewState) {
        model.presentation = TerminalStateMapper.map(state)
        model.itemCount = state.itemCount
        model.pickedNumbers = Set(state.selection.map(\.number))
    }

    func makeView() -> AnyView {
        AnyView(
            TerminalContent(
                model: model,
                wrapContent: wrapContent
            ) { [weak self] action in
                self?.onAction?(action)
            }
        )
    }
}

@MainActor @Observable
final class TerminalModel {
    var presentation = TerminalPresentation()
    var itemCount: Int?
    var pickedNumbers: Set<Int> = []
}

private struct TerminalContent: View {
    let model: TerminalModel
    let wrapContent: (@MainActor (AnyView, TerminalHostContext) -> AnyView)?
    let send: (TerminalViewAction) -> Void
    @State private var isKeyboardVisible = false
    @State private var scrollToBottomTrigger = 0

    var body: some View {
        let terminalView = AnyView(
            TerminalView(
                presentation: model.presentation,
                scrollToBottomTrigger: scrollToBottomTrigger,
                onInputChange: { send(.inputChanged(text: $0)) },
                onSubmit: { send(.submitted(text: $0)) },
                onRun: { send(.submittedPreservingInput(text: $0)) },
                onPaste: { send(.pasted(text: $0)) },
                onMoreRequested: { send(.moreRequested) },
                onReviseSubmit: { number, title, summary in
                    send(.reviseSubmitted(number: number, title: title, summary: summary))
                },
                onReviseCancel: { send(.reviseCancelled) },
                onSamplesRequest: { send(.samplesRequested) },
                onKeyboardVisibilityChange: { isKeyboardVisible = $0 }
            )
        )
        if let wrapContent {
            let context = TerminalHostContext(
                isKeyboardVisible: $isKeyboardVisible,
                scrollToBottomTrigger: $scrollToBottomTrigger,
                itemCount: model.itemCount,
                pickedNumbers: model.pickedNumbers,
                // 탭·보관함 버튼으로 실행한다. 터미널 입력줄에 치던 글은 지우지 않는다(U16-A-12).
                sendCommand: { command in
                    send(.submittedPreservingInput(text: command))
                },
                stageInput: { text in
                    send(.inputChanged(text: text))
                },
                isAwaitingAnswer: { [model] in model.presentation.pendingConfirm != nil },
                itemDetail: { [model] number in model.presentation.latestItemDetail(number: number) }
            )
            wrapContent(terminalView, context)
        } else {
            terminalView
        }
    }
}
