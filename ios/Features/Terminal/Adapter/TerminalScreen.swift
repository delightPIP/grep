import FeatureTerminalInterface
import FeatureTerminalUI
import ItemDomain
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
    /// 고른 자료. 고른 차례다. 보관함 선택 바가 목록에 없는 자료도 쓰게 통째로 준다(U12-B-05).
    public let pickedItems: [ItemRef]
    public let sendCommand: @MainActor (String) -> Void
    /// 입력줄에 글을 찍는다(실행하지 않음). 보관함 선택 바 `묶음 _`가 쓴다.
    public let stageInput: @MainActor (String) -> Void
    /// 지금 확인 질문(`버리기?`·`로그아웃?` 등)의 답을 기다리는지. 부를 때마다 최신 상태를 읽는다.
    public let isAwaitingAnswer: @MainActor () -> Bool
    /// 그 번호의 자세히 보기 화면에 그릴 것(#273). 답을 기다리는 중·자세히 보기·`열기` 실패 줄(U12-A-02).
    let itemDetail: @MainActor (Int) -> TerminalItemDetailContent

    public init(
        isKeyboardVisible: Binding<Bool>,
        scrollToBottomTrigger: Binding<Int>,
        itemCount: Int?,
        pickedItems: [ItemRef],
        sendCommand: @escaping @MainActor (String) -> Void,
        stageInput: @escaping @MainActor (String) -> Void = { _ in },
        isAwaitingAnswer: @escaping @MainActor () -> Bool = { false },
        itemDetail: @escaping @MainActor (Int) -> TerminalItemDetailContent = { _ in .loading }
    ) {
        self.isKeyboardVisible = isKeyboardVisible
        self.scrollToBottomTrigger = scrollToBottomTrigger
        self.itemCount = itemCount
        self.pickedItems = pickedItems
        self.sendCommand = sendCommand
        self.stageInput = stageInput
        self.isAwaitingAnswer = isAwaitingAnswer
        self.itemDetail = itemDetail
    }

    public var pickedNumbers: Set<Int> { Set(pickedItems.map(\.number)) }

    /// 보관함에서 연 자세히 보기 새 화면(#273). 터미널의 마지막 `열기` 결과를 그리고, 처리가 끝나 다시 오면 새로 그린다.
    /// `열기`가 실패로 끝났으면 그 실패 줄을 그린다(U12-A-02).
    @MainActor
    public func itemDetailScreen(
        number: Int,
        onCommand: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) -> AnyView {
        AnyView(TerminalItemDetailScreen(content: itemDetail(number), onCommand: onCommand, onClose: onClose))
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
        model.pickedItems = state.selection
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
    var pickedItems: [ItemRef] = []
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
                pickedItems: model.pickedItems,
                // 탭·보관함 버튼으로 실행한다. 터미널 입력줄에 치던 글은 지우지 않는다(U16-A-12).
                sendCommand: { command in
                    send(.submittedPreservingInput(text: command))
                },
                stageInput: { text in
                    send(.inputChanged(text: text))
                },
                isAwaitingAnswer: { [model] in model.presentation.pendingConfirm != nil },
                itemDetail: { [model] number in model.presentation.itemDetailContent(number: number) }
            )
            wrapContent(terminalView, context)
        } else {
            terminalView
        }
    }
}
