import GrepDomain
import ItemDomain

/// `ImportRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeImportRepository: ImportRepository {
    public var startOutcome: ImportOutcome
    /// 진행을 물을 때마다 앞에서 하나씩 꺼낸다. 비면 `.cancelled`.
    public var statusOutcomes: [ImportOutcome]
    public private(set) var startedHTML: [String] = []
    public private(set) var askedIDs: [String] = []

    public init(startOutcome: ImportOutcome = .cancelled, statusOutcomes: [ImportOutcome] = []) {
        self.startOutcome = startOutcome
        self.statusOutcomes = statusOutcomes
    }

    public func start(html: String, accessToken: String) async -> ImportOutcome {
        startedHTML.append(html)
        return startOutcome
    }

    public func status(id: String, accessToken: String) async -> ImportOutcome {
        askedIDs.append(id)
        return statusOutcomes.isEmpty ? .cancelled : statusOutcomes.removeFirst()
    }
}

/// `SampleRepository` 대역.
@MainActor
public final class FakeSampleRepository: SampleRepository {
    public var saveOutcome: SampleSaveOutcome
    public private(set) var saveCount = 0

    public init(saveOutcome: SampleSaveOutcome = .cancelled) {
        self.saveOutcome = saveOutcome
    }

    public func save(accessToken: String) async -> SampleSaveOutcome {
        saveCount += 1
        return saveOutcome
    }
}
