// 데스크톱 상주 두더지 창의 진입점(#140). Wasm 코어는 싣지 않는다. 두더지를 그리고, 판단은 빠른 창 core에 묻는다(ADR-0020).
import { createRoot } from "react-dom/client";
import { createBrowserAuthService } from "./auth/supabase-auth";
import { tauriDesktopBridge } from "./features/desktop-mole/desktop-bridge";
import { broadcastRelayChannel, requestSave } from "./features/desktop-mole/drop-relay";
import { broadcastControlChannel, type ControlMessage } from "./features/desktop-mole/quick-control";
import { createLinkLookup } from "./features/desktop-mole/link-lookup";
import { broadcastMoleChannel, relayMoleBrain } from "./features/desktop-mole/mole-brain";
import { MoleScreen } from "./features/desktop-mole/mole-screen";

const root = document.getElementById("mole");
const desktop = tauriDesktopBridge();
// 데스크톱 앱 안에서만 놓은 것을 빠른 창 코어로 넘겨 저장한다(ADR-0019).
const channel = desktop ? broadcastRelayChannel() : null;
// 빠른 창이 아무도 처리하지 않은 Esc를 알리면 앱에 전해 빠른 창을 닫는다(DSK-003 규칙 3).
const control = desktop ? broadcastControlChannel() : null;
control?.listen((message) => {
  if ((message as ControlMessage)?.type === "hide-quick") desktop?.hideQuick();
});
// 복사한 링크를 묻기 전에 이미 저장했는지 본다(COM-003 규칙 5). 같은 출처라 빠른 창의 로그인 세션을 같이 쓴다.
// 두더지 판단은 빠른 창 core가 한다(ADR-0020). 이 창에는 core Wasm을 싣지 않는다.
const brain = desktop ? relayMoleBrain(broadcastMoleChannel()) : null;
const lookupLink = desktop ? createLinkLookup(createBrowserAuthService(), import.meta.env.VITE_API_BASE_URL ?? "") : null;
if (root) {
  createRoot(root).render(
    <MoleScreen
      desktop={desktop}
      brain={brain}
      relay={channel ? (item) => requestSave(channel, item) : null}
      lookupLink={lookupLink}
    />,
  );
}
