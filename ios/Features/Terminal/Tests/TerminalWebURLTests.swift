@testable import FeatureTerminalUI
import Testing

/// 자세히 보기의 출처·원본 링크는 http·https만 연다(#202).
struct TerminalWebURLTests {
    @Test(arguments: ["https://docs.tosspayments.com", "http://example.com/a"])
    func 웹주소일때_링크를만들면_열수있는지(address: String) {
        // given / when
        let url = terminalWebURL(address)

        // then
        #expect(url?.absoluteString == address)
    }

    @Test(arguments: [nil, "", "javascript:alert(1)", "file:///etc/hosts", "tel:01000000000"] as [String?])
    func 웹주소가아닐때_링크를만들면_열지않는지(address: String?) {
        // given / when
        let url = terminalWebURL(address)

        // then
        #expect(url == nil)
    }
}
