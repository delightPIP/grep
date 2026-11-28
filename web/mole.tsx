// 데스크톱 상주 두더지 창의 진입점(#140). Wasm 코어는 싣지 않는다. 두더지 그림만 그린다.
import { createRoot } from "react-dom/client";
import { tauriDesktopBridge } from "./features/desktop-mole/desktop-bridge";
import { MoleScreen } from "./features/desktop-mole/mole-screen";

const root = document.getElementById("mole");
if (root) createRoot(root).render(<MoleScreen desktop={tauriDesktopBridge()} />);
