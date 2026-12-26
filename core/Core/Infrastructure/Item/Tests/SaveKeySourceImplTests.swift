import Foundation
import ItemInfrastructure
import Testing

/// 저장마다 붙일 멱등성 키(api/openapi.yaml `Idempotency-Key`, format uuid).
@MainActor
struct SaveKeySourceImplTests {
    @Test func 저장이둘일때_키를만들면_서로다른UUID인지() {
        // given
        let keys = SaveKeySourceImpl()

        // when
        let made = [keys.makeKey(), keys.makeKey()]

        // then
        #expect(made.allSatisfy { UUID(uuidString: $0) != nil })
        #expect(Set(made).count == 2)
    }
}
