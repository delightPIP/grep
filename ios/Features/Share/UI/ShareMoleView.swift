import SwiftUI

/// 종이를 든 두더지(시안 MShareSheet `mascot: save`). 그림은 `TerminalMoleSprites.hold`와 같다.
/// 공유 확장은 터미널 모듈을 가져오지 않으므로 여기 따로 둔다. 두더지 색은 테마와 상관없이 같다.
struct ShareMoleView: View {
    let size: CGFloat

    private static let rows = [
        "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..",
        "..ohhmowwomhho..", ".ohhhmoqqomhhho.", ".ommmmowwommmmo.", "..ommmoooommmo..",
        "..ommmmmmmmmmo..", ".rrooooooooooor.", "rrrRrrrrrrRrrrrr", ".rrrrrRrrrrrrrr.",
    ]

    private static let palette: [Character: Color] = [
        "M": rgb(0x4a, 0x44, 0x60), "R": rgb(0x6a, 0x42, 0x28), "h": rgb(0xf5, 0xc9, 0xa3),
        "m": rgb(0x6c, 0x65, 0x85), "o": rgb(0x16, 0x12, 0x0f), "q": rgb(0x99, 0xa2, 0xad),
        "r": rgb(0x8a, 0x5a, 0x3a), "s": rgb(0xf2, 0xa0, 0xa8), "w": rgb(0xfb, 0xfb, 0xf8),
    ]

    var body: some View {
        Canvas { context, canvasSize in
            let cell = canvasSize.width / 16
            for (y, row) in Self.rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let color = Self.palette[ch] else { continue }
                    let rect = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static func rgb(_ red: Int, _ green: Int, _ blue: Int) -> Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}
