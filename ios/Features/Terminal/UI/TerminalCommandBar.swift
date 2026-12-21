import SwiftUI

// MARK: - Command Bar (MCommandBar.dc.html / MobileKeys.dc.html)

struct TerminalCommandBar: View {
    let input: String
    @Binding var showAllKeys: Bool
    var isInputFocused: FocusState<Bool>.Binding
    let palette: TerminalPalette
    let onInputChange: (String) -> Void

    /// 키보드 위에서 격자가 차지하는 최대 높이(4줄 남짓). 넘치면 격자 안에서 스크롤한다.
    private static let gridMaxHeight: CGFloat = 232
    /// 입력줄에 친 것을 실행한다.
    let onSubmit: (String) -> Void
    /// 명령 키를 눌러 실행한다. 치던 글은 지우지 않는다(U16-A-12).
    let onRun: (String) -> Void
    let onPaste: (String) -> Void

    var body: some View {
        VStack(spacing: 8) {
            if showAllKeys {
                expandedCommandGrid
            } else {
                compactCommandRow
            }
            inputRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(palette.surfaceRaised)
        .overlay(alignment: .top) {
            Rectangle().fill(palette.line).frame(height: 1)
        }
    }

    private var compactCommandRow: some View {
        HStack(spacing: 8) {
            ForEach(TerminalCommandKeys.compact) { key in
                commandKey(key.label) { run(key) }
            }
            commandKey("더보기") {
                showAllKeys.toggle()
            }
        }
    }

    private var expandedCommandGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("명령 전체")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                Text("입력창을 누르거나 더보기 · _ 는 이어 치기")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Button {
                    showAllKeys = false
                } label: {
                    Text("닫기")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.command)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
            // 18칸은 키보드 위에서 다 들어가지 않아 격자만 스크롤한다.
            ScrollView {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(TerminalCommandKeys.grid) { key in
                        expandedKey(key.label, desc: key.desc) {
                            showAllKeys = false
                            run(key)
                        }
                    }
                }
            }
            .frame(maxHeight: Self.gridMaxHeight)
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// 인자 없는 명령은 바로 실행, `_` 명령은 입력줄에 넣고 커서를 둔다(PRD US-7).
    private func run(_ key: TerminalCommandKey) {
        if key.submitsImmediately {
            onRun(key.command)
        } else {
            onInputChange(key.command)
            isInputFocused.wrappedValue = true
        }
    }

    private func commandKey(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.command)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(palette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func expandedKey(_ label: String, desc: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.command)
                Text(desc)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(palette.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var inputRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Text("그렙 ~ $")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.prompt)
                TextField(
                    "",
                    text: Binding(
                        get: { input },
                        set: { newValue in
                            let wasEmpty = input.isEmpty
                            if wasEmpty, looksLikePastedURL(newValue) {
                                onPaste(newValue)
                            } else {
                                onInputChange(newValue)
                            }
                        }
                    ),
                    prompt: Text("명령 입력 또는 링크 붙여 넣기").foregroundStyle(palette.inkMuted)
                )
                .font(.system(size: 16, design: .monospaced))
                .foregroundStyle(palette.ink)
                .tint(palette.prompt)
                .plainTextInput()
                .submitLabel(.send)
                .focused(isInputFocused)
                .onSubmit {
                    submitCurrentInput()
                }
                .accessibilityIdentifier("terminalInputField")
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .focusesInputOnTap { isInputFocused.wrappedValue = true }
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isInputFocused.wrappedValue ? palette.command : palette.line,
                        lineWidth: isInputFocused.wrappedValue ? 2 : 1
                    )
            )

            Button(action: submitCurrentInput) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(palette.surface)
                    .frame(width: 44, height: 44)
                    .background(palette.prompt)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("실행")
            .accessibilityIdentifier("terminalRunButton")
        }
    }

    private func submitCurrentInput() {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onSubmit(input)
    }

    private func looksLikePastedURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 10 && (trimmed.hasPrefix("https://") || trimmed.hasPrefix("http://"))
    }
}

/// 명령 버튼 한 칸. `command`가 빈칸으로 끝나면 입력줄에 찍기만 한다.
struct TerminalCommandKey: Identifiable, Equatable, Sendable {
    var id: String { label }
    let label: String
    let desc: String
    let command: String

    var submitsImmediately: Bool { !command.hasSuffix(" ") }
}

/// 시안 M1(아래쪽 명령 버튼)·M2(명령 격자) 칸. `더보기`는 격자를 여는 화면 버튼이라 여기 두지 않는다.
enum TerminalCommandKeys {
    static let compact = [recent, seek, pick]

    /// 명령 전체(commands 2절 차례, Android 격자와 같은 18칸). 휴대폰은 넘기기가 공유가 기본이라 설명을 `공유 · 복사`로 둔다.
    static let grid = [
        TerminalCommandKey(label: "담기 _", desc: "자료 저장", command: "담기 "),
        recent,
        seek,
        TerminalCommandKey(label: "열기 _", desc: "자료 자세히 보기", command: "열기 "),
        TerminalCommandKey(label: "찾아두기 _", desc: "검색어 저장", command: "찾아두기 "),
        pick,
        TerminalCommandKey(label: "넘기기", desc: "공유 · 복사", command: "넘기기"),
        TerminalCommandKey(label: "묶음 _", desc: "선택에 이름 붙이기", command: "묶음 "),
        TerminalCommandKey(label: "고치기 _", desc: "제목·요약 수정", command: "고치기 "),
        TerminalCommandKey(label: "버리기 _", desc: "삭제", command: "버리기 "),
        TerminalCommandKey(label: "되살리기 _", desc: "휴지통에서 돌리기", command: "되살리기 "),
        TerminalCommandKey(label: "휴지통", desc: "휴지통 목록", command: "휴지통"),
        TerminalCommandKey(label: "휴지통 비우기", desc: "휴지통 영구 삭제", command: "휴지통 비우기"),
        TerminalCommandKey(label: "가져오기", desc: "북마크 파일 가져오기", command: "가져오기"),
        TerminalCommandKey(label: "연결", desc: "AI 도구 연결", command: "연결"),
        TerminalCommandKey(label: "로그아웃", desc: "로그아웃", command: "로그아웃"),
        TerminalCommandKey(label: "도움말", desc: "명령 목록", command: "도움말"),
        TerminalCommandKey(label: "설명 _", desc: "명령 설명", command: "설명 "),
    ]

    private static let recent = TerminalCommandKey(label: "최근", desc: "최근 자료 목록", command: "최근")
    private static let seek = TerminalCommandKey(label: "찾기 _", desc: "검색", command: "찾기 ")
    private static let pick = TerminalCommandKey(label: "고르기 _", desc: "번호로 선택", command: "고르기 ")
}
