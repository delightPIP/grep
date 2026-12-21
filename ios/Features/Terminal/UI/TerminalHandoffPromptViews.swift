import SwiftUI

// 넘기기가 바로 끝나지 않은 경우의 블록: 복사 실패, 5건 초과 확인.

struct TerminalHandoffFailedView: View {
    let reasonLabel: String
    let preview: String?
    let isClipboardDenied: Bool
    let palette: TerminalPalette
    let onSubmit: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TerminalStatusRow(tone: .error, boldPrefix: nil, text: "복사 안 됨: \(reasonLabel)  선택은 남겨 둠", palette: palette)
            if isClipboardDenied, let preview {
                Text(preview)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.ink)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(palette.line, lineWidth: 1)
                    )
            }
            HStack(spacing: 0) {
                Text(isClipboardDenied ? "→ 직접 복사: 길게 눌러 복사 · 다시: " : "→ ")
                    .foregroundStyle(palette.inkMuted)
                Button {
                    onSubmit("넘기기")
                } label: {
                    Text("넘기기")
                        .bold()
                        .underline()
                        .foregroundStyle(palette.command)
                }
                .buttonStyle(.plain)
            }
            .font(.system(size: 14, design: .monospaced))
            .frame(minHeight: 36, alignment: .leading)
        }
    }
}

struct TerminalHandoffConfirmView: View {
    let total: Int
    let instantLimit: Int
    let choices: [TerminalChoiceItem]
    let palette: TerminalPalette
    let onSubmit: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TerminalStatusRow(tone: .warn, boldPrefix: nil, text: "\(total)건: 바로 복사 안 함 (\(instantLimit)건 초과)", palette: palette)
            // COM-008 둘째 줄. 버튼에는 낱말만 단다(MOB-002 값, U14-B-13).
            Text("→ " + choices.map { "\($0.command): \($0.label)" }.joined(separator: " · "))
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(choices) { choice in
                    Button {
                        onSubmit(choice.input)
                    } label: {
                        Text(choice.command)
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.command)
                            .padding(.horizontal, 12)
                            .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.surfaceRaised)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(palette.line, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("handoffChoice_\(choice.command)")
                }
            }
        }
    }
}
