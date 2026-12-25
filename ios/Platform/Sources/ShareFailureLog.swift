import AuthDomain
import AuthInfrastructure
import Foundation
import ItemDomain
import ItemInfrastructure
import PresentationCommon

/// 공유로 끝내 저장하지 못한 것을 대기열 폴더의 `failures.json`에 쌓는다(#269, MOB-003 규칙 6).
/// 시트가 닫힌 뒤 앱(또는 확장)이 실패해도 남아, 터미널이 열릴 때 꺼내 간다.
/// 이름에 주소·글 앞부분·파일 이름이 들어 있어 공유한 계정을 함께 적는다(규칙 7, COM-006).
@MainActor
public final class FileShareFailureLog {
    /// 저장하는 한 건. 알림은 core 화면 JSON 모양 그대로 쓴다.
    private struct Record: Codable {
        let ownerSubject: String?
        let notice: ViewJSON
    }

    private let directory: URL
    private var fileURL: URL { directory.appendingPathComponent("failures.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    /// `ownerSubject`는 공유한 계정(접근 토큰 `sub`).
    public func record(_ notices: [ShareFailureNotice], ownerSubject: String?) throws {
        guard !notices.isEmpty else { return }
        try write(read() + notices.map { Record(ownerSubject: ownerSubject, notice: $0.viewJSON) })
    }

    /// `subject` 계정이 공유한 것만 돌려주고, 다른 계정 것까지 모두 지운다.
    public func take(for subject: String) -> [ShareFailureNotice] {
        let records = read()
        try? FileManager.default.removeItem(at: fileURL)
        return records
            .filter { $0.ownerSubject == subject }
            .compactMap { ShareFailureNotice(viewJSON: $0.notice) }
    }

    /// 읽지 못하면 빈 목록. 계정을 적지 않던 예전 파일도 누구 것인지 몰라 읽지 않는다.
    private func read() -> [Record] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([Record].self, from: data)) ?? []
    }

    private func write(_ records: [Record]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(records).write(to: fileURL, options: .atomic)
    }
}

/// 지금 로그인한 계정의 실패만 터미널에 넘기는 받은 편지함(MOB-003 규칙 7).
@MainActor
public final class AccountShareFailureInbox: ShareFailureInbox {
    private let log: FileShareFailureLog
    private let authService: any AuthService

    public init(log: FileShareFailureLog, authService: any AuthService) {
        self.log = log
        self.authService = authService
    }

    /// 계정을 알 수 없으면 꺼내지 않고 남겨 둔다.
    public func take() async -> [ShareFailureNotice] {
        guard let token = try? await authService.accessToken(),
              let subject = AccessTokenSubject.read(from: token) else { return [] }
        return log.take(for: subject)
    }
}
