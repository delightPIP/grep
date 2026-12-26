#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

import ItemDomain

/// `SaveKeySource`를 임의 UUID로 채운다.
public struct SaveKeySourceImpl: SaveKeySource {
    public nonisolated init() {}

    public func makeKey() -> String {
        UUID().uuidString
    }
}
