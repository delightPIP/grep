import CoreGraphics
import GrepMacPlatform
import Testing

struct MolePlacementTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 875)
    private let size = CGSize(width: 350, height: 110)

    @Test func 저장한자리가없을때_복원하면_주화면오른쪽아래인지() {
        // given
        let saved: CGPoint? = nil

        // when
        let origin = MolePlacement.restore(saved: saved, size: size, areas: [screen])

        // then
        #expect(origin == CGPoint(x: 1066, y: 24))
    }

    @Test func 저장한자리가어느화면에도없을때_복원하면_주화면오른쪽아래인지() {
        // given
        let saved = CGPoint(x: 5000, y: 5000)

        // when
        let origin = MolePlacement.restore(saved: saved, size: size, areas: [screen])

        // then
        #expect(origin == CGPoint(x: 1066, y: 24))
    }

    @Test func 저장한자리가화면안일때_복원하면_붙인자리인지() {
        // given
        let saved = CGPoint(x: 500, y: 400)

        // when
        let origin = MolePlacement.restore(saved: saved, size: size, areas: [screen])

        // then
        #expect(origin == CGPoint(x: 500, y: 400))
    }

    @Test func 가장자리에서48보다가까울때_붙이면_여백24로붙는지() {
        // given
        let origin = CGPoint(x: 60, y: 400)

        // when
        let snapped = MolePlacement.snap(origin, size: size, areas: [screen])

        // then
        #expect(snapped == CGPoint(x: 24, y: 400))
    }

    @Test func 화면밖으로나갔을때_붙이면_안으로당겨지는지() {
        // given
        let origin = CGPoint(x: -100, y: 2000)

        // when
        let snapped = MolePlacement.snap(origin, size: size, areas: [screen])

        // then
        #expect(snapped == CGPoint(x: 24, y: 875 - 110 - 24))
    }

    @Test func 둘째화면에있을때_붙이면_그화면안에서붙는지() {
        // given
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let origin = CGPoint(x: 1440 + 30, y: 500)

        // when
        let snapped = MolePlacement.snap(origin, size: size, areas: [screen, second])

        // then
        #expect(snapped == CGPoint(x: 1440 + 24, y: 500))
    }

    @Test(arguments: [
        CGPoint(x: 1066, y: 24),
        CGPoint(x: 500, y: 300),
        CGPoint(x: 24 + 33, y: 24),
    ])
    func 창이왼쪽가장자리에붙지않았을때_카드쪽을보면_왼쪽인지(origin: CGPoint) {
        // given: DSK-001 값 두더지 창, 카드는 두더지 왼쪽(#331 7번)
        let window = CGRect(origin: origin, size: size)

        // when
        let side = MolePlacement.cardSide(windowFrame: window, areas: [screen])

        // then
        #expect(side == .left)
    }

    @Test(arguments: [0, 24, 32] as [CGFloat])
    func 창이화면왼쪽가장자리에붙었을때_카드쪽을보면_오른쪽인지(x: CGFloat) {
        // given: DSK-001 창이 화면 왼쪽 가장자리에 붙으면 오른쪽(Windows card.rs LEFT_EDGE_SLACK 32)
        let window = CGRect(x: x, y: 24, width: size.width, height: size.height)

        // when
        let side = MolePlacement.cardSide(windowFrame: window, areas: [screen])

        // then
        #expect(side == .right)
    }

    @Test func 둘째화면왼쪽가장자리에붙었을때_카드쪽을보면_오른쪽인지() {
        // given
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let window = CGRect(x: 1440 + 24, y: 500, width: size.width, height: size.height)

        // when
        let side = MolePlacement.cardSide(windowFrame: window, areas: [screen, second])

        // then
        #expect(side == .right)
    }

    @Test func 두더지가오른쪽아래일때_빠른창은두더지위오른쪽끝에맞추는지() {
        // given
        let mole = CGRect(x: 1286, y: 24, width: 130, height: 110)

        // when
        let origin = MolePlacement.quickOrigin(moleFrame: mole, quickSize: CGSize(width: 440, height: 640), areas: [screen], gap: 8)

        // then
        #expect(origin == CGPoint(x: 1416 - 440, y: 24 + 110 + 8))
    }

    @Test func 위공간이모자랄때_빠른창은작업영역안으로들어오는지() {
        // given
        let mole = CGRect(x: 24, y: 600, width: 130, height: 110)

        // when
        let origin = MolePlacement.quickOrigin(moleFrame: mole, quickSize: CGSize(width: 440, height: 640), areas: [screen], gap: 8)

        // then
        #expect(origin == CGPoint(x: 0, y: 875 - 640))
    }

    @Test func 둘째화면Dock쪽으로원점이작업영역밖일때_붙이면_그화면아래에붙는지() {
        // given: 둘째 화면 아래 70pt는 Dock이라 작업 영역에서 빠진다.
        let second = CGRect(x: 1440, y: 70, width: 1920, height: 1010)
        let origin = CGPoint(x: 2000, y: 40)

        // when
        let snapped = MolePlacement.snap(origin, size: size, areas: [screen, second])

        // then
        #expect(snapped == CGPoint(x: 2000, y: 70 + 24))
    }

    @Test func 둘째화면왼쪽밖으로살짝걸쳤을때_붙이면_그화면왼쪽에붙는지() {
        // given
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let origin = CGPoint(x: 1430, y: 500)

        // when
        let snapped = MolePlacement.snap(origin, size: size, areas: [screen, second])

        // then
        #expect(snapped == CGPoint(x: 1440 + 24, y: 500))
    }

    @Test func 둘째화면Dock쪽에저장한자리일때_복원하면_그화면아래인지() {
        // given
        let second = CGRect(x: 1440, y: 70, width: 1920, height: 1010)
        let saved = CGPoint(x: 2000, y: 40)

        // when
        let origin = MolePlacement.restore(saved: saved, size: size, areas: [screen, second])

        // then
        #expect(origin == CGPoint(x: 2000, y: 70 + 24))
    }
}
