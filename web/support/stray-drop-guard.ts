// 놓을 곳이 아닌 데 떨어진 파일·링크를 브라우저가 열어 앱을 떠나지 않게 막는다.

const isTextField = (target: EventTarget | null) =>
  target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement;

/**
 * 화면이 받지 않은 끌어 놓기의 기본 동작(그 파일이나 주소로 이동)을 창에서 막는다. 돌려주는 함수를 부르면 그만둔다.
 * 화면이 이미 받은 것(터미널의 놓으면 저장)은 그대로 두고, 입력 칸에 글을 끌어 넣는 것도 막지 않는다.
 */
export function guardStrayDrops(target: Window = window): () => void {
  const block = (event: DragEvent) => {
    if (event.defaultPrevented) return;
    const carriesFiles = Array.from(event.dataTransfer?.types ?? []).includes("Files");
    if (!carriesFiles && isTextField(event.target)) return;
    event.preventDefault();
    // 놓을 수 없는 곳이라고 커서로 알린다.
    if (event.dataTransfer) event.dataTransfer.dropEffect = "none";
  };
  target.addEventListener("dragover", block);
  target.addEventListener("drop", block);
  return () => {
    target.removeEventListener("dragover", block);
    target.removeEventListener("drop", block);
  };
}
