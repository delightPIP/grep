import SwiftUI

// MARK: - Terminal Head (COM-009 규칙 5, 시안 web-07)

/// 출력 맨 위 터미널 머리. 첫 화면과 같은 두더지 머리(`TerminalHeadBanner`) 아래에 `· 자료 N건`과 `· 명령 전체: 도움말`을 둔다.
/// 웹 `TerminalIntro`(`web/features/terminal/lines/guide.tsx`)의 자리다. 0건 첫 화면일 때는 `TerminalWelcomeView`가 대신한다.
struct TerminalIntroView: View {
    /// `자료 N건`. 건수를 아직 받지 못했으면 nil이고 그 줄을 뺀다.
    let itemCountLine: String?
    let palette: TerminalPalette
    let onStage: (String) -> Void
    let onSubmit: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TerminalHeadBanner(palette: palette)

            VStack(alignment: .leading, spacing: 2) {
                if let itemCountLine {
                    TerminalStatusRow(tone: .info, boldPrefix: nil, text: itemCountLine, palette: palette)
                }
                TerminalChipLineView(
                    prefix: "명령 전체: ",
                    chips: [TerminalChip(label: "도움말", command: "도움말")],
                    separator: " 또는 ",
                    suffix: "",
                    tone: .info,
                    palette: palette,
                    onStage: onStage,
                    onSubmit: onSubmit
                )
            }
        }
        .accessibilityIdentifier("terminalIntro")
    }
}
