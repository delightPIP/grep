import { act, cleanup, fireEvent, screen, within } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { TerminalLine } from "../../support/view-state";
import { DEFAULT_WIDTH, setWidth, detail, ARCHIVE, renderView, nav, navItem, current, item } from "../logged-in/screens-test-support";
import type { LoggedInViewProps } from "../logged-in/view";

afterEach(() => {
  cleanup();
  setWidth(DEFAULT_WIDTH);
});

const LINK = { kind: "auto", group: "format", value: "link" } as const;
const IMAGE = { kind: "auto", group: "format", value: "image" } as const;
const PICKED = [{ number: 7, title: "자료 7", kind: "file" as const, source: "png" }];

describe("보관함 화면(#168, ARC-007·ARC-011)", () => {
  function openArchive(state: Partial<LoggedInViewProps> = {}, width = 800) {
    setWidth(width);
    const view = renderView({ archive: ARCHIVE, ...state });
    fireEvent.click(navItem("보관함"));
    return view;
  }

  it("보관함을보다터미널로옮겼을때_보관함에다시들어가면_첫쪽을새로받는지", () => {
    // given: 처음 열어 목록을 받았다
    setWidth(800);
    const { onArchiveOpen, rerender } = renderView({ archive: null });
    fireEvent.click(navItem("보관함"));
    rerender({ archive: ARCHIVE });
    fireEvent.click(navItem("터미널"));

    // when
    fireEvent.click(navItem("보관함"));

    // then
    expect(onArchiveOpen).toHaveBeenCalledTimes(2);
  });

  it("보관함을보고있을때_보관함을다시누르면_새로받지않는지", () => {
    // given
    const { onArchiveOpen } = openArchive();

    // when
    fireEvent.click(navItem("보관함"));

    // then: 같은 탭 다시 누르기는 맨 위로 돌아가기다(MOB-001 규칙 8)
    expect(onArchiveOpen).toHaveBeenCalledTimes(1);
  });

  it("터미널에있을때_사이드바에서묶음을고르면_그묶음만한번받는지", () => {
    // given
    setWidth(1200);
    const { onArchiveOpen, onArchiveSelect } = renderView({ archive: ARCHIVE });

    // when
    fireEvent.click(within(nav()!).getByRole("button", { name: /결제/ }));

    // then
    expect(onArchiveSelect).toHaveBeenCalledWith({ kind: "bundle", name: "결제" });
    expect(onArchiveOpen).not.toHaveBeenCalled();
  });

  it("구역을_보면_묶음_저장한찾기_형식_출처_날짜_태그_차례이고_0건_저장한_찾기만_숨는지", () => {
    // given
    openArchive();

    // when
    const region = screen.getByRole("region", { name: "보관함" });
    const groups = within(region).getAllByRole("group").map((group) => group.getAttribute("aria-label"));

    // then
    expect(groups).toEqual(["묶음", "저장한 찾기", "형식", "출처", "날짜", "태그 (AI 추정)"]);
    expect(within(region).getByRole("button", { name: "빈묶음 0건" })).toBeTruthy();
    expect(within(region).queryByRole("button", { name: /없는것/ })).toBeNull();
    expect(within(region).getByRole("button", { name: "직접 넣음 1건" })).toBeTruthy();
    expect(within(region).getByRole("button", { name: "#결제 2건" })).toBeTruthy();
    expect(within(region).getByRole("button", { name: "오늘 3건" })).toBeTruthy();
  });

  it("구역에_들어갔을때_날짜_더하기_줄을_보면_터미널_시점_낱말을_건수_없는_칩으로_차례로_보이는지", () => {
    // given: #278 날짜를 잘게. 낱말은 터미널 `찾기`·`최근`의 시점(F22)과 같다. 2026-11-29 기준이면 지지난 두 달은 9월·8월
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date(2026, 10, 29, 12));
    openArchive({ archive: { ...ARCHIVE, filter: LINK } });
    vi.useRealTimers();

    // when
    const dates = within(screen.getByRole("group", { name: "날짜 더하기" })).getAllByRole("button").map((button) => button.textContent);

    // then
    expect(dates).toEqual(["오늘", "어제", "이번주", "지난주", "이번달", "지난달", "9월", "8월"]);
  });

  it("날짜를_눌렀을때_알림을_보면_그_날짜로_archivePeriod하고_걸린_날짜를_다시_누르면_푸는지", () => {
    // given
    const { onArchivePeriod, rerender } = openArchive({ archive: { ...ARCHIVE, filter: LINK } });

    // when
    fireEvent.click(screen.getByRole("button", { name: "지난주" }));
    rerender({ archive: { ...ARCHIVE, filter: LINK, period: "지난주" } });
    fireEvent.click(screen.getByRole("button", { name: "지난주" }));

    // then
    expect(onArchivePeriod).toHaveBeenNthCalledWith(1, "지난주");
    expect(onArchivePeriod).toHaveBeenNthCalledWith(2, null);
  });

  it("형식과_날짜가_함께_걸렸을때_화면을_보면_목록_머리에_둘을_함께_보이고_날짜가_골라진_것으로_보이는지", () => {
    // given: #278 겹쳐 거르기
    openArchive({ archive: { ...ARCHIVE, filter: LINK, period: "지난주" } }, 1200);

    // when
    const region = screen.getByRole("region", { name: "보관함" });

    // then
    expect(region.textContent).toContain("형식 · 링크 · 지난주");
    expect(screen.getByRole("button", { name: "지난주" }).getAttribute("aria-current")).toBe("true");
  });

  it("구역을_눌렀을때_알림을_보면_그_필터로_archiveSelect하는지", () => {
    // given
    const { onArchiveSelect } = openArchive();

    // when
    fireEvent.click(screen.getByRole("button", { name: "링크 5건" }));
    fireEvent.click(screen.getByRole("button", { name: "토스 4건" }));

    // then
    expect(onArchiveSelect).toHaveBeenNthCalledWith(1, { kind: "auto", group: "format", value: "link" });
    expect(onArchiveSelect).toHaveBeenNthCalledWith(2, { kind: "savedSearch", query: "토스" });
  });

  it("번호를_눌렀을때_명령을_보면_고르기_N을_바로_실행하고_치던_글을_되돌리는지", () => {
    // given
    const { onSubmit, onInputChange } = openArchive({ input: "찾기 결" });

    // when
    fireEvent.click(screen.getByRole("button", { name: "7번 고르기" }));

    // then
    expect(onSubmit).toHaveBeenCalledWith("고르기 7");
    expect(onInputChange).toHaveBeenLastCalledWith("찾기 결");
  });

  it("고른_번호를_다시_눌렀을때_명령을_보면_고르기_빼기_N을_바로_실행하는지", () => {
    // given
    const { onSubmit } = openArchive({ selection: [{ number: 7, title: "자료 7", kind: "text" as const, source: null }] });

    // when
    fireEvent.click(screen.getByRole("button", { name: "7번 선택됨, 선택 빼기" }));

    // then
    expect(onSubmit).toHaveBeenCalledWith("고르기 빼기 7");
  });

  it("보관함에서_연_자료가_없는_번호로_끝났을때_자세히_보기_칸을_보면_여는_중_대신_실패_줄을_보이는지", () => {
    // given
    const { rerender } = openArchive({}, 1200);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));

    // when
    rerender({ archive: ARCHIVE, lines: [{ kind: "prompt", text: "열기 7" }, { kind: "notFound", numbers: [7] }] });

    // then
    const pane = screen.getByRole("region", { name: "자세히 보기 칸" });
    expect(pane.textContent).toContain("없는 번호: 7");
    expect(pane.textContent).not.toContain("여는 중");
  });

  it("보관함에서_연_자료의_처리가_끝났을때_자세히_보기_칸을_보면_출력_줄은_그대로여도_끝난_내용을_그리는지", () => {
    // given: 출력 줄은 연 때 모습으로 남고 코어가 열어 둔 자세히 보기만 새로 준다(ARC-011 규칙 9)
    const waiting = { ...detail(7), item: { ...detail(7).item, status: "processing" as const, listSummary: null } };
    const done = { ...detail(7), handoffSummary: "끝난 요약" };
    const lines: TerminalLine[] = [{ kind: "prompt", text: "열기 7" }, { kind: "itemDetail", detail: waiting }];
    const { rerender } = openArchive({}, 1200);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender({ archive: ARCHIVE, lines, openedDetail: waiting });
    const before = screen.getByRole("region", { name: "자세히 보기 칸" }).textContent;

    // when
    rerender({ archive: ARCHIVE, lines, openedDetail: done });

    // then
    const pane = screen.getByRole("region", { name: "자세히 보기 칸" });
    expect(before).toContain("요약 생성 중");
    expect(pane.textContent).toContain("끝난 요약");
    expect(pane.textContent).not.toContain("요약 생성 중");
  });

  it("보관함에서_다른_자료를_열어_뒀을때_자세히_보기_칸을_보면_누른_자료의_마지막_줄을_그리는지", () => {
    // given: 열어 둔 자세히 보기는 8번이고 지금 누른 것은 7번이다
    const other = { ...detail(8), handoffSummary: "8번 요약" };
    const { rerender } = openArchive({}, 1200);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));

    // when
    rerender({
      archive: ARCHIVE,
      lines: [{ kind: "itemDetail", detail: { ...detail(7), handoffSummary: "7번 요약" } }],
      openedDetail: other,
    });

    // then
    const pane = screen.getByRole("region", { name: "자세히 보기 칸" });
    expect(pane.textContent).toContain("7번 요약");
    expect(pane.textContent).not.toContain("8번 요약");
  });

  it("보관함에서_연_자료의_답이_아직_없을때_자세히_보기_칸을_보면_여는_중인지", () => {
    // given
    const { rerender } = openArchive({}, 1200);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));

    // when
    rerender({ archive: ARCHIVE, lines: [{ kind: "prompt", text: "열기 7" }] });

    // then
    expect(screen.getByRole("region", { name: "자세히 보기 칸" }).textContent).toContain("여는 중");
  });

  it("자세히_보기_칸을_연채_터미널_탭으로_갔을때_Esc를_누르면_숨은_칸이_가로채지_않는지", () => {
    // given: 보관함은 탭을 옮겨도 떼지 않고 숨기기만 한다. 숨은 칸이 Esc를 받으면 빠른 창이 닫히지 않는다(DSK-003 규칙 3)
    const { rerender } = openArchive({}, 1200);
    const opened: Partial<LoggedInViewProps> = {
      archive: ARCHIVE,
      lines: [{ kind: "prompt", text: "열기 7" }, { kind: "itemDetail", detail: detail(7) }],
    };
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender(opened);
    fireEvent.click(navItem("터미널"));
    const escape = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true });

    // when
    document.dispatchEvent(escape);
    fireEvent.click(navItem("보관함"));

    // then
    expect(escape.defaultPrevented).toBe(false);
    expect(screen.getByRole("region", { name: "자세히 보기 칸" })).toBeTruthy();
  });

  it("자세히_보기_칸이_열렸을때_Esc를_누르면_칸만_닫고_다른_곳이_또_받지_않게_처리했다고_표시하는지", () => {
    // given: 데스크톱 빠른 창은 아무도 처리하지 않은 Esc로 창을 닫는다(DSK-003 규칙 3)
    const { rerender } = openArchive({}, 1200);
    const opened: Partial<LoggedInViewProps> = {
      archive: ARCHIVE,
      lines: [{ kind: "prompt", text: "열기 7" }, { kind: "itemDetail", detail: detail(7) }],
    };
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender(opened);
    const escape = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true });

    // when
    document.dispatchEvent(escape);

    // then
    expect(escape.defaultPrevented).toBe(true);
  });

  it("넓은_폭에서_자세히_보기_칸을_닫기나_Esc로_닫았을때_화면을_보면_칸이_사라지고_명령은_남지_않는지", () => {
    // given
    const { onSubmit, rerender } = openArchive({}, 1200);
    const opened: Partial<LoggedInViewProps> = {
      archive: ARCHIVE,
      lines: [{ kind: "prompt", text: "열기 7" }, { kind: "itemDetail", detail: detail(7) }],
    };
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender(opened);

    // when
    fireEvent.click(within(screen.getByRole("region", { name: "자세히 보기 칸" })).getByRole("button", { name: "닫기" }));

    // then
    expect(screen.queryByRole("region", { name: "자세히 보기 칸" })).toBeNull();

    // when
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender(opened);
    fireEvent.keyDown(document, { key: "Escape" });

    // then
    expect(screen.queryByRole("region", { name: "자세히 보기 칸" })).toBeNull();
    expect(onSubmit.mock.calls.map(([command]) => command)).toEqual(["열기 7", "열기 7"]);
  });

  it("넓은_폭에서_제목을_눌렀을때_화면을_보면_열기_N을_실행하고_오른쪽_칸에_자세히_보기를_여는지", () => {
    // given
    const { onSubmit, rerender } = openArchive({}, 1200);

    // when
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    rerender({ archive: ARCHIVE, lines: [{ kind: "prompt", text: "열기 7" }, { kind: "itemDetail", detail: detail(7) }] });

    // then
    expect(onSubmit).toHaveBeenCalledWith("열기 7");
    const pane = screen.getByRole("region", { name: "자세히 보기 칸" });
    expect(within(pane).getByRole("region", { name: "자세히 보기" })).toBeTruthy();
    expect(screen.getByRole("region", { name: "보관함" })).toBeTruthy();
  });

  it("좁은_폭에서_제목을_눌렀을때_화면을_보면_목록_대신_자세히_보기를_열고_보관함으로_돌아가는지", () => {
    // given
    const lines: TerminalLine[] = [{ kind: "itemDetail", detail: detail(7) }];
    openArchive({ lines }, 800);

    // when
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));

    // then
    expect(screen.queryByRole("region", { name: "보관함" })).toBeNull();
    expect(screen.getByRole("region", { name: "자세히 보기" })).toBeTruthy();
    // ARC-011 규칙 14: 버튼 이름은 어느 폭에서나 `닫기`다. 돌아갈 곳 이름을 쓰지 않는다.
    expect(screen.queryByRole("button", { name: "‹ 보관함" })).toBeNull();
    fireEvent.click(screen.getByRole("button", { name: "닫기" }));
    expect(screen.getByRole("region", { name: "보관함" })).toBeTruthy();
  });

  it("좁은_폭에서_자세히_보기를_연_뒤_Esc를_누르면_보관함으로_돌아가고_처리했다고_표시하는지", () => {
    // given: 데스크톱 빠른 창(420px)도 좁은 폭이다. Esc가 창이 아니라 칸을 닫아야 한다(ARC-011 규칙 14, DSK-003 규칙 3)
    const lines: TerminalLine[] = [{ kind: "itemDetail", detail: detail(7) }];
    openArchive({ lines }, 420);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    const escape = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true });

    // when
    act(() => {
      document.dispatchEvent(escape);
    });

    // then
    expect(screen.getByRole("region", { name: "보관함" })).toBeTruthy();
    expect(escape.defaultPrevented).toBe(true);
  });

  it("자세히_보기의_동작을_눌렀을때_화면을_보면_터미널로_옮겨_입력줄에_찍는지", () => {
    // given
    const lines: TerminalLine[] = [{ kind: "itemDetail", detail: detail(7) }];
    const { onInputChange, onSubmit } = openArchive({ lines }, 1200);
    fireEvent.click(screen.getByRole("button", { name: "자료 7" }));
    onSubmit.mockClear();

    // when
    fireEvent.click(within(screen.getByRole("region", { name: "자세히 보기 칸" })).getByRole("button", { name: "버리기 7" }));

    // then
    expect(onInputChange).toHaveBeenLastCalledWith("버리기 7");
    expect(onSubmit).not.toHaveBeenCalled();
    expect(current()).toContain("터미널");
  });

  it("더_보기를_눌렀을때_알림을_보면_archiveMore인지", () => {
    // given
    const { onArchiveMore } = openArchive();

    // when
    fireEvent.click(screen.getByRole("button", { name: "더 보기" }));

    // then
    expect(onArchiveMore).toHaveBeenCalledTimes(1);
  });

  it("불러오는_중이거나_실패했을때_목록을_보면_상태를_알리고_다시_시도하면_다음_쪽을_받는지", () => {
    // given
    const { rerender, onArchiveMore } = openArchive({ archive: { ...ARCHIVE, status: "loading" } });
    expect(screen.getByText("· 불러오는 중")).toBeTruthy();
    expect(screen.queryByRole("button", { name: "더 보기" })).toBeNull();

    // when
    rerender({ archive: { ...ARCHIVE, status: "error" } });
    fireEvent.click(screen.getByRole("button", { name: "다시 시도" }));

    // then
    expect(screen.getByText(/불러오기 안 됨/)).toBeTruthy();
    expect(screen.getAllByRole("button", { name: /^자료 \d$/ })).toHaveLength(2);
    expect(onArchiveMore).toHaveBeenCalledTimes(1);
  });

  it("첫_화면을_보면_머리에_자료_건수와_찾기_칸이_있고_구역_아래_전체_목록이_있는지", () => {
    // given: 시안 10. 자료 건수는 형식 묶음 건수의 합이다(자료마다 형식은 하나, ARC-007 값)
    openArchive();

    // when
    const region = screen.getByRole("region", { name: "보관함" });

    // then
    expect(within(region).getByText("자료 5")).toBeTruthy();
    expect(within(region).getByRole("textbox", { name: "보관함에서 찾기" })).toBeTruthy();
    expect(within(region).queryByRole("button", { name: "‹ 보관함" })).toBeNull();
    expect(within(region).getAllByRole("button", { name: /^자료 \d$/ })).toHaveLength(2);
  });

  it("찾기_칸에_낱말을_치고_엔터를_누르면_그_낱말로_archiveSelect하고_빈칸이면_알리지_않는지", () => {
    // given
    const { onArchiveSelect } = openArchive();
    const box = screen.getByRole("textbox", { name: "보관함에서 찾기" });

    // when
    fireEvent.keyDown(box, { key: "Enter" });
    fireEvent.change(box, { target: { value: " #결제 " } });
    fireEvent.keyDown(box, { key: "Enter" });

    // then
    expect(onArchiveSelect).toHaveBeenCalledTimes(1);
    expect(onArchiveSelect).toHaveBeenCalledWith({ kind: "savedSearch", query: "#결제" });
  });

  it("구역에_들어갔을때_화면을_보면_머리가_보관함으로_돌아가기와_조건_건수이고_첫_화면_구역은_없는지", () => {
    // given
    openArchive({ archive: { ...ARCHIVE, filter: LINK } }, 1200);

    // when
    const region = screen.getByRole("region", { name: "보관함" });

    // then
    expect(within(region).getByRole("button", { name: "‹ 보관함" })).toBeTruthy();
    expect(within(region).getByText("5건")).toBeTruthy();
    expect(within(region).queryByRole("group", { name: "형식" })).toBeNull();
  });

  it("날짜가_걸린_채_보관함으로_돌아가기를_누르면_날짜를_풀고_전체로_archiveSelect하는지", () => {
    // given
    const { onArchivePeriod, onArchiveSelect } = openArchive({ archive: { ...ARCHIVE, filter: LINK, period: "지난주" } });

    // when
    fireEvent.click(screen.getByRole("button", { name: "‹ 보관함" }));

    // then
    expect(onArchivePeriod).toHaveBeenCalledWith(null);
    expect(onArchiveSelect).toHaveBeenCalledWith({ kind: "all" });
  });

  it("묶음이나_저장한_찾기에_들어갔을때_화면을_보면_날짜_더하기_줄이_없는지", () => {
    // given: 날짜는 형식·출처·태그와만 겹쳐 걸린다(#278)
    const { rerender } = openArchive({ archive: { ...ARCHIVE, filter: { kind: "bundle", name: "결제" } } });

    // then
    expect(screen.queryByRole("group", { name: "날짜 더하기" })).toBeNull();

    // when
    rerender({ archive: { ...ARCHIVE, filter: { kind: "savedSearch", query: "토스" } } });

    // then
    expect(screen.queryByRole("group", { name: "날짜 더하기" })).toBeNull();
  });

  it("이미지_형식에_들어갔을때_화면을_보면_격자로_보이고_칸을_누르면_열기_체크하면_고르기를_실행하는지", () => {
    // given
    const { onSubmit } = openArchive({ archive: { ...ARCHIVE, filter: IMAGE } }, 1200);

    // when
    const grid = screen.getByRole("list", { name: "이미지 격자" });
    fireEvent.click(within(grid).getByRole("button", { name: "자료 7" }));
    fireEvent.click(within(grid).getByRole("checkbox", { name: "고르기 6" }));

    // then
    expect(within(grid).getAllByRole("listitem")).toHaveLength(2);
    expect(onSubmit.mock.calls.map(([command]) => command)).toEqual(["열기 7", "고르기 6"]);
  });

  it("미리보기_주소가_있는_칸은_그림을_게으르게_불러오고_없는_칸은_자리표시인지", () => {
    // given: 목록 응답의 previewUrl(#305)
    const items = [item(7, { previewUrl: "https://storage.test/items/7.png?expires=600" }), item(6)];
    openArchive({ archive: { ...ARCHIVE, filter: IMAGE, items } }, 1200);

    // when
    const grid = screen.getByRole("list", { name: "이미지 격자" });
    const image = within(grid).getByRole("img", { name: "자료 7 미리보기" });

    // then
    expect(image.getAttribute("src")).toBe("https://storage.test/items/7.png?expires=600");
    expect(image.getAttribute("loading")).toBe("lazy");
    expect(within(grid).getAllByText("이미지")).toHaveLength(1);
  });

  it("미리보기_그림을_불러오지_못하면_자리표시로_바꾸는지", () => {
    // given: 서명 URL이 만료됐거나 HEIC처럼 브라우저가 못 그리는 그림
    const items = [item(7, { previewUrl: "https://storage.test/items/7.heic?expires=600" })];
    openArchive({ archive: { ...ARCHIVE, filter: IMAGE, items } }, 1200);
    const grid = screen.getByRole("list", { name: "이미지 격자" });

    // when
    fireEvent.error(within(grid).getByRole("img", { name: "자료 7 미리보기" }));

    // then
    expect(within(grid).queryByRole("img", { name: "자료 7 미리보기" })).toBeNull();
    expect(within(grid).getByText("이미지")).toBeTruthy();
  });

  it("고른_칸의_체크를_풀면_고르기_빼기를_실행하는지", () => {
    // given
    const { onSubmit } = openArchive({ archive: { ...ARCHIVE, filter: IMAGE }, selection: PICKED });

    // when
    fireEvent.click(screen.getByRole("checkbox", { name: "고르기 7" }));

    // then
    expect(onSubmit).toHaveBeenCalledWith("고르기 빼기 7");
  });

  it("고른_자료가_있을때_선택_바를_보면_건수와_낱말이_있고_넘기기는_터미널에서_실행하는지", () => {
    // given
    const { onSubmit } = openArchive({ selection: PICKED });

    // when
    const bar = screen.getByRole("region", { name: "선택 바" });
    const text = bar.textContent;
    fireEvent.click(within(bar).getByRole("button", { name: "넘기기" }));

    // then
    expect(text).toContain("선택 1");
    expect(text).toContain("PNG 7");
    expect(onSubmit).toHaveBeenCalledWith("넘기기");
    expect(current()).toContain("터미널");
  });

  it("선택_바에서_모두_해제는_고르기_비우기를_실행하고_묶음은_터미널_입력줄에_찍는지", () => {
    // given
    const { onSubmit, onInputChange } = openArchive({ selection: PICKED });

    // when
    fireEvent.click(within(screen.getByRole("region", { name: "선택 바" })).getByRole("button", { name: "모두 해제" }));

    // then
    expect(onSubmit).toHaveBeenCalledWith("고르기 비우기");

    // when
    fireEvent.click(within(screen.getByRole("region", { name: "선택 바" })).getByRole("button", { name: "묶음 _" }));

    // then
    expect(onInputChange).toHaveBeenLastCalledWith("묶음 ");
    expect(current()).toContain("터미널");
  });

  it("첫_화면에서_휴지통을_누르면_터미널에서_휴지통을_실행하는지", () => {
    // given
    const { onSubmit } = openArchive();

    // when
    fireEvent.click(screen.getByRole("button", { name: "휴지통" }));

    // then
    expect(onSubmit).toHaveBeenCalledWith("휴지통");
    expect(current()).toContain("터미널");
  });
});
