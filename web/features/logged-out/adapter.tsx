import { featureView } from "../../support/channel-tree";
import { LoggedOutView } from "./view";

/** 어댑터. 앱 채널에서 받은 로그인 화면 상태를 순수 뷰에 넘긴다. Swift 짝: `FeatureLoggedOutWeb`. */
export const loggedOutView = featureView<"LoggedOut">((state, dispatch) => (
  <section id="loggedOut">
    <LoggedOutView {...state} onSignIn={(provider) => dispatch({ kind: "signInTapped", value: provider })} />
  </section>
));
