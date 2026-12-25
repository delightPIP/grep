import BundleDomain
import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation

// 묶음 줄(ARC-003)과 폴더 안내(folderHint, ARC-007 규칙 11). 문구는 웹 `lines/bundle.tsx`·`output-line.tsx`와 같다.
extension TerminalStateMapper {
    /// 인자가 모자라 입력줄에 찍기만 하는 칩(MOB-002 규칙 2).
    private static let pickChip = TerminalChip(label: "고르기 <번호>", command: "고르기 ")
    private static let bundleChip = TerminalChip(label: "묶음 <이름>", command: "묶음 ")

    static func mapBundleLine(_ line: TerminalViewState.Line, pickedNumbers: Set<Int>) -> [TerminalOutputBlockLine] {
        switch line {
        case .bundleList(let bundles):
            return bundleList(bundles)
        case .bundleAdded(let name, let count, let alreadyCount):
            // ARC-003 넣기. count는 넣은 뒤 묶음 건수다.
            let already = alreadyCount > 0 ? " (이미 있음 \(alreadyCount)건)" : ""
            return [
                .status(tone: .ok, boldPrefix: nil, body: "묶음 \(name): \(count)건\(already)"),
                .chipLine(prefix: "→ 다음부터: ", chips: [command("넘기기 \(name)")], suffix: "", tone: nil),
            ]
        case .bundleView(let name, let total, let items, let hasMore):
            // ARC-003 규칙 5 묶음 안 자료(번호 큰 순). 다음 쪽이 남으면 머리 숫자를 보인 행 수와 맞춘다(commands 6절).
            return [.list(
                header: "묶음 \(name)  \(TerminalTextFormat.countHeader(total: total, shown: items.count))",
                items: items.map { mapRow($0, isPicked: pickedNumbers.contains($0.number)) },
                hasMore: hasMore
            )]
        case .bundleNotFound(let name):
            return [.chipLine(prefix: "없는 묶음: \(name)  → ", chips: [command("묶음")], suffix: "", tone: .error)]
        case .bundleUnpicked(let name, let remaining):
            return [.status(tone: .ok, boldPrefix: nil, body: "뺌  묶음 \(name): \(remaining)건 남음")]
        case .notInBundle(_, let numbers):
            // 없는 번호(notFound)와 같게 쉼표로 잇는다.
            return [.status(tone: .error, boldPrefix: nil, body: "묶음에 없음: \(numbers.map(String.init).joined(separator: ", "))")]
        case .bundleDeleteConfirm(let name, let itemCount):
            // ARC-003 사용자 문구. 답은 확인 시트의 낱말 버튼으로 받는다(MOB-002 규칙 4).
            return [.status(tone: .warn, boldPrefix: "지우기?", body: bundleDeleteBody(name: name, itemCount: itemCount))]
        case .bundleDeleted(let name):
            return [.status(tone: .ok, boldPrefix: nil, body: "삭제됨  묶음 \(name)")]
        case .bundleNameInvalid(let problem):
            return [.status(tone: .error, boldPrefix: nil, body: bundleNameRule(problem))]
        case .folderHint:
            return [.chipLine(
                prefix: "폴더 없음: 묶음이 폴더 역할  → ",
                chips: [pickChip, bundleChip],
                separator: " · ",
                suffix: "",
                tone: .info
            )]
        default:
            return []
        }
    }

    /// 묶음 지우기 확인 시트 문구(ARC-003 사용자 문구, COM-007).
    static func bundleConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        guard case .bundleDeleteConfirm(let name, let itemCount) = line else { return nil }
        return TerminalConfirmPrompt(question: "지우기?\(bundleDeleteBody(name: name, itemCount: itemCount))", answer: "지우기")
    }

    /// ARC-003 규칙 3 묶음 목록. 순서는 서버가 최근에 바뀐 순으로 준다. 없으면 할 일을 줄을 나눠 안내한다.
    private static func bundleList(_ bundles: [BundleEntry]) -> [TerminalOutputBlockLine] {
        guard !bundles.isEmpty else {
            return [
                .status(tone: .info, boldPrefix: nil, body: "묶음 0개"),
                .chipLine(prefix: "→ ", chips: [pickChip], suffix: "", tone: nil),
                .chipLine(prefix: "→ ", chips: [bundleChip], suffix: "", tone: nil),
            ]
        }
        return [.plain(text: "\(bundles.count)개 묶음", dim: false)] + bundles.map { bundle in
            .chipLine(prefix: "", chips: [TerminalChip(label: bundle.name, command: "묶음 \(bundle.name)")], suffix: "  \(bundle.count)건", tone: nil)
        }
    }

    private static func bundleDeleteBody(name: String, itemCount: Int) -> String {
        " 묶음 \(name) (자료 \(itemCount)건은 남음)"
    }

    /// ARC-003 사용자 문구 이름 규칙 위반·금지 이름(웹 `BUNDLE_NAME_RULE`).
    private static func bundleNameRule(_ problem: BundleNameProblem) -> String {
        switch problem {
        case .format: "묶음 이름: 띄어쓰기 없이 1~20자 (한글·영문·숫자·-·_)"
        case .reserved: "묶음 이름: 숫자만 · #시작 · 빼기 · 지우기 불가"
        }
    }

    /// 이름이 곧 명령인 칩.
    private static func command(_ text: String) -> TerminalChip {
        TerminalChip(label: text, command: text)
    }
}
