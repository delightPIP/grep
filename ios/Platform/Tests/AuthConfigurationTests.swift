import Foundation
@testable import GrepPlatform
import Testing

/// 공유 확장도 앱과 같은 Supabase 설정으로 토큰을 갱신한다(#271, MOB-003 규칙 2).
struct AuthConfigurationTests {
    @Test func 주소와키가있으면_설정을만드는지() {
        // given
        let info: [String: Any] = ["SUPABASE_URL": "https://abc.supabase.co", "SUPABASE_PUBLISHABLE_KEY": "pk"]

        // when
        let configuration = WebAuthService.Configuration(infoDictionary: info)

        // then
        #expect(configuration == .init(supabaseURL: URL(string: "https://abc.supabase.co")!, publishableKey: "pk"))
    }

    @Test(arguments: [
        ["SUPABASE_URL": "", "SUPABASE_PUBLISHABLE_KEY": "pk"],
        ["SUPABASE_URL": "https://abc.supabase.co", "SUPABASE_PUBLISHABLE_KEY": ""],
        ["SUPABASE_URL": "https://abc.supabase.co"],
    ])
    func 비밀값이비어있으면_설정을만들지않는지(info: [String: String]) {
        // given / when
        let configuration = WebAuthService.Configuration(infoDictionary: info)

        // then
        #expect(configuration == nil)
    }
}
