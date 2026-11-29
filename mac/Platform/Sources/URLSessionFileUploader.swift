import Foundation
import GrepPlatform

/// 서명 URL에 파일을 PUT으로 올린다. 맥 앱은 늘 떠 있어 백그라운드 세션(iOS `BackgroundShareTransfer`)이 필요 없다.
@MainActor
public final class URLSessionFileUploader: ShareFileUploading {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func upload(fileAt url: URL, to uploadURL: String) async -> Bool {
        guard let target = URL(string: uploadURL), ["http", "https"].contains(target.scheme?.lowercased() ?? "") else { return false }
        var request = URLRequest(url: target)
        request.httpMethod = "PUT"
        guard let (_, response) = try? await session.upload(for: request, fromFile: url),
              let status = (response as? HTTPURLResponse)?.statusCode
        else { return false }
        return (200..<300).contains(status)
    }
}
