import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// 로그인 후 화면(탭바·보관함·설정) 공용 다크 터미널 팔레트.
struct LoggedInPalette {
    let bg: Color
    let surface: Color
    let surfaceRaised: Color
    let line: Color
    let ink: Color
    let inkMuted: Color
    let prompt: Color
    let command: Color
    let notice: Color
    let danger: Color
    let select: Color

    /// 기기의 밝은·어두운 모드를 따른다(COM-012, U16-B-05).
    static let system = LoggedInPalette(
        bg: adaptive(light: 0xe9ebe6, dark: 0x0b0d10),
        surface: adaptive(light: 0xfbfbf8, dark: 0x14171c),
        surfaceRaised: adaptive(light: 0xf0f1ec, dark: 0x1c2027),
        line: adaptive(light: 0xd6d9d1, dark: 0x2e343d),
        ink: adaptive(light: 0x1b1e23, dark: 0xe7e9ec),
        inkMuted: adaptive(light: 0x5b636c, dark: 0x99a2ad),
        prompt: adaptive(light: 0x13723f, dark: 0x7fe0a3),
        command: adaptive(light: 0x0a5c9e, dark: 0x86c8ff),
        notice: adaptive(light: 0x835600, dark: 0xf2c86b),
        danger: adaptive(light: 0xb0281f, dark: 0xff8f86),
        select: adaptive(light: 0xd4e5f4, dark: 0x1f3a52)
    )
}

/// 기기의 밝은·어두운 모드를 따라 바뀌는 색(COM-012 규칙 2, U16-B-05). 값은 웹 `styles/tokens.css`와 같다.
private func adaptive(light: UInt32, dark: UInt32) -> Color {
    #if canImport(UIKit)
    Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light) })
    #else
    Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(rgb: dark) : NSColor(rgb: light) })
    #endif
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xff) / 255, green: CGFloat((rgb >> 8) & 0xff) / 255, blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }
}
#else
private extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xff) / 255, green: CGFloat((rgb >> 8) & 0xff) / 255, blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }
}
#endif
