#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import ItemDomain

/// 두더지 카드 문구. 근거는 DSK-001·DSK-002 사용자 문구 표, 받는 형식은 COM-004, 실패 낱말은 ARC-005.
enum MoleCopy {
    static let close = MoleCardButton(label: "닫기", action: .close)
    static let saving = "저장 중…"
    static let drag = ["놓으면 저장", "링크 · 글 · 이미지 · PDF · md · docx"]
    static let loginNeeded = ["✗ 저장 안 됨: 로그인 필요", "  두더지를 눌러 로그인"]

    /// COM-003 사용자 문구: 제목 `! 복사한 링크`, 본문 `<도메인/경로> · 담기?`
    static func clipboardPrompt(_ link: String) -> [String] {
        ["! 복사한 링크", "\(shortLink(link)) · 담기?"]
    }

    static func shortLink(_ link: String) -> String {
        var slice = link.drop(while: { $0.isWhitespace || $0.isNewline })
        while let last = slice.last, last.isWhitespace || last.isNewline {
            slice = slice.dropLast()
        }
        var text = String(slice)
        for prefix in ["https://", "http://"] where text.lowercased().hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
            break
        }
        if let q = text.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            text = String(text[..<q])
        }
        while text.hasSuffix("/") { text.removeLast() }
        return text.isEmpty ? link : text
    }

    /// 맥 문구는 DSK-001 맥 줄, 단축키는 DSK-003 맥 기본 단축키(#331 9·12번).
    static func autostart(_ platform: MolePlatform) -> [String] {
        let place = platform == .mac ? "메뉴 막대에서" : "트레이 메뉴에서"
        return ["컴퓨터 켤 때 시작함", "\(place) 끌 수 있다"]
    }

    static func hiding(_ platform: MolePlatform) -> [String] {
        let shortcut = platform == .mac ? "⌃⇧G" : "Ctrl+Shift+G"
        return ["· 두더지 숨김  1시간 뒤 다시 뜸", "  숨긴 동안에도 \(shortcut)로 빠른 창"]
    }

    /// 마우스 올림. 빠른 창이 자료 수를 알리기 전(로그인 전)에는 첫 줄을 뺀다.
    static func hover(_ status: MoleStatus?, _ platform: MolePlatform) -> [String] {
        let shortcut = platform == .mac ? "⌃⇧G" : "Ctrl Shift G"
        let hint = ["누르기 열기 · \(shortcut)", "끌어다 놓기 저장"]
        guard let status else { return hint }
        return ["그렙  자료 \(status.itemCount) · 선택 \(status.selectionCount)"] + hint
    }

    static func saved(_ count: Int) -> String { "✓ 저장됨  \(count)건" }

    static func already(_ numbers: [Int]) -> String {
        "! 이미 저장됨 → \(numbers.map { "\($0)번" }.joined(separator: ", ")) (새로 만들지 않음)"
    }

    /// 휴지통에 있는 자료(DSK-002 사용자 문구, U5-B-05). 번호가 있으면 나열한다.
    static func inTrash(_ numbers: [Int], count: Int) -> String {
        guard !numbers.isEmpty else { return "! 휴지통에 있음 (\(count)건)" }
        return "! 휴지통에 있음 → \(numbers.map { "\($0)번" }.joined(separator: ", "))"
    }

    /// 한 번에 놓는 항목 수를 넘어 저장하지 않은 수(DSK-002 규칙 13). `20MB 넘음 (…)`과 같은 꼴로 쓴다.
    static func tooMany(skipped: Int, limit: Int) -> String { "\(limit)개 넘음 (나머지 \(skipped)개)" }

    /// 실패 이유 낱말을 겹치지 않게 잇는다. 파일명이 있으면 괄호로 붙인다(DSK-002, U5-C-01).
    static func failureWords(
        _ failures: [SaveFailure],
        fileNames: [String] = [],
        uploadMaxMegabytes: Int
    ) -> String {
        var order: [String] = []
        var namesByWord: [String: [String]] = [:]
        for (index, failure) in failures.enumerated() {
            let word = failureWord(failure, uploadMaxMegabytes: uploadMaxMegabytes)
            if namesByWord[word] == nil {
                order.append(word)
                namesByWord[word] = []
            }
            // .tooLarge는 이미 괄호 안에 파일명을 담고 있어 겹치지 않게 둔다.
            if case .tooLarge = failure { continue }
            if index < fileNames.count, !fileNames[index].isEmpty {
                let name = fileNames[index]
                if !(namesByWord[word]?.contains(name) ?? false) {
                    namesByWord[word, default: []].append(name)
                }
            }
        }
        return order.map { word in
            let names = namesByWord[word] ?? []
            return names.isEmpty ? word : "\(word) (\(names.joined(separator: ", ")))"
        }.joined(separator: " · ")
    }

    private static func failureWord(_ failure: SaveFailure, uploadMaxMegabytes: Int) -> String {
        switch failure {
        case .unsupportedFormat(let fileExtension): "받지 않는 형식 (.\(fileExtension))"
        case .disconnected: "연결 없음"
        case .timedOut: "응답 없음"
        case .serverError: "서버 오류"
        case .tooLarge(let fileName, let bytes): "\(uploadMaxMegabytes)MB 넘음 (\(fileName) · \(megabytes(bytes)))"
        case .textTooLarge(let bytes, let limitMegabytes): "\(limitMegabytes)MB 넘음 (글 · \(megabytes(bytes)))"
        case .unreadable: "읽지 못함"
        }
    }

    /// 소수 첫째 자리까지 올림(ceil, U8-A-09). 20.04MB가 `20MB 넘음 (… · 20MB)`로 모순되게 보이지 않게 한다.
    private static func megabytes(_ bytes: Int) -> String {
        let tenths = Int((Double(bytes) / 1_048_576 * 10).rounded(.up))
        let whole = tenths / 10
        let fraction = tenths % 10
        return fraction == 0 ? "\(whole)MB" : "\(whole).\(fraction)MB"
    }
}
