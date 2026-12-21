import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// 순수 뷰(ADR-0015). 값과 콜백만 받아 그린다. 이 타깃(`FeatureLoggedOutUI`)은 SwiftUI에만 의존하고 공유 코어와 RIBs를 모른다.
// 배치는 모바일 시안 M7(로그인 · 탭바 없음), 문구는 docs/policies/account/ACC-001-social-login-required.md "사용자 문구" 원문이다.

public enum LoggedOutNoticeKind: Equatable, Sendable {
    case cancelled
    case failed(reason: String)
    case expired
    case signedOut
    /// 모든 기기에서 로그아웃했다(ACC-002).
    case signedOutEverywhere

    /// 알림 줄의 굵은 글(ACC-001·ACC-002 사용자 문구).
    var headline: String {
        switch self {
        case .cancelled: "로그인 취소됨"
        case .failed: "로그인 실패:"
        case .expired: "로그인 만료"
        case .signedOut: "로그아웃됨"
        case .signedOutEverywhere: "모든 기기 로그아웃됨"
        }
    }
}

public enum LoggedOutProviderChoice: Equatable, Sendable {
    case google
    case github
}

public struct LoggedOutView: View {
    let notice: LoggedOutNoticeKind?
    let isSigningIn: Bool
    let onSignIn: (LoggedOutProviderChoice) -> Void

    public init(
        notice: LoggedOutNoticeKind?,
        isSigningIn: Bool,
        onSignIn: @escaping (LoggedOutProviderChoice) -> Void
    ) {
        self.notice = notice
        self.isSigningIn = isSigningIn
        self.onSignIn = onSignIn
    }

    private let palette = TerminalPalette.system

    public var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(palette.line)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    banner
                    statusLines
                    if isSigningIn {
                        HStack(spacing: 8) {
                            ProgressView()
                                .tint(palette.command)
                            Text("로그인 창 여는 중…")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                        }
                        .accessibilityIdentifier("signingInIndicator")
                    }
                    actionCard
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.bg)
        }
        .background(palette.bg.ignoresSafeArea())
    }

    private var topBar: some View {
        HStack(spacing: 4) {
            Text("그렙")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.prompt)
            Text("— 로그인")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.ink)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(palette.surfaceRaised.ignoresSafeArea(edges: .top))
    }

    private var banner: some View {
        HStack(alignment: .center, spacing: 12) {
            MoleMascotView(size: 48)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("그렙 ~ $")
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.prompt)
                Text("담기 → 찾기 → 넘기기")
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
            }
        }
    }

    @ViewBuilder
    private var statusLines: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let notice {
                noticeLine(notice)
            } else {
                // U16-B-06: `그렙 ~ $`는 배너에만 둔다. 안내 줄은 `로그인 필요`만.
                Text("로그인 필요")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                .accessibilityIdentifier("loggedOutPrompt")
            }
        }
    }

    @ViewBuilder
    private func noticeLine(_ notice: LoggedOutNoticeKind) -> some View {
        let presentation = noticePresentation(for: notice)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(presentation.symbol)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(presentation.color)
                .accessibilityHidden(true)
            presentation.text
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(palette.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("loggedOutNotice")
    }

    private var actionCard: some View {
        HStack(spacing: 10) {
            providerButton(title: "Google로 계속", choice: .google, identifier: "googleSignInButton")
            providerButton(title: "GitHub로 계속", choice: .github, identifier: "githubSignInButton")
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(palette.line, lineWidth: 1)
        )
    }

    private func providerButton(
        title: String,
        choice: LoggedOutProviderChoice,
        identifier: String
    ) -> some View {
        Button {
            onSignIn(choice)
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(isSigningIn ? palette.inkMuted : palette.command)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(palette.surfaceRaised)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(palette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(isSigningIn)
        .accessibilityIdentifier(identifier)
    }

    private func noticePresentation(for notice: LoggedOutNoticeKind) -> (symbol: String, color: Color, text: Text) {
        switch notice {
        case .cancelled:
            return (
                "✗",
                palette.danger,
                Text(notice.headline).bold().foregroundStyle(palette.danger)
            )
        case .failed(let reason):
            return (
                "✗",
                palette.danger,
                Text(notice.headline).bold().foregroundStyle(palette.danger) + Text(" \(reason)")
            )
        case .expired:
            return (
                "!",
                palette.notice,
                Text(notice.headline).bold().foregroundStyle(palette.notice) + Text(" → 다시 로그인")
            )
        case .signedOut, .signedOutEverywhere:
            return (
                "✓",
                palette.prompt,
                Text(notice.headline).bold()
            )
        }
    }
}

/// 그렙 두더지 기본 모습(16x16). 시안 `web/ui/grep.tsx`의 `MOLE_IDLE`, `MOLE_PALETTE`와 동일하다.
private struct MoleMascotView: View {
    let size: CGFloat

    private static let rows = [
        "................", "................", ".....oooooo.....", "....ommmmmmo....",
        "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmssssmmmo..",
        "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.", ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..",
        ".rrommmmmmmmorr.", "rrrRrrrrrrRrrrrr", ".rrrrrRrrrrrrrr.", "................",
    ]

    private static let colors: [Character: Color] = [
        "M": Color(red: 0x4a / 255, green: 0x44 / 255, blue: 0x60 / 255),
        "R": Color(red: 0x6a / 255, green: 0x42 / 255, blue: 0x28 / 255),
        "h": Color(red: 0xf5 / 255, green: 0xc9 / 255, blue: 0xa3 / 255),
        "m": Color(red: 0x6c / 255, green: 0x65 / 255, blue: 0x85 / 255),
        "o": Color(red: 0x16 / 255, green: 0x12 / 255, blue: 0x0f / 255),
        "r": Color(red: 0x8a / 255, green: 0x5a / 255, blue: 0x3a / 255),
        "s": Color(red: 0xf2 / 255, green: 0xa0 / 255, blue: 0xa8 / 255),
    ]

    var body: some View {
        Canvas { context, canvasSize in
            let cell = canvasSize.width / 16
            for (y, row) in Self.rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let color = Self.colors[ch] else { continue }
                    let rect = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

private struct TerminalPalette {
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

    /// 기기의 밝은·어두운 모드를 따른다(COM-012, U16-B-05). 두더지 그림 색은 테마와 상관없다(규칙 6).
    static let system = TerminalPalette(
        bg: adaptive(light: 0xe9ebe6, dark: 0x0b0d10),
        surface: adaptive(light: 0xfbfbf8, dark: 0x14171c),
        surfaceRaised: adaptive(light: 0xf0f1ec, dark: 0x1c2027),
        line: adaptive(light: 0xd6d9d1, dark: 0x2e343d),
        ink: adaptive(light: 0x1b1e23, dark: 0xe7e9ec),
        inkMuted: adaptive(light: 0x5b636c, dark: 0x99a2ad),
        prompt: adaptive(light: 0x13723f, dark: 0x7fe0a3),
        command: adaptive(light: 0x0a5c9e, dark: 0x86c8ff),
        notice: adaptive(light: 0x835600, dark: 0xf2c86b),
        danger: adaptive(light: 0xb0281f, dark: 0xff8f86)
    )
}

#Preview("기본") {
    LoggedOutView(notice: nil, isSigningIn: false, onSignIn: { _ in })
}

#Preview("만료") {
    LoggedOutView(notice: .expired, isSigningIn: false, onSignIn: { _ in })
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
