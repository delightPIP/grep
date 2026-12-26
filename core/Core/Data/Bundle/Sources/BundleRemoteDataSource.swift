import CommonData

/// 묶음 요청(api/openapi.yaml `listBundles`·`getBundle`·`deleteBundle`·`addToBundle`·`removeFromBundle`).
@MainActor
public protocol BundleRemoteDataSource {
    func list() async throws(RemoteDataSourceError) -> BundleListDTO
    func page(name: String, limit: Int, cursor: String?) async throws(RemoteDataSourceError) -> BundlePageDTO
    func delete(name: String) async throws(RemoteDataSourceError)
    func add(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> BundleAddedDTO
    /// 뺀 뒤 남은 건수.
    func remove(name: String, _ numbers: NumbersDTO) async throws(RemoteDataSourceError) -> CountDTO
}
