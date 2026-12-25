import FileInfrastructure
import Testing

@MainActor
struct FilePortTests {
    @Test func 읽기를구현하지않은플랫폼일때_파일을글로읽으면_파일이없다고알리는지() async {
        // given
        let files = UploadOnlyFilePort()

        // when
        let reading = { () async throws(FileUploadError) in try await files.readText("f1") }

        // then
        await #expect(throws: FileUploadError.missingFile) { try await reading() }
    }

    @Test func 기다리지않고놓으라고했을때_다음차례가되면_플랫폼이파일을놓는지() async {
        // given
        let files = UploadOnlyFilePort()

        // when
        files.releaseLater("f1")
        // 놓지 않으면 끝없이 기다리지 않고 아래 단언에서 실패한다.
        for _ in 0..<50 where files.released.isEmpty { await Task.yield() }

        // then
        #expect(files.released == ["f1"])
    }
}

/// 북마크 가져오기를 아직 지원하지 않는 플랫폼.
@MainActor
private final class UploadOnlyFilePort: FilePort {
    private(set) var released: [String] = []

    func upload(_ fileID: String, to uploadURL: String) async throws(FileUploadError) {}
    func release(_ fileID: String) async throws(FileUploadError) { released.append(fileID) }
}
