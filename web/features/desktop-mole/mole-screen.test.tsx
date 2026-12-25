import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { DesktopBridge } from "./desktop-bridge";
import type { DropItem, DropResult } from "./drop-relay";
import type { MoleBrain, MoleCardView, MoleEventMessage, MoleOutput } from "./mole-brain";
import { MoleScreen } from "./mole-screen";

function fakeDesktop() {
  const handlers = new Map<string, (payload: unknown) => void>();
  const bridge = {
    startDragging: vi.fn(),
    openQuick: vi.fn(),
    toggleQuick: vi.fn(),
    hideQuick: vi.fn(),
    ready: vi.fn(),
    cardChanged: vi.fn(),
    listen: (event: string, handler: (payload: unknown) => void) => {
      handlers.set(event, handler);
      return () => handlers.delete(event);
    },
  } satisfies DesktopBridge;
  return { ...bridge, send: (event: string, payload: unknown) => handlers.get(event)?.(payload) };
}

/** 빠른 창 core 대신. 보낸 소식을 모으고, 테스트가 결과를 돌려준다. */
function fakeBrain() {
  const sent: MoleEventMessage[] = [];
  const listeners = new Set<(output: MoleOutput) => void>();
  const brain: MoleBrain = {
    send: (event) => sent.push(event),
    listen: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
  const reply = (output: MoleOutput) => act(async () => listeners.forEach((listener) => listener(output)));
  return { brain, sent, reply };
}

function cardView(overrides: Partial<MoleCardView> = {}): MoleCardView {
  return { id: 1, tone: "info", title: "제목", detail: [], buttons: [], pressOpensQuick: false, closeAfterMs: null, ...overrides };
}

const done = (result: Partial<Extract<DropResult, { kind: "done" }>>): DropResult => ({
  kind: "done", saved: 0, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], failures: [], ...result,
});

beforeEach(() => {
  vi.useFakeTimers();
});

afterEach(() => {
  cleanup();
  vi.useRealTimers();
});

function drag(types: string[], data: Record<string, string> = {}, files: File[] = []) {
  return { dataTransfer: { types, files, getData: (type: string) => data[type] ?? "" } };
}

const burrow = () => screen.getByRole("group", { name: "그렙 두더지" });
const card = () => screen.queryByRole("status")?.textContent ?? null;
const cheering = (container: HTMLElement) => container.querySelector(".gt-burrow-mole.is-cheer") !== null;
const wait = (ms: number) => act(() => vi.advanceTimersByTime(ms));

describe("데스크톱 두더지 화면(DSK-001·002, COM-003, ADR-0020)", () => {
  it("평소에는_카드없이두더지만보이는지", () => {
    // given / when
    render(<MoleScreen />);

    // then
    expect(card()).toBeNull();
  });

  it("마우스를올리고내리면_core에소식으로보내는지", () => {
    // given
    const { brain, sent } = fakeBrain();
    render(<MoleScreen brain={brain} />);

    // when
    fireEvent.mouseEnter(burrow());
    fireEvent.mouseLeave(burrow());

    // then
    expect(sent).toEqual([{ type: "hover", entering: true }, { type: "hover", entering: false }]);
  });

  it("core가카드를주면_제목과줄과버튼을그리고없으면지우는지", async () => {
    // given
    const { brain, reply } = fakeBrain();
    render(<MoleScreen brain={brain} />);

    // when
    await reply({ card: cardView({ title: "복사한 링크 담기?", detail: ["https://a.test"], buttons: ["담기"] }), effects: [] });
    const shown = card();
    await reply({ card: null, effects: [] });

    // then
    expect(shown).toBe("복사한 링크 담기?https://a.test담기");
    expect(card()).toBeNull();
  });

  it("카드에닫을시간이있으면_그시간뒤에core에알리는지", async () => {
    // given
    const { brain, sent, reply } = fakeBrain();
    render(<MoleScreen brain={brain} />);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });

    // when
    wait(2999);
    const before = [...sent];
    wait(1);

    // then
    expect(before).toEqual([]);
    expect(sent).toEqual([{ type: "cardExpired", id: 7 }]);
  });

  it("같은카드가다시왔을때_닫을시간을보면_처음부터다시세지않는지", async () => {
    // given: 빠른 창 상태가 바뀔 때마다(입력줄 글자 하나마다) 지금 카드가 다시 온다
    const { brain, sent, reply } = fakeBrain();
    render(<MoleScreen brain={brain} />);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });

    // when
    wait(2000);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });
    wait(1000);

    // then
    expect(sent).toEqual([{ type: "cardExpired", id: 7 }]);
  });

  it("카드가떠있을때_카드에마우스를올리고내리면_core에알리는지", async () => {
    // given: DSK-002 규칙 7. 멈출 카드인지는 core가 정한다
    const { brain, sent, reply } = fakeBrain();
    render(<MoleScreen brain={brain} />);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });

    // when
    fireEvent.mouseEnter(screen.getByRole("status"));
    fireEvent.mouseLeave(screen.getByRole("status"));

    // then
    expect(sent).toEqual([{ type: "cardHover", entering: true }, { type: "cardHover", entering: false }]);
  });

  it("core가같은카드의닫을시간을없앴다가다시주면_그동안닫지않고새로받은때부터재는지", async () => {
    // given
    const { brain, sent, reply } = fakeBrain();
    render(<MoleScreen brain={brain} />);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });
    wait(2000);

    // when
    await reply({ card: cardView({ id: 7, closeAfterMs: null }), effects: [] });
    wait(10_000);
    await reply({ card: cardView({ id: 7, closeAfterMs: 3000 }), effects: [] });
    wait(2999);
    const before = [...sent];
    wait(1);

    // then
    expect(before).toEqual([]);
    expect(sent).toEqual([{ type: "cardExpired", id: 7 }]);
  });

  it("앱이숨김안내가끝났다고알리면_core에알리는지", () => {
    // given: U9-B-01. 거둘 카드인지는 core가 정한다
    const desktop = fakeDesktop();
    const { brain, sent } = fakeBrain();
    render(<MoleScreen desktop={desktop} brain={brain} />);

    // when
    act(() => desktop.send("mole-hiding-ended", null));

    // then
    expect(sent).toEqual([{ type: "hidingEnded" }]);
  });

  it("카드버튼이나카드를누르면_몇번째인지core에알리고창끌기는시작하지않는지", async () => {
    // given
    const desktop = fakeDesktop();
    const { brain, sent, reply } = fakeBrain();
    render(<MoleScreen desktop={desktop} brain={brain} />);
    await reply({ card: cardView({ id: 2, buttons: ["로그인", "닫기"], pressOpensQuick: true, title: "✓ 저장됨" }), effects: [] });

    // when
    fireEvent.click(screen.getByRole("button", { name: "닫기" }));
    const pressable = screen.getByRole("button", { name: /저장됨/ });
    fireEvent.mouseDown(pressable, { button: 0 });
    fireEvent.click(pressable);

    // then
    expect(sent).toEqual([
      { type: "cardButtonPressed", id: 2, index: 1 },
      { type: "cardPressed", id: 2 },
    ]);
    expect(desktop.startDragging).not.toHaveBeenCalled();
  });

  it("앱소식이오면_core소식으로바꿔보내고듣기를건뒤준비됐다고알리는지", () => {
    // given
    const desktop = fakeDesktop();
    const { brain, sent } = fakeBrain();
    render(<MoleScreen desktop={desktop} brain={brain} />);

    // when
    act(() => desktop.send("clipboard-link", "https://a.test/x"));
    act(() => desktop.send("shortcut-failed", "이미 쓰는 중"));
    act(() => desktop.send("autostart-enabled", null));
    act(() => desktop.send("mole-hiding", null));

    // then
    expect(sent).toEqual([
      { type: "clipboardLink", link: "https://a.test/x" },
      { type: "shortcutFailed", reason: "이미 쓰는 중" },
      { type: "autostartEnabled" },
      { type: "hiding" },
    ]);
    expect(desktop.ready).toHaveBeenCalledTimes(1);
  });

  it("core가담기를시키면_저장통로로넘기고결과를core에알리는지", async () => {
    // given: COM-003 규칙 8
    const { brain, sent, reply } = fakeBrain();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => done({ saved: 1 }));
    render(<MoleScreen brain={brain} relay={relay} />);

    // when
    await reply({ card: null, effects: [{ kind: "saveText", text: "https://a.test/x" }] });

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "text", text: "https://a.test/x" });
    expect(sent).toEqual([{ type: "dropFinished", saved: 1, already: 0, inTrash: 0, alreadyNumbers: [], failures: [] }]);
  });

  it("core가빠른창을열라하면_앱에빠른창열기를보내는지", async () => {
    // given
    const desktop = fakeDesktop();
    const { brain, reply } = fakeBrain();
    render(<MoleScreen desktop={desktop} brain={brain} />);

    // when
    await reply({ card: null, effects: [{ kind: "openQuick" }] });

    // then
    expect(desktop.openQuick).toHaveBeenCalledTimes(1);
  });

  it("파일을끌어오면_만세하고core에알리고나가면그만두는지", () => {
    // given
    const { brain, sent } = fakeBrain();
    const { container } = render(<MoleScreen brain={brain} />);

    // when
    fireEvent.dragEnter(burrow(), drag(["Files"]));
    wait(10);
    const cheered = cheering(container);
    fireEvent.dragLeave(burrow());

    // then
    expect(cheered).toBe(true);
    expect(sent).toEqual([{ type: "dragEntered" }, { type: "dragLeft" }]);
  });

  it("저장통로가있을때_파일을놓으면_저장중을알리고넘긴뒤결과를알리는지", async () => {
    // given: DSK-002 규칙 3·7
    const { brain, sent } = fakeBrain();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => done({ saved: 1, already: 1, alreadyNumbers: [6] }));
    render(<MoleScreen brain={brain} relay={relay} />);
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.png")];

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, files));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "files", files });
    expect(sent).toEqual([
      { type: "dropSaving" },
      { type: "dropFinished", saved: 1, already: 1, inTrash: 0, alreadyNumbers: [6], failures: [] },
    ]);
  });

  it("파일25개를놓았을때_앞20개만넘기면_나머지수를결과와함께알리는지", async () => {
    // given: DSK-002 규칙 13, 값 한 번에 놓는 항목 수 20개
    const { brain, sent } = fakeBrain();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => done({ saved: 20 }));
    render(<MoleScreen brain={brain} relay={relay} />);
    const files = Array.from({ length: 25 }, (_, index) => new File(["a"], `${index}.pdf`));

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, files));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "files", files: files.slice(0, 20) });
    expect(sent).toEqual([
      { type: "dropSaving" },
      { type: "dropFinished", saved: 20, already: 0, inTrash: 0, alreadyNumbers: [], failures: [], skipped: 5 },
    ]);
  });

  it("파일20개를놓았을때_넘기면_모두넘기고나머지를알리지않는지", async () => {
    // given: DSK-002 규칙 13 경계
    const { brain, sent } = fakeBrain();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => done({ saved: 20 }));
    render(<MoleScreen brain={brain} relay={relay} />);
    const files = Array.from({ length: 20 }, (_, index) => new File(["a"], `${index}.pdf`));

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, files));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "files", files });
    expect(sent.at(-1)).toEqual({ type: "dropFinished", saved: 20, already: 0, inTrash: 0, alreadyNumbers: [], failures: [] });
  });

  it("링크를놓으면_첫링크를글로넘기고받는쪽이없으면받을수없음을알리는지", async () => {
    // given: DSK-002 규칙 11
    const { brain, sent } = fakeBrain();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({ kind: "unavailable" }));
    render(<MoleScreen brain={brain} relay={relay} />);

    // when
    fireEvent.drop(burrow(), drag(["text/uri-list"], { "text/uri-list": "https://example.com/a\nhttps://example.com/b" }));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "text", text: "https://example.com/a" });
    expect(sent).toEqual([{ type: "dropSaving" }, { type: "dropUnavailable" }]);
  });

  it("데스크톱앱에서_두더지밖을누르면_창끌기를시작하고두더지를누르면빠른창을열고닫게하는지", () => {
    // given
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    fireEvent.mouseDown(burrow().querySelector(".gt-burrow-ground")!, { button: 0 });
    fireEvent.click(screen.getByRole("button", { name: "두더지 누르기" }));

    // then
    expect(desktop.startDragging).toHaveBeenCalledTimes(1);
    expect(desktop.toggleQuick).toHaveBeenCalledTimes(1);
  });

  it("데스크톱앱에서_카드가뜨고닫히면_앱에알리는지", async () => {
    // given: 카드가 떠 있는 동안만 카드 자리에서 클릭을 받는다(card.rs)
    const desktop = fakeDesktop();
    const { brain, reply } = fakeBrain();
    render(<MoleScreen desktop={desktop} brain={brain} />);

    // when
    await reply({ card: cardView(), effects: [] });
    await reply({ card: null, effects: [] });

    // then
    expect(desktop.cardChanged.mock.calls.map(([open]) => open)).toEqual([false, true, false]);
  });

  it("앱이카드를오른쪽에열었다고알리면_카드를두더지오른쪽에두는지", () => {
    // given
    const desktop = fakeDesktop();
    const { container } = render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("mole-card-side", "right"));

    // then
    expect(container.querySelector(".gt-desktop-mole")?.getAttribute("data-card-side")).toBe("right");
  });
});
