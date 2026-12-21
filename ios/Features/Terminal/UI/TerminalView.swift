import SwiftUI

// 터미널 순수 SwiftUI 뷰(ADR-0015).
// 배치는 `/Users/carti/Desktop/grep-design`의 M1(MobileHome)·M2(MobileKeys)·M3(MobileSearch)·MTopBar·MCommandBar·MList 기준.
// 블록별 하위 뷰: TerminalTopBar, TerminalIntroView, TerminalLineView, TerminalWelcomeView, TerminalSelectionBar, TerminalBurrowView, TerminalCommandBar.

public struct TerminalView: View {
    let presentation: TerminalPresentation
    let scrollToBottomTrigger: Int
    let onInputChange: (String) -> Void
    let onSubmit: (String) -> Void
    /// 칩·버튼·줄 누르기로 명령을 실행한다. 입력줄에 치던 글은 지우지 않는다(U16-A-12). 없으면 `onSubmit`.
    let onRun: ((String) -> Void)?
    let onPaste: (String) -> Void
    let onMoreRequested: () -> Void
    let onReviseSubmit: (Int, String, String) -> Void
    let onReviseCancel: () -> Void
    let onSamplesRequest: () -> Void
    let onKeyboardVisibilityChange: ((Bool) -> Void)?

    @State private var showAllKeys = false
    @State private var showShareGuide = true
    /// 줄 메뉴를 연 목록 줄(#215).
    @State private var menuRow: TerminalItemRow?
    @State private var isBundleSheetShown = false
    @State private var pickFollowUp: TerminalPickFollowUp?
    @FocusState private var isInputFocused: Bool

    public init(
        presentation: TerminalPresentation,
        scrollToBottomTrigger: Int = 0,
        onInputChange: @escaping (String) -> Void,
        onSubmit: @escaping (String) -> Void,
        onRun: ((String) -> Void)? = nil,
        onPaste: @escaping (String) -> Void,
        onMoreRequested: @escaping () -> Void,
        onReviseSubmit: @escaping (Int, String, String) -> Void = { _, _, _ in },
        onReviseCancel: @escaping () -> Void = {},
        onSamplesRequest: @escaping () -> Void = {},
        onKeyboardVisibilityChange: ((Bool) -> Void)? = nil
    ) {
        self.presentation = presentation
        self.scrollToBottomTrigger = scrollToBottomTrigger
        self.onInputChange = onInputChange
        self.onSubmit = onSubmit
        self.onRun = onRun
        self.onPaste = onPaste
        self.onMoreRequested = onMoreRequested
        self.onReviseSubmit = onReviseSubmit
        self.onReviseCancel = onReviseCancel
        self.onSamplesRequest = onSamplesRequest
        self.onKeyboardVisibilityChange = onKeyboardVisibilityChange
    }

    private let palette = TerminalPalette.dark

    private var runCommand: (String) -> Void { onRun ?? onSubmit }

    public var body: some View {
        VStack(spacing: 0) {
            TerminalTopBar(
                title: presentation.title,
                statusText: presentation.statusText,
                isOffline: presentation.isOffline,
                palette: palette
            )
            Divider().overlay(palette.line)
            logScrollArea
            if !presentation.selection.isEmpty {
                TerminalSelectionBar(
                    selection: presentation.selection,
                    palette: palette,
                    onSubmit: runCommand,
                    onBundle: { isBundleSheetShown = true }
                )
            }
            TerminalCommandBar(
                input: presentation.input,
                showAllKeys: $showAllKeys,
                isInputFocused: $isInputFocused,
                palette: palette,
                onInputChange: onInputChange,
                onSubmit: onSubmit,
                onRun: runCommand,
                onPaste: onPaste
            )
        }
        .background(palette.surface.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(item: $menuRow) { row in
            TerminalLineMenuSheet(
                row: row,
                pickedNumbers: Set(presentation.selection.map(\.number)),
                palette: palette,
                onSubmit: runCommand,
                onPickThen: { pickFollowUp = $0 },
                onClose: { menuRow = nil }
            )
        }
        .onChange(of: presentation) { _, newValue in runPickFollowUp(newValue) }
        .sheet(isPresented: $isBundleSheetShown) {
            TerminalBundleNameSheet(count: presentation.selection.count, palette: palette, onSubmit: runCommand) {
                isBundleSheetShown = false
            }
        }
        .modifier(TerminalConfirmSheetModifier(
            prompt: presentation.pendingConfirm,
            palette: palette,
            onSubmit: runCommand
        ))
        .onChange(of: isInputFocused) { _, focused in
            onKeyboardVisibilityChange?(focused)
            // 시안 M2: 빈 입력창을 누르면 명령 격자를 연다. `찾기 _`처럼 명령을 넣으며 포커스를 받으면 열지 않는다.
            // 키보드를 내리면 접는다.
            showAllKeys = focused && presentation.input.isEmpty
        }
    }

    private func runPickFollowUp(_ presentation: TerminalPresentation) {
        guard let followUp = pickFollowUp else { return }
        switch followUp.next(selection: presentation.selection, blocks: presentation.blocks) {
        case .send(let command):
            pickFollowUp = nil
            runCommand(command)
        case .drop:
            pickFollowUp = nil
        case .wait:
            break
        }
    }

    // MARK: - Log Body (M1 / M3)

    private var logScrollArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if presentation.showsIntro {
                        TerminalIntroView(
                            itemCountLine: presentation.itemCountLine,
                            palette: palette,
                            onStage: stage,
                            onSubmit: runCommand
                        )
                    }
                    if !presentation.blocks.isEmpty {
                        ForEach(presentation.blocks) { block in
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(Array(block.lines.enumerated()), id: \.offset) { _, line in
                                    TerminalLineView(
                                        line: line,
                                        palette: palette,
                                        welcome: welcomeBlock,
                                        onStage: stage,
                                        onSubmit: runCommand,
                                        onMoreRequested: onMoreRequested,
                                        onMenu: { menuRow = $0 }
                                    )
                                }
                            }
                            .id(block.id)
                        }
                    }
                    if let revising = presentation.revising {
                        TerminalReviseForm(
                            revising: revising,
                            palette: palette,
                            onSubmit: onReviseSubmit,
                            onCancel: onReviseCancel
                        )
                        .id("revise-\(revising.number)")
                    }
                    Color.clear.frame(height: 1).id("terminalBottom")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            // #233 땅굴 두더지. 하늘은 투명해서 위로 올린 출력이 그 뒤로 비친다.
            // 맨 아래까지 내리면 마지막 줄은 땅굴 위에 놓인다(#187 방식 C 모양, 배경으로 가리지 않음).
            .safeAreaInset(edge: .bottom, spacing: 0) {
                TerminalBurrowView(cue: presentation.mole)
            }
            .background(palette.surface)
            .onChange(of: presentation.outputLineCount) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("terminalBottom", anchor: .bottom)
                }
            }
            .onChange(of: presentation.revising) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("terminalBottom", anchor: .bottom)
                }
            }
            .onChange(of: scrollToBottomTrigger) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("terminalBottom", anchor: .bottom)
                }
            }
        }
    }

    private var welcomeBlock: TerminalWelcomeView {
        TerminalWelcomeView(
            itemCountLine: presentation.itemCountLine,
            offersSamples: presentation.offersSamples,
            showShareGuide: $showShareGuide,
            palette: palette,
            onSamplesRequest: onSamplesRequest
        )
    }

    /// 명령을 입력줄에 올리고 입력줄에 초점을 준다(실행은 하지 않음).
    private func stage(_ command: String) {
        onInputChange(command)
        isInputFocused = true
    }
}
