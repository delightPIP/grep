import { afterEach, describe, expect, it } from "vitest";
import { guardStrayDrops } from "./stray-drop-guard";

function drag(type: "dragover" | "drop", target: EventTarget, types: string[]) {
  const event = new Event(type, { bubbles: true, cancelable: true });
  const dataTransfer = { types, dropEffect: "copy" };
  Object.defineProperty(event, "dataTransfer", { value: dataTransfer });
  target.dispatchEvent(event);
  return { event, dataTransfer };
}

describe("놓을 곳이 아닌 데 떨어진 것 막기(#333)", () => {
  let stop: (() => void) | null = null;

  afterEach(() => {
    stop?.();
    stop = null;
    document.body.replaceChildren();
  });

  it.each(["dragover", "drop"] as const)("놓을곳이아닌데에파일을끌어왔을때_%s가오면_브라우저가파일을열지않게막는지", (type) => {
    // given
    stop = guardStrayDrops();

    // when
    const { event, dataTransfer } = drag(type, document.body, ["Files"]);

    // then
    expect(event.defaultPrevented).toBe(true);
    expect(dataTransfer.dropEffect).toBe("none");
  });

  it("화면이이미받은끌어오기일때_dragover가오면_놓는효과를그대로두는지", () => {
    // given
    stop = guardStrayDrops();
    const zone = document.body.appendChild(document.createElement("div"));
    zone.addEventListener("dragover", (event) => event.preventDefault());

    // when
    const { dataTransfer } = drag("dragover", zone, ["Files"]);

    // then
    expect(dataTransfer.dropEffect).toBe("copy");
  });

  it("입력칸에글을끌어왔을때_drop이오면_막지않는지", () => {
    // given
    stop = guardStrayDrops();
    const field = document.body.appendChild(document.createElement("input"));

    // when
    const { event } = drag("drop", field, ["text/plain"]);

    // then
    expect(event.defaultPrevented).toBe(false);
  });

  it("입력칸에파일을끌어왔을때_drop이오면_막는지", () => {
    // given
    stop = guardStrayDrops();
    const field = document.body.appendChild(document.createElement("input"));

    // when
    const { event } = drag("drop", field, ["Files"]);

    // then
    expect(event.defaultPrevented).toBe(true);
  });

  it("막기를그만뒀을때_파일을놓으면_더막지않는지", () => {
    // given
    guardStrayDrops()();

    // when
    const { event } = drag("drop", document.body, ["Files"]);

    // then
    expect(event.defaultPrevented).toBe(false);
  });
});
