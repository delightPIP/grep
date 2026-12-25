import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import ItemDomain

// 자세히 보기 줄(ARC-011 규칙 6·7): itemDetail·oneNumberOnly. 차례와 문구는 웹 `lines/detail.tsx`와 같다.
extension TerminalStateMapper {
    static func mapDetailLine(_ line: TerminalViewState.Line, pickedNumbers: Set<Int>) -> [TerminalOutputBlockLine] {
        switch line {
        case .itemDetail(let detail):
            return [.itemDetail(itemDetail(detail, isPicked: pickedNumbers.contains(detail.item.number)))]
        case .oneNumberOnly(let command):
            // `연결`의 번호 하나 예시는 끊기다(U4-B-11, 웹과 같음).
            let example = command == .plug ? "연결 끊기" : TerminalTextFormat.commandLabel(command)
            return [.status(tone: .error, boldPrefix: nil, body: "번호 하나만  예: \(example) 131")]
        default:
            return []
        }
    }

    /// 마지막 `열기 <번호>`가 실패로 끝난 번호와 그 실패 줄(U12-A-02). 다시 열면 답이 올 때까지 뺀다.
    /// 명령은 동시에 돌아 답이 뒤 명령의 블록에 붙을 수 있으므로, 블록이 아니라 번호로 짝을 맞춘다.
    static func openFailures(lines: [TerminalViewState.Line]) -> [Int: [TerminalOutputBlockLine]] {
        var waiting: Set<Int> = []
        var failures: [Int: [TerminalOutputBlockLine]] = [:]
        for line in lines {
            switch line {
            case .prompt(let text):
                guard let number = openedNumber(text) else { continue }
                waiting.insert(number)
                failures[number] = nil
            case .itemDetail(let detail):
                waiting.remove(detail.item.number)
            case .notFound(let numbers):
                for number in numbers where waiting.remove(number) != nil {
                    failures[number] = mapPickLine(.notFound(numbers: [number]))
                }
            case .commandFailed(.peek, _, let retry):
                guard let number = openedNumber(retry), waiting.remove(number) != nil else { continue }
                failures[number] = mapIntroLine(line, failed: false)
            default:
                continue
            }
        }
        return failures
    }

    /// `열기 <번호>`(영문 `peek`)면 그 번호.
    private static func openedNumber(_ text: String) -> Int? {
        guard let command = InputCommand(text), command.name == .peek,
              case .numbers(let numbers) = PickCommand.parse(command.argument), numbers.count == 1
        else { return nil }
        return numbers[0]
    }

    /// ARC-011 규칙 6 차례: 출처 → 저장 → 상태 → 요약 → 태그 → 묶음 → 본문 → 원본 → 다음 명령. 값이 없는 줄은 뺀다.
    static func itemDetail(_ detail: ItemDetail, isPicked: Bool) -> TerminalItemDetailPresentation {
        let item = detail.item
        var rows = [
            TerminalDetailRow(label: "출처", value: detailSource(detail), linkUrl: item.kind == .link ? detail.url : nil),
            TerminalDetailRow(label: "저장", value: TerminalTextFormat.savedAt(item.savedAt)),
        ]
        if let status = detailStatus(item) {
            rows.append(TerminalDetailRow(label: "상태", value: status.text, isWarning: status.isWarning, isMuted: !status.isWarning))
        }
        if let summary = detail.handoffSummary {
            rows.append(TerminalDetailRow(label: item.summarySource == .user ? "요약 (직접 고침)" : "AI 요약", value: summary))
        }
        if !detail.allTags.isEmpty {
            // 태그를 누르면 `찾기 #<태그>`를 실행한다(ARC-011 규칙 6-6).
            rows.append(TerminalDetailRow(
                label: "태그 (AI 추정)",
                value: "",
                chips: detail.allTags.map { TerminalChip(label: "#\($0)", command: "찾기 #\($0)") }
            ))
        }
        rows.append(detail.bundles.isEmpty
            ? TerminalDetailRow(label: "묶음", value: "없음")
            : TerminalDetailRow(label: "묶음", value: "", chips: detail.bundles.map { TerminalChip(label: $0, command: "묶음 \($0)") }))

        return TerminalItemDetailPresentation(
            number: item.number,
            title: item.title,
            isPicked: isPicked,
            rows: rows,
            bodyHead: detail.body.map { bodyHead(detail, body: $0) },
            body: detail.body,
            // 글 자료는 본문이 곧 원본이라 펼쳐 둔다(ARC-011 규칙 6-8).
            bodyExpandedInitially: item.kind == .text,
            noBodyReason: detail.body == nil ? noBodyReason(item) : nil,
            originalUrl: detail.originalUrl,
            preview: originalPreview(detail),
            actions: [
                TerminalChip(label: "고르기 \(item.number)", command: "고르기 \(item.number)"),
                TerminalChip(label: "묶음 <이름>", command: "묶음 "),
                TerminalChip(label: "고치기 \(item.number)", command: "고치기 \(item.number)"),
                TerminalChip(label: "버리기 \(item.number)", command: "버리기 \(item.number)"),
            ]
        )
    }

    /// ARC-011 규칙 9: 이미지는 미리보기 그림, PDF는 원본 첫 쪽. 링크·글은 없음.
    private static func originalPreview(_ detail: ItemDetail) -> TerminalOriginalPreview? {
        guard detail.item.kind == .file else { return nil }
        if let previewUrl = detail.previewUrl { return .image(url: previewUrl) }
        guard detail.item.source?.lowercased() == "pdf", let originalUrl = detail.originalUrl else { return nil }
        return .pdfFirstPage(url: originalUrl)
    }

    /// ARC-011 규칙 6-2 출처 글. 링크는 호스트, 아니면 `직접 넣음 · <형식>`. 미리보기 URL이 있는 파일은 이미지다.
    private static func detailSource(_ detail: ItemDetail) -> String {
        let item = detail.item
        switch item.kind {
        case .link:
            return item.source ?? ""
        case .text:
            return "직접 넣음 · 글"
        case .file:
            if detail.previewUrl != nil { return "직접 넣음 · 이미지" }
            guard let source = item.source, !source.isEmpty else { return "직접 넣음" }
            return "직접 넣음 · \(source.uppercased())"
        }
    }

    /// ARC-005 처리 상태 문구. 링크가 아닌 자료의 이유(COM-004)에는 `제목·링크만 저장`을 붙이지 않는다. ready면 nil.
    private static func detailStatus(_ item: ItemSummary) -> (text: String, isWarning: Bool)? {
        if isProcessing(item) { return ("· 요약 생성 중", false) }
        if item.status == .failed { return ("! 요약 못 만듦  제목·출처만 넘김", true) }
        guard item.status == .blocked, let reason = item.blockedReason else { return nil }
        let label = blockedReasonLabel(reason)
        return (item.kind == .link ? "! 본문 못 가져옴: \(label)  제목·링크만 저장" : "! 본문 못 가져옴: \(label)", true)
    }

    /// ARC-011 규칙 6-8·7 본문 머리. 서버가 준 글자 수가 없으면 받은 본문(앞 2만 자) 길이로 대신한다.
    private static func bodyHead(_ detail: ItemDetail, body: String) -> String {
        let from = detail.bodyFromImage ? "(이미지에서 읽음) " : ""
        let partial = detail.item.partialNote.map { $0.isEmpty ? "" : " (\($0))" } ?? ""
        return "본문 \(from)\(TerminalTextFormat.charCount(detail.bodyLength ?? body.count))\(partial)"
    }

    /// `· 본문 없음: <이유>`의 이유. blocked·failed만 쓰고, 처리 중·ready는 본문 줄을 그리지 않는다(웹과 같음).
    private static func noBodyReason(_ item: ItemSummary) -> String? {
        if item.status == .failed { return "처리 실패" }
        guard item.status == .blocked, let reason = item.blockedReason else { return nil }
        return blockedReasonLabel(reason)
    }

    /// ARC-005·COM-004 이유 낱말(웹 `BLOCKED_REASON_LABEL`).
    static func blockedReasonLabel(_ reason: BlockedReason) -> String {
        switch reason {
        case .loginRequired: "로그인 필요"
        case .accessDenied: "접근 거부"
        case .disallowedURL: "열지 않는 주소"
        case .encrypted: "암호 걸린 PDF"
        case .noText: "글자 없음"
        }
    }
}
