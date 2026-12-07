#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import FeatureTerminalInterface
import TerminalDomain
import GrepCore
import RIBs

public final class TerminalBuilder: Builder<any TerminalDependency>, TerminalBuildable {
    private let viewFactory: any TerminalViewFactory

    public init(dependency: any TerminalDependency, viewFactory: any TerminalViewFactory) {
        self.viewFactory = viewFactory
        super.init(dependency: dependency)
    }

    public func build(listener: any TerminalListener) -> TerminalBuild {
        let view = viewFactory.makeTerminalView()
        let interactor = TerminalInteractor(
            presenter: view,
            authService: dependency.authService,
            connectionRepository: dependency.connectionRepository,
            trashRepository: dependency.trashRepository,
            handoffRepository: dependency.handoffRepository,
            saveRepository: dependency.saveRepository,
            sampleRepository: dependency.sampleRepository,
            importRepository: dependency.importRepository,
            itemRepository: dependency.itemRepository,
            savedSearchRepository: dependency.savedSearchRepository,
            searchRepository: dependency.searchRepository,
            bundleRepository: dependency.bundleRepository,
            reachability: dependency.reachability,
            clipboard: dependency.clipboard,
            files: dependency.files,
            historyStore: dependency.historyStore,
            sleeper: dependency.sleeper,
            shareFailures: dependency.shareFailures,
            listener: listener
        )
        return TerminalBuild(router: TerminalRouter(interactor: interactor, viewController: view), handle: interactor)
    }
}
