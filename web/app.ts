// 앱 진입점. 피처 뷰와 브라우저 포트 처리(로그인·HTTP·클립보드·파일·기록)를 앱 채널에 등록한다. 조립은 Swift `GrepAppRoot`가 한다.
import { terminalView } from "./features/logged-in/adapter";
import { loggedOutView } from "./features/logged-out/adapter";
import { broadcastRelayChannel } from "./features/desktop-mole/drop-relay";
import { broadcastControlChannel, listenQuickEscape } from "./features/desktop-mole/quick-control";
import { broadcastMoleChannel, MoleBrainHost } from "./features/desktop-mole/mole-brain";
import { authServiceShell } from "./auth/auth-shell";
import { createBrowserAuthService } from "./auth/supabase-auth";
import { startWithChannel } from "./support/app-channel";
import { browserClipboard } from "./support/browser-clipboard";
import { BrowserFilePort } from "./support/browser-file-port";
import { fetchHTTPTransport } from "./support/fetch-transport";
import { localHistoryStore } from "./support/local-history-store";
import { guardStrayDrops } from "./support/stray-drop-guard";
import { applyStoredTheme } from "./support/theme-store";

// Wasm을 받기 전에 적용해 로그인 화면이 다른 테마로 잠깐 보이지 않게 한다(COM-012 규칙 4).
applyStoredTheme();

// 보관함·설정·사이드바·로그인 화면처럼 놓을 곳이 아닌 데 파일을 놓아도 브라우저가 그 파일을 열지 않게 한다.
guardStrayDrops();

// 데스크톱 빠른 창에서 아무도 처리하지 않은 Esc는 창 닫기로 두더지 창에 알린다(DSK-003 규칙 3). 브라우저에서는 받는 쪽이 없다.
const desktopControl = broadcastControlChannel();
listenQuickEscape(desktopControl);

const files = new BrowserFilePort();
// 두더지 창이 보낸 소식을 core가 판단해 돌려준다(ADR-0020). 브라우저에서는 보낼 두더지 창이 없다.
let moleBrain: MoleBrainHost | null = null;

try {
  await startWithChannel(
    {
      LoggedOut: loggedOutView,
      Terminal: terminalView({
        files,
        // 데스크톱 두더지 창이 놓은 것을 넘기는 통로(ADR-0019). 브라우저에서는 보낼 쪽이 없어 쓰이지 않는다.
        dropChannel: broadcastRelayChannel(),
        onStatus: (status) => moleBrain?.statusChanged(status),
      }),
      // 보관함·설정 탭은 터미널 뷰가 제 자리(`TerminalSlot`)의 상태를 함께 그린다.
    },
    (exports, host) => {
      const brain = new MoleBrainHost(broadcastMoleChannel(), (event) => exports.moleHandle(event));
      exports.moleConnect({ send: (output: string) => brain.deliver(output) });
      brain.announce();
      moleBrain = brain;
      exports.startGrepApp(host);
    },
    {
      AuthService: authServiceShell(createBrowserAuthService()),
      // 비어 있으면 같은 출처로 부른다(서버가 웹을 함께 내보낼 때, ADR-0016).
      HTTPTransport: fetchHTTPTransport(import.meta.env.VITE_API_BASE_URL ?? ""),
      ClipboardPort: browserClipboard,
      FilePort: files,
      HistoryStore: localHistoryStore,
    },
  );
} catch (error) {
  console.error("그렙 화면 시작 실패", error);
  const root = document.getElementById("app");
  if (root) {
    root.textContent = "";
    const box = document.createElement("div");
    box.className = "gt-boot";
    box.setAttribute("role", "alert");
    const text = document.createElement("p");
    text.textContent = "화면을 불러오지 못했습니다";
    const button = document.createElement("button");
    button.type = "button";
    button.className = "gt-chip";
    button.textContent = "새로고침";
    button.addEventListener("click", () => window.location.reload());
    box.append(text, button);
    root.append(box);
  }
}
