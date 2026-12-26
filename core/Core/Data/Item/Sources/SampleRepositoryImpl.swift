import CommonData
import ItemDomain

/// `SampleRepository`를 서버 자료로 채운다.
@MainActor
public final class SampleRepositoryImpl: SampleRepository {
    private let remote: any SampleRemoteDataSource

    public init(remote: any SampleRemoteDataSource) {
        self.remote = remote
    }

    public func save() async -> SampleSaveOutcome {
        do {
            let samples = try await remote.save()
            return .saved(
                firstNumber: samples.body.firstNumber, lastNumber: samples.body.lastNumber, created: samples.isNew
            )
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
