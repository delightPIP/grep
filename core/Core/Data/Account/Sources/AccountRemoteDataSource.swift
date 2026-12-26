import CommonData

/// 계정 요청(api/openapi.yaml `getMe`).
@MainActor
public protocol AccountRemoteDataSource {
    func me() async throws(RemoteDataSourceError) -> MeDTO
}

/// 로그인한 계정(api/openapi.yaml `Me`).
public struct MeDTO: Decodable, Equatable, Sendable {
    let itemCount: Int
    /// 자료 수만 읽는 곳은 이 칸이 없거나 모르는 값이어도 쓸 수 있어야 한다.
    let authProvider: String?
}
