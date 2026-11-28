import { afterEach, describe, expect, it, vi } from "vitest";
import { listenQuickEscape } from "./quick-control";

let stop: (() => void) | null = null;

afterEach(() => {
  stop?.();
  stop = null;
});

function press(init: KeyboardEventInit, prevent = false) {
  const event = new KeyboardEvent("keydown", { bubbles: true, cancelable: true, ...init });
  if (prevent) event.preventDefault();
  document.body.dispatchEvent(event);
}

describe("빠른 창 Esc로 닫기(DSK-003 규칙 3)", () => {
  it("아무도처리하지않은Esc를누르면_빠른창닫기를알리는지", () => {
    // given
    const post = vi.fn();
    stop = listenQuickEscape({ post });

    // when
    press({ key: "Escape" });

    // then
    expect(post).toHaveBeenCalledWith({ type: "hide-quick" });
  });

  it("고치기칸처럼이미처리한Esc나한글조합중이면_알리지않는지", () => {
    // given
    const post = vi.fn();
    stop = listenQuickEscape({ post });

    // when
    press({ key: "Escape" }, true);
    press({ key: "Escape", isComposing: true });
    press({ key: "Enter" });

    // then
    expect(post).not.toHaveBeenCalled();
  });
});
