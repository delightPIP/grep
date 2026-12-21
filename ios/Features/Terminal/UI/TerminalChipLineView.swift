import SwiftUI

// MARK: - Chip Line (#202, MOB-002)

/// `→ [최근] 또는 [찾기 _]` 같은 칩 줄. 칩을 누르면 인자가 다 찬 명령은 바로 실행, 아니면 입력줄에 찍는다(MOB-002 규칙 2).
struct TerminalChipLineView: View {
    let prefix: String
    let chips: [TerminalChip]
    let separator: String
    let suffix: String
    let tone: TerminalLineTone?
    let palette: TerminalPalette
    let onStage: (String) -> Void
    let onSubmit: (String) -> Void

    var body: some View {
        TerminalFlowLayout { content }
            .font(.system(size: 14, design: .monospaced))
    }

    @ViewBuilder
    private var content: some View {
        if let tone {
            let style = palette.toneStyle(tone)
            Text(style.symbol + " ")
                .bold()
                .foregroundStyle(style.color)
                .accessibilityHidden(true)
        }
        if !prefix.isEmpty {
            Text(prefix)
                .foregroundStyle(palette.inkMuted)
        }
        ForEach(Array(chips.enumerated()), id: \.offset) { index, chip in
            if index > 0 {
                Text(separator)
                    .foregroundStyle(palette.inkMuted)
            }
            TerminalChipButton(chip: chip, palette: palette, onStage: onStage, onSubmit: onSubmit)
        }
        if !suffix.isEmpty {
            Text(suffix)
                .foregroundStyle(palette.ink)
        }
    }
}

/// 명령 칩 하나. 칩 줄과 자세히 보기 동작 줄이 같이 쓴다.
struct TerminalChipButton: View {
    let chip: TerminalChip
    let palette: TerminalPalette
    let onStage: (String) -> Void
    let onSubmit: (String) -> Void

    var body: some View {
        Button {
            if chip.submitsImmediately {
                onSubmit(chip.command)
            } else {
                onStage(chip.command)
            }
        } label: {
            Text(chip.label)
                .bold()
                .underline()
                .foregroundStyle(palette.command)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chip.label.replacingOccurrences(of: "_", with: "").trimmingCharacters(in: .whitespaces))
        .accessibilityHint(chip.submitsImmediately ? "바로 실행" : "입력줄에 넣기")
    }
}

#Preview("칩 줄") {
    VStack(alignment: .leading) {
        TerminalChipLineView(
            prefix: "→ ",
            chips: [TerminalChip(label: "묶음 보기 결제", command: "묶음 보기 결제"), TerminalChip(label: "묶음 _", command: "묶음 ")],
            separator: " 또는 ",
            suffix: "",
            tone: nil,
            palette: .system,
            onStage: { _ in },
            onSubmit: { _ in }
        )
        TerminalChipLineView(
            prefix: "묶음 없음 ",
            chips: [TerminalChip(label: "묶음 _", command: "묶음 ")],
            separator: " 또는 ",
            suffix: " 으로 만들기",
            tone: .warn,
            palette: .system,
            onStage: { _ in },
            onSubmit: { _ in }
        )
    }
    .padding()
    .background(TerminalPalette.system.bg)
}
