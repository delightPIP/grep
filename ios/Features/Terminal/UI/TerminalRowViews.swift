import SwiftUI

// 로그 줄 공용 행: 프롬프트 줄, 상태 줄(✓ · ! ✗).

struct TerminalPromptRow: View {
    let command: String
    let failed: Bool
    let palette: TerminalPalette

    var body: some View {
        let parts = splitFirstWord(command)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("그렙 ~ $")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(failed ? palette.danger : palette.prompt)
            (
                Text(parts.verb)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.command)
                + Text(parts.rest)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(palette.ink)
            )
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func splitFirstWord(_ command: String) -> (verb: String, rest: String) {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard let spaceIndex = trimmed.firstIndex(where: \.isWhitespace) else {
            return (trimmed, "")
        }
        return (String(trimmed[..<spaceIndex]), String(trimmed[spaceIndex...]))
    }
}

struct TerminalStatusRow: View {
    let tone: TerminalLineTone
    let boldPrefix: String?
    let text: String
    let palette: TerminalPalette

    var body: some View {
        let style = palette.toneStyle(tone)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(style.symbol)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(style.color)
                .frame(width: 14, alignment: .leading)
                .accessibilityHidden(true)
            Group {
                if let boldPrefix {
                    Text(boldPrefix).bold().foregroundStyle(style.boldColor) + Text(text)
                } else {
                    Text(text)
                }
            }
            .font(.system(size: 14, design: .monospaced))
            .foregroundStyle(palette.ink)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension TerminalPalette {
    /// 상태 기호와 색(✓ · ! ✗). 상태 줄과 칩 줄이 같이 쓴다.
    func toneStyle(_ tone: TerminalLineTone) -> (symbol: String, color: Color, boldColor: Color) {
        switch tone {
        case .ok: ("✓", prompt, ink)
        case .info: ("·", command, ink)
        case .warn: ("!", notice, notice)
        case .error: ("✗", danger, danger)
        }
    }
}

/// 명령 힌트 줄. `→ 다시: 담기 …`, `→ 넘기기` 같은 모양.
/// 인자가 다 찬 명령은 바로 실행하고, 모자란 명령은 입력줄에 올린다(MOB-002 규칙 2, U10-B-04).
struct TerminalCommandHintRow: View {
    let prefix: String
    let command: String
    let suffix: String
    let palette: TerminalPalette
    let onStage: (String) -> Void
    let onSubmit: (String) -> Void

    private var submitsImmediately: Bool {
        TerminalChip(label: command, command: command).submitsImmediately
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if !prefix.isEmpty {
                Text(prefix)
                    .foregroundStyle(palette.inkMuted)
            }
            Button {
                if submitsImmediately {
                    onSubmit(command)
                } else {
                    onStage(command)
                }
            } label: {
                Text(command)
                    .bold()
                    .underline()
                    .foregroundStyle(palette.command)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(submitsImmediately ? "바로 실행" : "입력줄에 넣기")
            if !suffix.isEmpty {
                Text(suffix)
                    .foregroundStyle(palette.ink)
            }
        }
        .font(.system(size: 14, design: .monospaced))
        .frame(minHeight: 32, alignment: .leading)
    }
}
