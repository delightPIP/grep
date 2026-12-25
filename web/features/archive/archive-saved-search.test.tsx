// 보관함 머리줄의 `이 찾기 저장`·`저장한 찾기`·`지우기`(U5-B-02, ARC-012 규칙 10·11).
import { cleanup, fireEvent, screen, within } from "@testing-library/react";
import { afterEach, describe, expect, it } from "vitest";
import type { ArchiveFilter, ArchiveState, SavedSearchEntry } from "../../support/view-state";
import { ARCHIVE, current, DEFAULT_WIDTH, navItem, renderView, setWidth } from "../logged-in/screens-test-support";

afterEach(() => {
  cleanup();
  setWidth(DEFAULT_WIDTH);
});

const QUERY = "텀블러 캠페인";
const SAVED: SavedSearchEntry[] = [{ query: QUERY, count: 4 }];

function openArchive(savedSearches: SavedSearchEntry[], filter: ArchiveFilter = { kind: "all" }) {
  const archive: ArchiveState = { ...ARCHIVE, savedSearches, filter };
  setWidth(800);
  const view = renderView({ archive });
  fireEvent.click(navItem("보관함"));

  /** 마지막으로 고른 거르기를 코어처럼 상태로 돌려준다. */
  const settle = (next: Partial<ArchiveState> = {}) =>
    view.rerender({ archive: { ...archive, filter: view.onArchiveSelect.mock.lastCall![0], ...next } });

  return {
    ...view,
    settle,
    search(text: string) {
      const box = screen.getByRole("textbox", { name: "보관함에서 찾기" });
      fireEvent.change(box, { target: { value: text } });
      fireEvent.keyDown(box, { key: "Enter" });
      settle();
    },
    openSection(name: string) {
      fireEvent.click(screen.getByRole("button", { name }));
      settle();
    },
    goHome() {
      fireEvent.click(screen.getByRole("button", { name: "‹ 보관함" }));
      settle();
    },
  };
}

/** 머리줄에 보이는 저장한 찾기 칸. 셋 가운데 하나만 보여야 한다. */
function shownControls() {
  const region = within(screen.getByRole("region", { name: "보관함" }));
  return {
    save: region.queryByRole("button", { name: "이 찾기 저장" }) !== null,
    saved: region.queryByText("저장한 찾기") !== null,
    remove: region.queryByRole("button", { name: "저장한 찾기 지우기" }) !== null,
  };
}

const ONLY_SAVE = { save: true, saved: false, remove: false };
const ONLY_SAVED = { save: false, saved: true, remove: false };
const ONLY_REMOVE = { save: false, saved: false, remove: true };
const NOTHING = { save: false, saved: false, remove: false };

describe("보관함 저장한 찾기 버튼(U5-B-02, ARC-012 규칙 10·11)", () => {
  it("저장하지않은검색어일때_찾기칸으로찾으면_이찾기저장만두는지", () => {
    // given: 낱말 차례가 다르면 다른 검색어다(규칙 2)
    const { search } = openArchive([{ query: "캠페인 텀블러", count: 4 }]);

    // when
    search(QUERY);

    // then
    expect(shownControls()).toEqual(ONLY_SAVE);
  });

  it.each([4, 0])("이미저장한검색어일때_공백만다르게찾기칸으로찾으면_건수와저장한찾기라고만쓰는지(%i건)", (count) => {
    // given: 0건이라 구역에 없는 것도 저장된 것이다(규칙 12)
    const { search } = openArchive([{ query: QUERY, count }]);

    // when
    search(" 텀블러   캠페인 ");

    // then
    expect(shownControls()).toEqual(ONLY_SAVED);
    expect(screen.getByText(`${count}건`)).toBeTruthy();
  });

  it("저장한찾기가있을때_구역에서그것을열면_지우기만두는지", () => {
    // given
    const { openSection } = openArchive(SAVED);

    // when
    openSection(`${QUERY} 4건`);

    // then
    expect(shownControls()).toEqual(ONLY_REMOVE);
  });

  it("찾기칸으로찾은적이있을때_구역에서같은저장한찾기를열면_지우기만두는지", () => {
    // given
    const { search, goHome, openSection } = openArchive(SAVED);
    search(QUERY);
    goHome();

    // when
    openSection(`${QUERY} 4건`);

    // then
    expect(shownControls()).toEqual(ONLY_REMOVE);
  });

  it("찾기칸으로찾은결과를못받았을때_다시시도를누르면_저장한찾기라고만쓴채인지", () => {
    // given
    const { search, settle } = openArchive(SAVED);
    search(QUERY);
    settle({ items: [], status: "error" });

    // when
    fireEvent.click(screen.getByRole("button", { name: "다시 시도" }));
    settle();

    // then
    expect(shownControls()).toEqual(ONLY_SAVED);
  });

  it("저장한찾기를연채일때_그찾기가지워지면_이찾기저장으로바뀌는지", () => {
    // given
    const { openSection, settle } = openArchive(SAVED);
    openSection(`${QUERY} 4건`);

    // when
    settle({ savedSearches: [] });

    // then
    expect(shownControls()).toEqual(ONLY_SAVE);
  });

  it.each<ArchiveFilter>([
    { kind: "bundle", name: QUERY },
    { kind: "auto", group: "format", value: "link" },
  ])("찾기가아닌조건일때_머리줄을보면_저장한찾기버튼이없는지($kind)", (filter) => {
    // given
    openArchive(SAVED, filter);

    // when
    const controls = shownControls();

    // then
    expect(controls).toEqual(NOTHING);
  });

  it("찾기결과를볼때_이찾기저장을누르면_터미널로옮겨찾아두기를실행하는지", () => {
    // given
    const { search, onSubmit } = openArchive([]);
    search(QUERY);

    // when
    fireEvent.click(screen.getByRole("button", { name: "이 찾기 저장" }));

    // then
    expect(onSubmit.mock.calls).toEqual([[`찾아두기 ${QUERY}`]]);
    expect(current()).toContain("터미널");
  });

  it("저장한찾기를열었을때_지우기를누르면_터미널로옮겨지우기명령을실행하는지", () => {
    // given: 확인(규칙 7)은 터미널이 받는다
    const { openSection, onSubmit } = openArchive(SAVED);
    openSection(`${QUERY} 4건`);

    // when
    fireEvent.click(screen.getByRole("button", { name: "저장한 찾기 지우기" }));

    // then
    expect(onSubmit.mock.calls).toEqual([[`찾아두기 ${QUERY} 지우기`]]);
    expect(current()).toContain("터미널");
  });
});
