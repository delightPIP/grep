import ItemDomain
import SearchDomain
import TerminalCommandKit

// MARK: 샘플 8건 저장(#102, ARC-010)

extension TerminalSaveCommands {
    public func saveSamples() {
        guard !isSavingSamples else { return }
        isSavingSamples = true
        startTask { [weak self] in
            guard let self else { return }
            defer { isSavingSamples = false }
            let outcome = await useCases.saveSamples.execute()
            guard !Task.isCancelled else { return }
            switch outcome {
            case .saved(let firstNumber, let lastNumber, let created):
                let count = max(1, lastNumber - firstNumber + 1)
                let recentOutcome = await useCases.fetchRecentItems.execute(limit: count, cursor: nil, period: nil)
                guard !Task.isCancelled else { return }
                let items: [ItemSummary]
                switch recentOutcome {
                case .page(let fetched, _, _): items = fetched
                case .sessionExpired:
                    expire()
                    return
                case .failed, .cancelled: items = []
                }
                let nextCount: Int?
                if created {
                    nextCount = (viewState.itemCount ?? 0) + count
                } else {
                    // 이미 받았으면 서버가 만든 것이 없다. 아는 건수는 그대로 둔다(버린 샘플은 건수에 넣지 않는다, ARC-010 규칙 1).
                    nextCount = viewState.itemCount ?? count
                }
                update(
                    viewState
                        .with(itemCount: nextCount)
                        .appending(lines: [.samplesSaved(firstNumber: firstNumber, lastNumber: lastNumber, items: items)])
                )
            case .failed:
                update(viewState.appending(lines: [.samplesFailed]))
            case .sessionExpired:
                expire()
            case .cancelled:
                break
            }
        }
    }
}
