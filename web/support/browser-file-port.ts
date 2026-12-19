// 코어 `FilePort`의 브라우저 처리. 코어가 앱 채널로 부른다(ADR-0024). 끌어다 놓은 File을 이름표(id)로 쥐고 있다가 서명 URL로 올린다.
import type { DroppedFile, FilePortShell, FileUploadErrorFailure, ShellResult } from "./generated/view-state";

const fail = (kind: FileUploadErrorFailure["kind"]) => ({ kind: "failure", error: { kind } }) as const;

/**
 * 이 시간 안에 끝나지 않으면 `응답 없음`으로 본다(COM-010).
 * 파일을 보내는 시간까지 포함하므로 API 요청의 10초(`fetch-transport.ts`)보다 길게 둔다.
 * 20MB를 약 2.7Mbps 이상에서 올릴 수 있는 값이다(개발자 결정 2026-11-27).
 */
const UPLOAD_TIMEOUT_MILLIS = 60_000;
const TIMEOUT_ERROR_NAME = "TimeoutError";

/**
 * 코어에 넘기는 크기의 상한. 코어는 크기를 32비트 정수로 읽어, 2GiB 이상을 그대로 주면 놓기 전체를 버린다.
 * 상한으로 넘겨도 올릴 수 있는 크기(COM-004 규칙 8)를 훨씬 넘으므로 `넘음` 안내는 그대로 나온다. 안내에 보이는 크기만 실제보다 작다.
 */
const MAX_REPORTED_SIZE = 2 ** 31 - 1;

export class BrowserFilePort implements FilePortShell {
  #files = new Map<string, File>();
  #heldCount = 0;

  /** 끌어다 놓은 파일을 쥐고, 코어에 넘길 값(이름표·이름·크기)을 돌려준다. 코어가 `release`로 놓게 한다. */
  hold(files: readonly File[]): DroppedFile[] {
    return files.map((file) => {
      this.#heldCount += 1;
      const id = `file-${this.#heldCount}`;
      this.#files.set(id, file);
      return { id, name: file.name, size: Math.min(file.size, MAX_REPORTED_SIZE) };
    });
  }

  async upload(fileId: string, uploadUrl: string): Promise<ShellResult<void, FileUploadErrorFailure>> {
    const file = this.#files.get(fileId);
    if (!file) return fail("missingFile");
    try {
      const response = await fetch(uploadUrl, {
        method: "PUT",
        body: file,
        signal: AbortSignal.timeout(UPLOAD_TIMEOUT_MILLIS),
      });
      return response.ok ? { kind: "success" } : fail("rejected");
    } catch (error) {
      const timedOut = error instanceof DOMException && error.name === TIMEOUT_ERROR_NAME;
      return fail(timedOut ? "timedOut" : "unreachable");
    }
  }

  async readText(fileId: string): Promise<ShellResult<string, FileUploadErrorFailure>> {
    const file = this.#files.get(fileId);
    if (!file) return fail("missingFile");
    try {
      return { kind: "success", value: await file.text() };
    } catch {
      return fail("missingFile");
    }
  }

  async release(fileId: string): Promise<ShellResult<void, FileUploadErrorFailure>> {
    this.#files.delete(fileId);
    return { kind: "success" };
  }
}
