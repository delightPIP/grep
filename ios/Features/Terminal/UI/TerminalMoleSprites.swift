import SwiftUI

// 땅굴 두더지 그림(#233, 디자인 시스템 9절). 웹 `web/ui/burrow.tsx`의 `MOLE_PALETTE`·`FRAMES`·`SPRITES`와 같다.
// 두더지 색은 테마와 상관없이 같다.

enum TerminalMoleSprites {
    static let palette: [Character: Color] = [
        "M": rgb(0x4a, 0x44, 0x60), "R": rgb(0x6a, 0x42, 0x28), "h": rgb(0xf5, 0xc9, 0xa3),
        "m": rgb(0x6c, 0x65, 0x85), "o": rgb(0x16, 0x12, 0x0f), "q": rgb(0x99, 0xa2, 0xad),
        "r": rgb(0x8a, 0x5a, 0x3a), "s": rgb(0xf2, 0xa0, 0xa8), "w": rgb(0xfb, 0xfb, 0xf8),
        "y": rgb(0xf2, 0xc8, 0x6b),
    ]

    static let soil = rgb(0x8a, 0x5a, 0x3a)
    static let soilDark = rgb(0x6a, 0x42, 0x28)

    /// 땅 위로 나온 두더지(16x16).
    static func frame(_ frame: TerminalBurrowScene.Frame) -> [String] {
        switch frame {
        case .up: up
        case .blink: blink
        case .catch: catchFrame
        case .hold: hold
        case .give: give
        }
    }

    static func mark(_ mark: TerminalBurrowScene.Mark) -> [String] {
        switch mark {
        case .bang: [".ooo.", ".oyo.", ".oyo.", ".oyo.", ".ooo.", ".oyo.", ".ooo."]
        case .ask: [".ooo.", "oyyyo", "o.oyo", "..oyo", ".oyo.", ".ooo.", ".oyo.", ".ooo."]
        }
    }

    static let mound = ["......rrrr......", "....rrRrrrrr....", "..rrrrrrrRrrrr..", ".rRrrrrrrrrrrRr."]
    static let doc = ["oooo", "owwo", "oqqo", "owwo", "oooo"]

    private static let up = [
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.",
        ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    ]
    private static let blink = [
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...ommmmmmmmo...", "..omoomssmoomo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.",
        ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    ]
    private static let catchFrame = [
        "................", "................", "................", ".oo..........oo.", "ohho.oooooo.ohho", "ohhoommmmmmoohho",
        ".ohommmmmmmmoho.", "..ohmommmmomho..", "..ommomssmommo..", "..ommmssssmmmo..", "..ommmmmmmmmmo..", "..ommmmMMmmmmo..",
        "..ommmMMMMmmmo..", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    ]
    private static let hold = [
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..", "..ohhmowwomhho..", ".ohhhmoqqomhhho.",
        ".ommmmowwommmmo.", "..ommmoooommmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    ]
    private static let give = [
        "................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmomoooo", "..ommmssssmmowwo", "..ohhmmmmmmhoqqo", ".ohhhmmMMmmhowwo",
        ".ommmmMMMMmmoooo", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
    ]

    private static func rgb(_ red: Int, _ green: Int, _ blue: Int) -> Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}

/// 글자 그림 한 장을 칸마다 같은 크기의 사각형으로 그린다. `.`은 빈칸.
struct TerminalPixels: View {
    let rows: [String]
    let px: CGFloat

    var body: some View {
        let width = CGFloat(rows.first?.count ?? 0) * px
        Canvas { context, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let color = TerminalMoleSprites.palette[ch] else { continue }
                    let rect = CGRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: px, height: px)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .frame(width: width, height: CGFloat(rows.count) * px)
        .accessibilityHidden(true)
    }
}
