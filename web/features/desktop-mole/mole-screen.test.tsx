import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { DesktopBridge } from "./desktop-bridge";
import type { DropItem, DropResult } from "./drop-relay";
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

function fakeControl() {
  const listeners = new Set<(message: unknown) => void>();
  return {
    listen: (listener: (message: unknown) => void) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    send: (message: unknown) => listeners.forEach((listener) => listener(message)),
  };
}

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

describe("데스크톱 두더지 화면(DSK-001·002, COM-003, #140)", () => {
  it("평소에는_카드없이두더지만보이는지", () => {
    // given / when
    render(<MoleScreen />);

    // then
    expect(card()).toBeNull();
  });

  it("마우스를두더지땅굴에올리면_단축키카드를보이고내리면닫는지", () => {
    // given
    render(<MoleScreen />);

    // when
    fireEvent.mouseEnter(burrow());
    const shown = card();
    fireEvent.mouseLeave(burrow());

    // then
    expect(shown).toBe("누르기 열기 · Ctrl Shift G끌어다 놓기 저장");
    expect(card()).toBeNull();
  });

  it("파일을끌어올때_들어오면_만세하고놓으면저장형식을알리는지", () => {
    // given
    const { container } = render(<MoleScreen />);

    // when
    fireEvent.dragEnter(burrow(), drag(["Files"]));
    wait(10);
    const whileOver = card();
    const cheered = cheering(container);

    // then
    expect(whileOver).toBe("놓으면 저장링크 · 글 · 이미지 · PDF · md · docx");
    expect(cheered).toBe(true);
  });

  it("파일두개를놓으면_받음카드를3초보이고닫는지", () => {
    // given
    render(<MoleScreen />);
    fireEvent.dragEnter(burrow(), drag(["Files"]));
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.png")];

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, files));
    const shown = card();
    wait(2999);
    const before = card();
    wait(1);

    // then
    expect(shown).toBe("✓ 받음 2건파일: a.pdf, b.png");
    expect(before).not.toBeNull();
    expect(card()).toBeNull();
  });

  it("링크를놓으면_링크주소를카드에보이는지", () => {
    // given
    render(<MoleScreen />);
    fireEvent.dragEnter(burrow(), drag(["text/uri-list"]));

    // when
    fireEvent.drop(burrow(), drag(["text/uri-list"], { "text/uri-list": "https://example.com/a\nhttps://example.com/b" }));

    // then
    expect(card()).toBe("✓ 받음 1건링크: https://example.com/a");
  });

  it("파일을끌어오다가_밖으로나가면_카드를닫는지", () => {
    // given
    render(<MoleScreen />);
    fireEvent.dragEnter(burrow(), drag(["Files"]));

    // when
    fireEvent.dragLeave(burrow(), drag(["Files"]));

    // then
    expect(card()).toBeNull();
  });

  it("데스크톱앱에서_두더지밖을누르면_창끌기를시작하고두더지를누르면시작하지않는지", () => {
    // given
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    fireEvent.mouseDown(burrow().querySelector(".gt-burrow-ground")!, { button: 0 });
    fireEvent.mouseDown(screen.getByRole("button", { name: "두더지 누르기" }), { button: 0 });

    // then
    expect(desktop.startDragging).toHaveBeenCalledTimes(1);
  });

  it("데스크톱앱이복사한링크를알리면_담기카드를8초보이고닫히면무시한것으로보는지", () => {
    // given: 앱은 알림이 켜져 있고 글 전체가 링크일 때만 알린다(COM-003 규칙 1·3·6)
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("clipboard-link", "https://example.com/a"));
    const shown = card();
    wait(8000);
    const afterTimeout = card();
    act(() => desktop.send("clipboard-link", "https://example.com/a"));

    // then
    expect(shown).toBe("복사한 링크 담기?https://example.com/a담기");
    expect(afterTimeout).toBeNull();
    expect(card()).toBeNull();
  });

  it("복사한링크카드에서담기를누르면_링크를저장하고결과카드를보이는지", async () => {
    // given: 담기를 누를 때만 저장한다(COM-003 규칙 8)
    const desktop = fakeDesktop();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({ kind: "done", saved: 1, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], failures: [] }));
    render(<MoleScreen desktop={desktop} relay={relay} />);
    act(() => desktop.send("clipboard-link", "https://example.com/b"));

    // when
    fireEvent.click(screen.getByRole("button", { name: "담기" }));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "text", text: "https://example.com/b" });
    expect(card()).toBe("✓ 저장됨  1건  요약 생성 중→ 누르면 그렙 열기 · 3초 뒤 닫힘");
  });

  it("빠른창이자료수를알려왔을때_마우스를올리면_자료수와고른수와단축키를보이는지", () => {
    // given: DSK-001 규칙 9
    const control = fakeControl();
    render(<MoleScreen control={control} />);
    act(() => control.send({ type: "status", itemCount: 34, selectionCount: 2 }));

    // when
    fireEvent.mouseEnter(burrow());

    // then
    expect(card()).toBe("그렙  자료 34 · 선택 2누르기 열기 · Ctrl Shift G끌어다 놓기 저장");
  });

  it("저장통로가있을때_파일두개를놓으면_저장중뒤저장됨카드를3초보이는지", async () => {
    // given: 빠른 창 코어가 두 건을 저장했다(DSK-002 규칙 3·7)
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({ kind: "done", saved: 1, already: 1, inTrash: 0, failed: 0, alreadyNumbers: [6], failures: [] }));
    render(<MoleScreen relay={relay} />);
    fireEvent.dragEnter(burrow(), drag(["Files"]));
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.png")];

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, files));
    const whileSaving = card();
    await act(async () => {});
    const afterSave = card();
    wait(3000);

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "files", files });
    expect(whileSaving).toBe("저장 중…");
    expect(afterSave).toBe("✓ 저장됨  1건  요약 생성 중! 이미 저장됨 → 6번 (새로 만들지 않음)→ 누르면 그렙 열기 · 3초 뒤 닫힘");
    expect(card()).toBeNull();
  });

  it("저장통로가있을때_링크를놓으면_첫링크를글로넘기는지", async () => {
    // given
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({ kind: "done", saved: 1, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], failures: [] }));
    render(<MoleScreen relay={relay} />);

    // when
    fireEvent.drop(burrow(), drag(["text/uri-list"], { "text/uri-list": "https://example.com/a\nhttps://example.com/b" }));
    await act(async () => {});

    // then
    expect(relay).toHaveBeenCalledWith({ kind: "text", text: "https://example.com/a" });
  });

  it("저장에실패한것이있을때_놓으면_오류카드를누를때까지남기는지", async () => {
    // given: ✗ 줄이 있는 카드는 저절로 닫지 않는다(DSK-002 규칙 8)
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({
      kind: "done", saved: 1, already: 0, inTrash: 0, failed: 1, alreadyNumbers: [], failures: [{ kind: "unsupportedFormat", fileExtension: "exe" }],
    }));
    render(<MoleScreen relay={relay} />);

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, [new File(["a"], "a.pdf"), new File(["b"], "b.exe")]));
    await act(async () => {});
    wait(10000);
    const stillShown = card();
    fireEvent.click(screen.getByRole("button", { name: "닫기" }));

    // then
    expect(stillShown).toBe("✗ 저장 안 됨: 받지 않는 형식 (.exe)✓ 저장됨  1건닫기");
    expect(card()).toBeNull();
  });

  it("빠른창이받지못할때_놓으면_로그인필요카드와로그인버튼으로빠른창을여는지", async () => {
    // given: 빠른 창이 로그인 전이라 받는 쪽이 없다(DSK-002 규칙 11)
    const desktop = fakeDesktop();
    const relay = vi.fn(async (_item: DropItem): Promise<DropResult> => ({ kind: "unavailable" }));
    render(<MoleScreen desktop={desktop} relay={relay} />);

    // when
    fireEvent.drop(burrow(), drag(["text/plain"], { "text/plain": "메모" }));
    await act(async () => {});
    const shown = card();
    fireEvent.click(screen.getByRole("button", { name: "로그인" }));

    // then
    expect(shown).toBe("✗ 저장 안 됨: 로그인 필요  두더지를 눌러 로그인로그인닫기");
    expect(desktop.openQuick).toHaveBeenCalledTimes(1);
  });

  it("데스크톱앱에서_두더지를누르면_빠른창을열고닫게하는지", () => {
    // given: 두더지를 누르면 빠른 창이 열리고, 다시 누르면 닫힌다(DSK-003 규칙 1)
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    fireEvent.click(screen.getByRole("button", { name: "두더지 누르기" }));

    // then
    expect(desktop.toggleQuick).toHaveBeenCalledTimes(1);
  });

  it("데스크톱앱이단축키등록실패를보내면_오류카드를보이는지", () => {
    // given
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("shortcut-failed", "이미 쓰는 중"));

    // then
    expect(card()).toBe("✗ 단축키를 쓰지 못함이미 쓰는 중");
  });

  it("데스크톱앱에서_두더지화면이뜨면_앱에준비됐다고알리는지", () => {
    // given
    const desktop = fakeDesktop();

    // when
    render(<MoleScreen desktop={desktop} />);

    // then
    expect(desktop.ready).toHaveBeenCalledTimes(1);
  });

  it("앱이처음실행에서켤때시작을켰다고알리면_닫기를누를때까지안내카드를두는지", () => {
    // given: DSK-001 규칙 8. 설치 화면 체크가 없을 때 처음 실행 카드로 한 번 알린다
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("autostart-enabled", null));
    wait(60_000);
    const shown = card();
    fireEvent.click(screen.getByRole("button", { name: "닫기" }));

    // then
    expect(shown).toBe("컴퓨터 켤 때 시작함트레이 메뉴에서 끌 수 있다닫기");
    expect(card()).toBeNull();
  });

  it("앱이1시간숨긴다고알리면_숨김안내카드를보이는지", () => {
    // given: DSK-001 규칙 11
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("mole-hiding", null));

    // then
    expect(card()).toBe("· 두더지 숨김  1시간 뒤 다시 뜸  숨긴 동안에도 Ctrl+Shift+G로 빠른 창");
  });

  it("데스크톱앱에서_카드가뜨고닫히면_앱에알려창을넓히고줄이게하는지", () => {
    // given: 평소 창은 두더지만큼이다. 카드가 뜰 때만 옆으로 넓힌다(DSK-001 값)
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    fireEvent.mouseEnter(burrow());
    fireEvent.mouseLeave(burrow());
    // 나감은 창이 다 그려질 때(0.3초)까지 미루고, 줄이기는 카드를 지운 화면이 그려진 뒤(0.08초)에 보낸다
    wait(300);
    wait(80);

    // then
    expect(desktop.cardChanged.mock.calls.map(([open]) => open)).toEqual([false, true, false]);
  });

  it("데스크톱앱에서_창이넓어지는사이마우스가나갔다들어오면_카드를닫지않는지", () => {
    // given: 창을 넓힌 직후 웹 화면이 다시 그려지는 사이 두더지가 마우스 밑에서 비켜나 나감·들어옴이 잡힌다
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    fireEvent.mouseEnter(burrow());
    wait(50);
    fireEvent.mouseLeave(burrow());
    wait(50);
    fireEvent.mouseEnter(burrow());
    wait(300);

    // then
    expect(card()).not.toBeNull();
    expect(desktop.cardChanged.mock.calls.map(([open]) => open)).toEqual([false, true]);
  });

  it("앱이카드를오른쪽에열었다고알리면_카드를두더지오른쪽에두는지", () => {
    // given: 두더지가 화면 왼쪽 끝이면 왼쪽에 자리가 없다
    const desktop = fakeDesktop();
    const { container } = render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("mole-card-side", "right"));

    // then
    expect(container.querySelector(".gt-desktop-mole")?.getAttribute("data-card-side")).toBe("right");
  });

  it("이미저장한링크를복사했을때_앱이알리면_담기카드를띄우지않는지", async () => {
    // given: COM-003 규칙 5
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} lookupLink={async () => "saved"} />);

    // when
    await act(async () => desktop.send("clipboard-link", "https://example.com/saved"));

    // then
    expect(card()).toBeNull();
  });

  it("저장하지않았거나확인못한링크를복사했을때_앱이알리면_담기카드를띄우는지", async () => {
    // given: 확인을 못 하면(오프라인·로그인 전) 묻는다. 담기를 누르면 일반 저장이 이미 저장됨을 알린다
    const desktop = fakeDesktop();
    const lookupLink = vi.fn().mockResolvedValueOnce("notSaved").mockResolvedValueOnce("unknown");
    render(<MoleScreen desktop={desktop} lookupLink={lookupLink} />);

    // when
    await act(async () => desktop.send("clipboard-link", "https://example.com/new"));
    const first = card();
    await act(async () => desktop.send("clipboard-link", "https://example.com/unknown"));

    // then
    expect(first).toContain("https://example.com/new");
    expect(card()).toContain("https://example.com/unknown");
  });

  function relayWith(result: Partial<Extract<DropResult, { kind: "done" }>>) {
    return vi.fn(async (_item: DropItem): Promise<DropResult> => ({
      kind: "done", saved: 0, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], failures: [], ...result,
    }));
  }

  it("놓은것이모두받지않는형식일때_놓으면_받지않는형식카드를3초보이는지", async () => {
    // given: DSK-002 문구 `받지 않는 형식`(✗가 없어 저절로 닫힌다)
    render(<MoleScreen relay={relayWith({ failed: 2, failures: [{ kind: "unsupportedFormat", fileExtension: "zip" }, { kind: "unsupportedFormat", fileExtension: "exe" }] })} />);

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, [new File(["a"], "a.zip"), new File(["b"], "b.exe")]));
    await act(async () => {});
    const shown = card();
    wait(3000);

    // then
    expect(shown).toBe("받지 않는 형식");
    expect(card()).toBeNull();
  });

  it("연결이없어실패했을때_놓으면_연결없음카드를닫기까지남기는지", async () => {
    // given
    render(<MoleScreen relay={relayWith({ failed: 1, failures: [{ kind: "disconnected" }] })} />);

    // when
    fireEvent.drop(burrow(), drag(["text/plain"], { "text/plain": "메모" }));
    await act(async () => {});
    wait(10000);

    // then
    expect(card()).toBe("✗ 저장 안 됨: 연결 없음닫기");
  });

  it("모두이미저장한자료일때_놓으면_이미저장됨과번호를보이는지", async () => {
    // given: COM-001
    render(<MoleScreen relay={relayWith({ already: 2, alreadyNumbers: [3, 5] })} />);

    // when
    fireEvent.drop(burrow(), drag(["Files"], {}, [new File(["a"], "a.pdf"), new File(["b"], "b.pdf")]));
    await act(async () => {});

    // then
    expect(card()).toBe("! 이미 저장됨 → 3번, 5번 (새로 만들지 않음)");
  });

  it("저장됨카드를누르면_빠른창을열고창끌기는시작하지않는지", async () => {
    // given: `→ 누르면 그렙 열기`
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} relay={relayWith({ saved: 1 })} />);
    fireEvent.drop(burrow(), drag(["text/plain"], { "text/plain": "메모" }));
    await act(async () => {});
    const pressable = screen.getByRole("button", { name: /저장됨/ });

    // when
    fireEvent.mouseDown(pressable, { button: 0 });
    fireEvent.click(pressable);

    // then
    expect(desktop.openQuick).toHaveBeenCalledTimes(1);
    expect(desktop.startDragging).not.toHaveBeenCalled();
  });
});
