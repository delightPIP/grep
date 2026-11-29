import Foundation
import GrepCore

/// 공유로 끝내 저장하지 못한 것을 대기열 폴더의 `failures.json`에 쌓는다(#269, MOB-003 규칙 6).
/// 시트가 닫힌 뒤 앱(또는 확장)이 실패해도 남아, 터미널이 열릴 때 꺼내 간다.
@MainActor
public final class FileShareFailureLog: ShareFailureInbox {
    private let directory: URL
    private var fileURL: URL { directory.appendingPathComponent("failures.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    public func record(_ notices: [ShareFailureNotice]) throws {
        guard !notices.isEmpty else { return }
        try write(read() + notices)
    }

    public func take() -> [ShareFailureNotice] {
        let notices = read()
        if !notices.isEmpty { try? FileManager.default.removeItem(at: fileURL) }
        return notices
    }

    /// core 화면 JSON 모양 그대로 쓴다. 읽지 못하면 빈 목록.
    private func read() -> [ShareFailureNotice] {
        guard let data = try? Data(contentsOf: fileURL),
              let json = try? JSONDecoder().decode(ViewJSON.self, from: data) else { return [] }
        return [ShareFailureNotice](viewJSON: json) ?? []
    }

    private func write(_ notices: [ShareFailureNotice]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(notices.viewJSON).write(to: fileURL, options: .atomic)
    }
}
