import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { DesktopBridge } from "./desktop-bridge";
import { MoleScreen } from "./mole-screen";

function fakeDesktop() {
  const handlers = new Map<string, (payload: unknown) => void>();
  const bridge = {
    startDragging: vi.fn(),
    listen: (event: string, handler: (payload: unknown) => void) => {
      handlers.set(event, handler);
      return () => handlers.delete(event);
    },
  } satisfies DesktopBridge;
  return { ...bridge, send: (event: string, payload: unknown) => handlers.get(event)?.(payload) };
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
    expect(shown).toBe("Ctrl+Shift+G 빠른 창");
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
    expect(whileOver).toBe("놓으면 저장: 파일");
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

  it("데스크톱앱이복사소식을보내면_담기카드를8초보이고기록하지않음표시면보이지않는지", () => {
    // given
    const desktop = fakeDesktop();
    render(<MoleScreen desktop={desktop} />);

    // when
    act(() => desktop.send("clipboard-changed", { excluded: true }));
    const afterSecret = card();
    act(() => desktop.send("clipboard-changed", { excluded: false }));
    const afterCopy = card();
    wait(8000);

    // then
    expect(afterSecret).toBeNull();
    expect(afterCopy).toBe("복사한 것 담기?담기");
    expect(card()).toBeNull();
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
});
