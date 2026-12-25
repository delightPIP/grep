import CommonDomain

/// 샘플 8건 저장(ARC-010).
@MainActor
public protocol SampleRepository: AnyObject {
    func save(accessToken: String) async -> SampleSaveOutcome
}

/// 샘플 저장 결과. 이미 저장했으면 `created`가 false다.
public enum SampleSaveOutcome: Equatable {
    case saved(firstNumber: Int, lastNumber: Int, created: Bool)
    case sessionExpired
    case failed(CommandFailure)
    case cancelled
}
