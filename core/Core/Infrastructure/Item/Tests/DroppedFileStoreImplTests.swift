import FileInfrastructure
import FileTesting
import ItemDomain
import ItemInfrastructure
import Testing
import TimeTesting

/// 플랫폼 파일 기능의 오류를 저장 실패 이유로 바꾸는 규칙(COM-004, COM-010).
@MainActor
struct DroppedFileStoreImplTests {
    private let files = FakeFilePort()
    private var sut: DroppedFileStoreImpl { DroppedFileStoreImpl(files: files) }

    @Test(arguments: [
        (nil, SaveUploadResult.uploaded),
        (.cancelled, .cancelled),
        (.unreachable, .failed(.disconnected)),
        (.timedOut, .failed(.timedOut)),
        (.rejected, .failed(.serverError)),
        (.missingFile, .failed(.serverError)),
    ] as [(FileUploadError?, SaveUploadResult)])
    func 파일이있을때_올리면_결과를저장실패이유로돌려주는지(failure: FileUploadError?, expected: SaveUploadResult) async {
        // given
        files.failure = failure

        // when
        let result = await sut.upload("f1", to: "https://storage/up-1")

        // then
        #expect(result == expected)
        #expect(files.uploads.map(\.fileID) == ["f1"])
        #expect(files.uploads.map(\.uploadURL) == ["https://storage/up-1"])
    }

    @Test func 글파일일때_읽으면_글을돌려주고없으면nil인지() async {
        // given
        files.texts = ["f1": "<A>"]
        let sut = sut

        // when
        let text = await sut.readText("f1")
        let missing = await sut.readText("f2")

        // then
        #expect(text == "<A>")
        #expect(missing == nil)
    }

    @Test func 다쓴파일일때_놓으면_플랫폼에알리는지() async {
        // given
        let sut = sut

        // when
        sut.release("f1")
        await runCurrent()

        // then
        #expect(files.released == ["f1"])
    }
}
