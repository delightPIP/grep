import FeatureTerminalInterface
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
            presenter: view, useCases: dependency.terminalUseCases, listener: listener
        )
        return TerminalBuild(router: TerminalRouter(interactor: interactor, viewController: view), handle: interactor)
    }
}
