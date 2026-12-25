#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import FeatureTerminalInterface
import RIBs

typealias TerminalRouter = ViewableRouter<TerminalInteractor, any TerminalViewContract>
