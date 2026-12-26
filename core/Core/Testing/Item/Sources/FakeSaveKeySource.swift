import ItemDomain

/// 부를 때마다 끝자리가 하나씩 커지는 UUID를 주는 `SaveKeySource`.
@MainActor
public final class FakeSaveKeySource: SaveKeySource {
    /// 만든 키, 차례대로.
    public private(set) var issued: [String] = []

    public init() {}

    public func makeKey() -> String {
        let count = String(issued.count + 1)
        let key = "00000000-0000-4000-8000-" + String(repeating: "0", count: 12 - count.count) + count
        issued.append(key)
        return key
    }
}
