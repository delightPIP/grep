import SwiftUI

/// 보관함 탭에서 연 자세히 보기 새 화면(#273, ARC-011 규칙 8·14). 내용은 터미널의 `열기` 결과와 같다.
/// 동작(고르기·묶음·태그 등)은 `onCommand`로 넘겨 터미널에서 같은 명령으로 실행한다(규칙 10).
public struct TerminalItemDetailScreen: View {
    private let content: TerminalItemDetailContent
    private let onCommand: (String) -> Void
    private let onClose: () -> Void
    private let palette = TerminalPalette.system

    public init(content: TerminalItemDetailContent, onCommand: @escaping (String) -> Void, onClose: @escaping () -> Void) {
        self.content = content
        self.onCommand = onCommand
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onClose) {
                Text("닫기")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.command)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("archiveDetailClose")
            .padding(.horizontal, 16)

            ScrollView {
                Group {
                    switch content {
                    case .detail(let detail):
                        TerminalItemDetailView(detail: detail, palette: palette, onStage: onCommand, onSubmit: onCommand)
                    case .failed(let lines):
                        failureLines(lines)
                    case .loading:
                        ProgressView().tint(palette.prompt)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.top, 8)
        .background(palette.bg.ignoresSafeArea())
        .accessibilityIdentifier("archiveDetailScreen")
    }

    /// `열기` 실패 줄(U12-A-02). 상태 줄과 `→ 다시` 줄뿐이다. `다시`도 다른 동작처럼 터미널에서 실행한다(규칙 10).
    private func failureLines(_ lines: [TerminalOutputBlockLine]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                switch line {
                case .status(let tone, let boldPrefix, let body):
                    TerminalStatusRow(tone: tone, boldPrefix: boldPrefix, text: body, palette: palette)
                case .commandHint(let prefix, let command, let suffix):
                    TerminalCommandHintRow(
                        prefix: prefix, command: command, suffix: suffix, palette: palette, onStage: onCommand, onSubmit: onCommand
                    )
                default:
                    EmptyView()
                }
            }
        }
        .accessibilityIdentifier("archiveDetailFailure")
    }
}
