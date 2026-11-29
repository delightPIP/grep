import FeatureLoggedInUI
import Testing

struct LoggedInLayoutTests {
    @Test(arguments: [
        (599.0, LoggedInLayout.tabs),
        (600.0, LoggedInLayout.rail),
        (1007.0, LoggedInLayout.rail),
        (1008.0, LoggedInLayout.sidebar),
    ])
    func 창폭이경계값일때_배치를고르면_COM011대로인지(width: Double, expected: LoggedInLayout) {
        // given
        let windowWidth = width

        // when
        let layout = LoggedInLayout.forWidth(windowWidth)

        // then
        #expect(layout == expected)
    }
}
