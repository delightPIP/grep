import SwiftUI

// MARK: - Item Detail (#202, ARC-011 규칙 6)

/// `열기 <번호>` 자세히 보기. 제목 → 이름표 줄 → 본문(접힘) → 원본 열기 → 다음 명령 칩 차례로 그린다.
/// 문구는 매퍼가 채우고, 여기서는 ARC-011 버튼 낱말(`펼치기`·`접기`·`원본 열기`)만 둔다.
struct TerminalItemDetailView: View {
    let detail: TerminalItemDetailPresentation
    let palette: TerminalPalette
    let onStage: (String) -> Void
    /// 없으면(보관함에서 연 화면) 인자가 다 찬 명령도 입력줄에 찍기만 한다(ARC-011 규칙 10).
    let onSubmit: ((String) -> Void)?

    @State private var isBodyExpanded: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            ForEach(Array(detail.rows.enumerated()), id: \.offset) { _, row in
                TerminalDetailRowView(row: row, palette: palette, onStage: onStage, onSubmit: onSubmit)
            }
            bodySection
            if let preview = detail.preview {
                TerminalOriginalPreviewView(preview: preview, title: detail.title, palette: palette)
            }
            if let url = terminalWebURL(detail.originalUrl) {
                Link(destination: url) {
                    Text("원본 열기").bold().underline()
                }
                .foregroundStyle(palette.command)
                .frame(minHeight: 44)
            }
            if !detail.actions.isEmpty {
                TerminalChipLineView(
                    prefix: "→ ",
                    chips: detail.actions,
                    separator: " 또는 ",
                    suffix: "",
                    tone: nil,
                    palette: palette,
                    onStage: onStage,
                    onSubmit: onSubmit
                )
            }
        }
        .font(.system(size: 14, design: .monospaced))
        .padding(.vertical, 4)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(detail.isPicked ? "▸\(detail.number)" : "\(detail.number)")
                .bold()
                .foregroundStyle(detail.isPicked ? palette.command : palette.inkMuted)
            Text(detail.title)
                .bold()
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.isPicked ? "선택됨 \(detail.number) \(detail.title)" : "\(detail.number) \(detail.title)")
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var bodySection: some View {
        if let bodyHead = detail.bodyHead, let text = detail.body {
            let expanded = isBodyExpanded ?? detail.bodyExpandedInitially
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(bodyHead)
                    .foregroundStyle(palette.inkMuted)
                Button(expanded ? "접기" : "펼치기") {
                    isBodyExpanded = !expanded
                }
                .bold()
                .foregroundStyle(palette.command)
                .buttonStyle(.plain)
                .frame(minHeight: 44)
            }
            if expanded {
                Text(text)
                    .foregroundStyle(palette.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if let reason = detail.noBodyReason {
            Text("· 본문 없음: \(reason)")
                .foregroundStyle(palette.inkMuted)
        }
    }
}

/// 이름표 칸과 값 칸 한 줄. 값 대신 칩(태그 → `찾기 #<태그>`)이나 링크를 둔다.
private struct TerminalDetailRowView: View {
    let row: TerminalDetailRow
    let palette: TerminalPalette
    let onStage: (String) -> Void
    let onSubmit: ((String) -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(row.label)
                .foregroundStyle(palette.inkMuted)
                .frame(minWidth: 72, alignment: .leading)
            if !row.chips.isEmpty {
                TerminalFlowLayout(spacing: 8) {
                    ForEach(Array(row.chips.enumerated()), id: \.offset) { _, chip in
                        TerminalChipButton(chip: chip, palette: palette, onStage: onStage, onSubmit: onSubmit)
                    }
                }
                .accessibilityElement(children: .contain)
            } else if let url = terminalWebURL(row.linkUrl) {
                Link(destination: url) {
                    Text(row.value).underline()
                }
                .foregroundStyle(palette.command)
                .frame(minHeight: 44)
            } else {
                Text(row.value)
                    .foregroundStyle(row.isWarning ? palette.notice : (row.isMuted ? palette.inkMuted : palette.ink))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: row.chips.isEmpty && row.linkUrl == nil ? .combine : .contain)
    }
}

#Preview("자세히 보기") {
    ScrollView {
        TerminalItemDetailView(
            detail: TerminalItemDetailPresentation(
                number: 131,
                title: "결제위젯 연동 가이드",
                isPicked: true,
                rows: [
                    TerminalDetailRow(label: "출처", value: "tosspayments.com", linkUrl: "https://docs.tosspayments.com"),
                    TerminalDetailRow(label: "저장", value: "2026-11-26 14:03"),
                    TerminalDetailRow(label: "AI 요약", value: "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리"),
                    TerminalDetailRow(
                        label: "태그 (AI 추정)",
                        value: "",
                        chips: [TerminalChip(label: "#결제", command: "찾기 #결제"), TerminalChip(label: "#sdk", command: "찾기 #sdk")]
                    ),
                    TerminalDetailRow(label: "묶음", value: "없음", isMuted: true),
                ],
                bodyHead: "본문 3,420자",
                body: "결제위젯은 클라이언트 키로 초기화한 뒤 렌더링한다.",
                bodyExpandedInitially: false,
                noBodyReason: nil,
                originalUrl: "https://docs.tosspayments.com",
                actions: [
                    TerminalChip(label: "고르기 131", command: "고르기 131"),
                    TerminalChip(label: "묶음 _", command: "묶음 "),
                    TerminalChip(label: "고치기 131", command: "고치기 131"),
                ]
            ),
            palette: .system,
            onStage: { _ in },
            onSubmit: { _ in }
        )
        .padding()
    }
    .background(TerminalPalette.system.bg)
}
