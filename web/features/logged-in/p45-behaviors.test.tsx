// 전체 리뷰 #333 P4·P5 웹 동작 검증 테스트.
import { cleanup, fireEvent, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { ARCHIVE, item, renderView, SETTINGS } from "./screens-test-support";
import { megabytes } from "../terminal/format/size";
import { textTitle } from "../terminal/format/title";

afterEach(cleanup);

describe("웹 P4·P5 동작 검증", () => {
  it("20.04MB파일크기를_표시할때_올림으로20.1MB가나오는지", () => {
    // given: U8-A-09
    const bytes = Math.round(20.04 * 1024 * 1024);

    // when / then
    expect(megabytes(bytes)).toBe("20.1MB");
  });

  it("이모지결합문자가섞인긴글일때_제목을자르면_그래핌클러스터24자로자르는지", () => {
    // given: U8-A-12
    const emoji = "👨‍👩‍👧‍👦";
    const text = `${emoji.repeat(24)}끝`;

    // when / then
    expect(textTitle(text)).toBe(emoji.repeat(24));
  });

  it("연결끊기번호가여럿일때_화면을그리면_연결끊기예시를보이는지", () => {
    // given: U4-B-11
    // when
    renderView({ lines: [{ kind: "oneNumberOnly", command: "plug" }] });

    // then
    expect(screen.getByText(/번호 하나만.*예: 연결 끊기 131/)).toBeTruthy();
  });

  it("본문못가져옴항목이목록에있을때_고치기칩을누르면_입력줄에찍는지", () => {
    // given: U8-B-05·U14-B-07
    const blocked = { ...item(33), status: "blocked" as const };
    const { onInputChange } = renderView({
      lines: [{ kind: "recentList", items: [blocked], hasMore: false, total: 1, period: null }],
    });

    // when
    fireEvent.click(screen.getByRole("button", { name: "고치기 33" }));

    // then
    expect(onInputChange).toHaveBeenCalledWith("고치기 33");
  });

  it("빠른창에서열렸을때_상태줄을보면_Esc닫기를보이는지", () => {
    // given: U8-B2-06
    // when
    renderView({ isQuickWindow: true });

    // then
    expect(screen.getByText("Esc")).toBeTruthy();
    expect(screen.getByText("닫기")).toBeTruthy();
  });

  it("설정이불러오기에실패했을때_다시버튼을누르면_설정을다시여는지", () => {
    // given: U16-A-13
    const { onSettingsOpen } = renderView({ settings: { ...SETTINGS, status: "error" } });
    fireEvent.click(screen.getByRole("button", { name: "설정" }));
    onSettingsOpen.mockClear();

    // when
    fireEvent.click(screen.getByRole("button", { name: "다시" }));

    // then
    expect(onSettingsOpen).toHaveBeenCalledTimes(1);
  });

  it("확인대기중에설정의이기기로그아웃을누르면_먼저취소하고로그아웃을보내는지", () => {
    // given: U16-A-01
    const onSubmitPreservingInput = vi.fn();
    renderView({
      lines: [{ kind: "signOutEverywhereConfirm", connectionCount: 1 }],
      settings: SETTINGS,
      onSubmitPreservingInput,
    });
    fireEvent.click(screen.getByRole("button", { name: "설정" }));

    // when
    fireEvent.click(screen.getByRole("button", { name: "로그아웃" }));

    // then
    expect(onSubmitPreservingInput.mock.calls.map(([cmd]) => cmd)).toEqual(["취소", "로그아웃"]);
  });

  it("보관함고르기가실패했을때_실패줄의다시를누르면_그명령을다시실행하는지", () => {
    // given: U16-A-11
    const onSubmitPreservingInput = vi.fn();
    renderView({
      archive: { ...ARCHIVE, pickError: "고르기 7" },
      onSubmitPreservingInput,
    });
    fireEvent.click(screen.getByRole("button", { name: "보관함" }));

    // when
    fireEvent.click(screen.getByRole("button", { name: "다시" }));

    // then
    expect(onSubmitPreservingInput).toHaveBeenCalledWith("고르기 7");
  });

  it("이미지격자에서썸네일로딩이실패했을때_처리상태와태그가보이고다시받기를알리는지", () => {
    // given: U8-B2-05·U16-A-14
    const onArchiveThumbnailFailed = vi.fn();
    const imgItem = {
      ...item(11),
      kind: "file" as const,
      status: "processing" as const,
      tags: ["결제", "영수증"],
      previewUrl: "https://example.com/expired.png",
    };
    renderView({
      archive: {
        ...ARCHIVE,
        filter: { kind: "auto", group: "format", value: "image" },
        items: [imgItem],
      },
      onArchiveThumbnailFailed,
    });
    fireEvent.click(screen.getByRole("button", { name: "보관함" }));

    // when
    fireEvent.error(screen.getByAltText(`${imgItem.title} 미리보기`));

    // then
    expect(screen.getByText("· 요약 생성 중")).toBeTruthy();
    expect(screen.getByText("#결제 #영수증")).toBeTruthy();
    expect(onArchiveThumbnailFailed).toHaveBeenCalledTimes(1);
  });
});
