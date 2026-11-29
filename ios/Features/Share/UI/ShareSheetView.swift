import SwiftUI

// 공유 시트 화면(#216, 시안 MShareSheet·IosShareStates I1). 묻는 것 없이 결과만 보인다.
// 저절로 닫히는 상태는 2초 뒤 닫고, 시트에 손대면 멈춘다.

public struct ShareSheetView: View {
    private static let autoCloseDelay: Duration = .seconds(2)

    private let state: ShareSheetState
    private let onClose: () -> Void
    @State private var isTouched = false

    public init(state: ShareSheetState, onClose: @escaping () -> Void) {
        self.state = state
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("공유 시트에서 · 묻는 것 없음")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(SharePalette.inkMuted)

            Text((state.symbol.map { "\($0) " } ?? "") + state.headline)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(headlineColor)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("shareHeadline")

            ForEach(state.lines, id: \.self) { line in
                Text(line)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(SharePalette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if state == .saving {
                ProgressView().tint(SharePalette.prompt)
            }

            if let footer = state.footer, !isTouched || !state.autoCloses {
                Text(footer)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(SharePalette.inkMuted)
            }

            Button(action: onClose) {
                Text("닫기")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(SharePalette.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(SharePalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 8))
            }
            .accessibilityIdentifier("shareClose")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SharePalette.surface, in: RoundedRectangle(cornerRadius: 14))
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { isTouched = true })
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in isTouched = true })
        .task(id: state) {
            guard state.autoCloses else { return }
            try? await Task.sleep(for: Self.autoCloseDelay)
            guard !Task.isCancelled, !isTouched else { return }
            onClose()
        }
    }

    private var headlineColor: Color {
        if state.isFailure { return SharePalette.danger }
        switch state {
        case .alreadySaved, .inTrash, .queued: return SharePalette.notice
        default: return SharePalette.prompt
        }
    }
}

/// 터미널과 같은 어두운 색(TerminalPalette.dark). 확장은 터미널 모듈을 가져오지 않는다.
enum SharePalette {
    static let surface = Color(red: 0x14 / 255, green: 0x17 / 255, blue: 0x1c / 255)
    static let surfaceRaised = Color(red: 0x1c / 255, green: 0x20 / 255, blue: 0x27 / 255)
    static let ink = Color(red: 0xe7 / 255, green: 0xe9 / 255, blue: 0xec / 255)
    static let inkMuted = Color(red: 0x99 / 255, green: 0xa2 / 255, blue: 0xad / 255)
    static let prompt = Color(red: 0x7f / 255, green: 0xe0 / 255, blue: 0xa3 / 255)
    static let notice = Color(red: 0xf2 / 255, green: 0xc8 / 255, blue: 0x6b / 255)
    static let danger = Color(red: 0xff / 255, green: 0x8f / 255, blue: 0x86 / 255)
}

#Preview {
    ShareSheetView(state: .saved(title: "고양이 키우는 법", source: "example.com"), onClose: {})
        .background(Color.black)
}
