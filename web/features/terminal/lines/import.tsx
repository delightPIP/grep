// 가져오기 줄 렌더러.
import { megabytes } from "../format/size";
import { CommandChip, Plain, useLimits } from "../parts";
import { Line } from "../../../ui/grep";

type ImportFinishedLinesProps = { saved: number; skipped: number; failed: number; overLimit: number; failedUrls: string[] };

/**
 * commands 6절 가져오기 끝. 실패 링크는 줄마다(시안 Import ③).
 * overLimit 문구는 정책에 없어 개발 제안을 통합 세션이 승인했다(#127). commands.md에는 통합 PR에서 적는다.
 */
export function ImportFinishedLines({ saved, skipped, failed, overLimit, failedUrls }: ImportFinishedLinesProps) {
  const { importMax } = useLimits();
  return (
    <>
      <Line tone="ok">{`저장 ${saved}건 · 건너뜀 ${skipped}건 (이미 저장됨) · 실패 ${failed}건`}</Line>
      {failedUrls.map((url) => (
        <Plain key={url} dim>{`  실패: ${url}`}</Plain>
      ))}
      {overLimit > 0 && (
        <Line tone="warn">
          {`${importMax}건 넘어 안 가져옴 ${overLimit}건  → 나눠서 다시: `}
          <CommandChip command="가져오기" />
        </Line>
      )}
    </>
  );
}

/** COM-005 값: 북마크 파일 크기 상한을 넘어 가져오기를 시작하지 않았다. */
export function ImportTooLargeLine({ bytes, limitMegabytes }: { bytes: number; limitMegabytes: number }) {
  return (
    <Line tone="error">
      {`가져오기 안 됨: ${limitMegabytes}MB 넘음 (${megabytes(bytes)})  → 나눠서 다시: `}
      <CommandChip command="가져오기" />
    </Line>
  );
}
