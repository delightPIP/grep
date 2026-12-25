import SwiftUI

// 공유 시트 화면(#216, 시안 M4 MShareSheet·IosShareStates I1). 묻는 것 없이 결과만 보인다.
// iOS 26은 공유 확장을 늘 전체 높이 시스템 시트로 띄우므로 그 시트를 카드로 쓰고, 색은 시스템을 따른다.
// 저절로 닫히는 상태는 2초 뒤 닫고, 시트에 손대면 멈춘다.

public struct ShareSheetView: View {
    private static let autoCloseDelay: Duration = .seconds(2)
    private static let autoCloseSeconds: TimeInterval = 2
    private static let mascotSize: CGFloat = 48

    private let state: ShareSheetState
    private let hasUnreadable: Bool
    private let onClose: () -> Void
    @State private var isTouched = false
    @State private var autoCloseStart = Date()

    /// - Parameter hasUnreadable: 첨부 일부를 읽지 못해 빼고 저장했는지(MOB-003 규칙 10).
    public init(state: ShareSheetState, hasUnreadable: Bool = false, onClose: @escaping () -> Void) {
        self.state = state
        self.hasUnreadable = hasUnreadable
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            resultBox
            if state.autoCloses, !isTouched {
                countdown
            }
            if let footer = state.footer, !isTouched || !state.autoCloses {
                Text(footer)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            closeButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { isTouched = true })
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in isTouched = true })
        .task(id: state) {
            guard state.autoCloses else { return }
            autoCloseStart = Date()
            try? await Task.sleep(for: Self.autoCloseDelay)
            guard !Task.isCancelled, !isTouched else { return }
            onClose()
        }
    }

    /// 두더지 + "그렙에 저장" + 묻는 것 없음.
    private var header: some View {
        HStack(spacing: 12) {
            ShareMoleView(size: Self.mascotSize)
            VStack(alignment: .leading, spacing: 2) {
                (Text("그렙").foregroundStyle(SharePalette.prompt) + Text("에 저장").foregroundStyle(.primary))
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .accessibilityAddTraits(.isHeader)
                Text("공유 시트에서 · 묻는 것 없음")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 결과 줄을 담는 테두리 상자.
    private var resultBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((state.symbol.map { "\($0) " } ?? "") + state.headline)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(headlineColor)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("shareHeadline")

            ForEach(state.lines(hasUnreadable: hasUnreadable), id: \.self) { line in
                Text(line)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if state == .saving {
                ProgressView().tint(SharePalette.prompt)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quinary, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
    }

    /// 저절로 닫힐 때까지 남은 시간. 시트에 손대면 사라진다.
    private var countdown: some View {
        ProgressView(
            timerInterval: autoCloseStart...autoCloseStart.addingTimeInterval(Self.autoCloseSeconds),
            countsDown: true,
            label: { EmptyView() },
            currentValueLabel: { EmptyView() }
        )
        .tint(SharePalette.prompt)
        .accessibilityHidden(true)
    }

    /// 엄지가 닿는 아래쪽. 시안처럼 초록으로 채운다. 앱을 열 수 없어 `그렙에서 보기`는 두지 않는다(MOB-003).
    private var closeButton: some View {
        Button(action: onClose) {
            Text("닫기")
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(SharePalette.prompt, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("shareClose")
    }

    private var headlineColor: Color {
        if state.isFailure { return SharePalette.danger }
        switch state {
        case .alreadySaved, .inTrash, .queued: return SharePalette.notice
        default: return SharePalette.prompt
        }
    }
}

/// 상태 색. 시스템 색이라 밝은·어두운 시트 모두에서 읽힌다.
enum SharePalette {
    static let prompt = Color.green
    static let notice = Color.orange
    static let danger = Color.red
}

#Preview {
    ShareSheetView(state: .saved(number: 131), onClose: {})
}
