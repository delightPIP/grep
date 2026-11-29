import FeatureTerminalAdapter
import FeatureTerminalInterface
@testable import FeatureTerminalUI
import GrepCore
import Testing

/// 땅굴 두더지(#233, 디자인 시스템 9절, 시안 08). 동작 순서는 웹 `web/ui/burrow.tsx`와 같다.
struct TerminalBurrowTests {
    // MARK: 매퍼

    @Test func core가두더지동작을주면_매핑하면_동작과차례번호를옮기는지() {
        // given
        let state = TerminalViewState(mole: Mole(action: .seek, seq: 3))

        // when
        let presentation = TerminalStateMapper.map(state)

        // then
        #expect(presentation.mole == TerminalMoleCue(action: .seek, seq: 3))
    }

    @Test func core가두더지동작을주지않으면_매핑하면_비워두는지() {
        // given / when
        let presentation = TerminalStateMapper.map(TerminalViewState())

        // then
        #expect(presentation.mole == nil)
    }

    @Test(arguments: [
        (Mole.Action.seek, TerminalMoleCue.Action.seek),
        (.save, .save),
        (.handoff, .handoff),
        (.error, .error),
    ])
    func core동작마다_매핑하면_같은화면동작으로옮기는지(core: Mole.Action, expected: TerminalMoleCue.Action) {
        // given / when
        let cue = TerminalStateMapper.map(TerminalViewState(mole: Mole(action: core, seq: 1))).mole

        // then
        #expect(cue?.action == expected)
    }

    // MARK: 동작 순서

    @Test func 두더지가왼쪽에있을때_찾기를틀면_오른쪽으로파고가서문서를들고나왔다가다시서는지() {
        // given
        let start = TerminalBurrowScene(x: TerminalBurrowScript.seekLeft)

        // when
        let scenes = TerminalBurrowScript.scenes(for: .seek, from: start)

        // then
        #expect(scenes.contains { $0.depth == 1 })
        #expect(scenes.contains { $0.frame == .hold && $0.mark == .bang })
        #expect(scenes.last?.x == TerminalBurrowScript.seekRight)
        #expect(scenes.last?.frame == .up)
        #expect(scenes.last?.depth == 0)
        #expect(scenes.last?.mark == nil)
    }

    @Test func 두더지가오른쪽에있을때_찾기를틀면_왼쪽으로가는지() {
        // given
        let start = TerminalBurrowScene(x: TerminalBurrowScript.seekRight)

        // when
        let last = TerminalBurrowScript.scenes(for: .seek, from: start).last

        // then
        #expect(last?.x == TerminalBurrowScript.seekLeft)
    }

    @Test func 틀림을틀면_물음표와고개젓기를했다가멈추는지() {
        // given / when
        let scenes = TerminalBurrowScript.scenes(for: .error, from: TerminalBurrowScene())

        // then
        #expect(scenes.contains { $0.shake && $0.mark == .ask })
        #expect(scenes.last?.shake == false)
        #expect(scenes.last?.mark == nil)
    }

    @Test func 틀림을한번틀었을때_한번더틀면_고개젓기차례번호가느는지() {
        // given
        let first = TerminalBurrowScript.scenes(for: .error, from: TerminalBurrowScene())
        let midway = try? #require(first.first { $0.shake })

        // when
        let second = TerminalBurrowScript.scenes(for: .error, from: midway ?? TerminalBurrowScene())

        // then
        #expect(first.last?.shakes == 1)
        #expect(second.last?.shakes == 2)
    }

    @Test func 저장을틀면_가운데로나와문서를받아묻고다시서는지() {
        // given / when
        let scenes = TerminalBurrowScript.scenes(for: .save, from: TerminalBurrowScene(x: TerminalBurrowScript.seekLeft))

        // then
        #expect(scenes.contains { $0.doc == .fall })
        #expect(scenes.contains { $0.frame == .hold })
        #expect(scenes.last?.x == TerminalBurrowScript.center)
        #expect(scenes.last?.depth == 0)
        #expect(scenes.last?.doc == nil)
    }

    @Test func 넘기기를틀면_문서를오른쪽으로던지고빈손으로서는지() {
        // given / when
        let scenes = TerminalBurrowScript.scenes(for: .handoff, from: TerminalBurrowScene())

        // then
        #expect(scenes.contains { $0.frame == .give })
        #expect(scenes.contains { $0.doc == .fly })
        #expect(scenes.last?.doc == nil)
    }

    @Test func 두더지가가운데에있을때_끌어오기를틀면_자리를옮기지않고만세하는지() {
        // given
        let start = TerminalBurrowScene(x: TerminalBurrowScript.center)

        // when
        let scenes = TerminalBurrowScript.scenes(for: .dragover, from: start)

        // then
        #expect(scenes.allSatisfy { $0.depth == 0 })
        #expect(scenes.last?.frame == .catch)
        #expect(scenes.last?.cheer == true)
    }

    @Test func 두더지가가운데에있을때_누르면_지금자리에서충분히떨어진곳에서나오는지() throws {
        // given
        let start = TerminalBurrowScene(x: 0.5)

        // when
        let last = TerminalBurrowScript.scenes(for: .poke, from: start).last

        // then
        let landed = try #require(last)
        #expect(abs(landed.x - start.x) >= TerminalBurrowScript.pokeMinJump)
        #expect(landed.depth == 0)
    }
}
