### ADR-0028 피처 뷰 계약은 라이브러리 `StateViewContract`의 별칭으로 두고, 채널 화면은 범용 클래스를 쓴다
- 상태: 채택
- 날짜: 2026-12-04
- 영역: 공통

> **요약** 보관함·로그인 전·설정·터미널 네 피처의 뷰 계약(`<피처>Presentable`·`<피처>PresentableListener`·`<피처>ViewControllable`·`<피처>ViewContract`)을 `typealias <피처>ViewContract = StateViewContract<<피처>ViewState, <피처>ViewAction>`(carti-RIBs-Swift 0.4.0, 라이브러리 ADR 48번 "상태·슬롯 뷰 계약") 하나로 줄인다. 인터랙터는 `didBecomeActive`에서 `presenter.onAction`을 설정하고 `willResignActive`에서 지운다. Android·웹 화면 클래스는 범용 `StateChannelViewControllable`의 별칭이 된다.

#### 배경

0.4.0(#376)에서 라이브러리가 "상태 하나 + 액션" 뷰 계약과 이를 그대로 구현하는 범용 채널 화면을 코어에 두었다. grep의 네 피처 계약은 모두 이 모양(슬롯 없음)인데도 피처마다 프로토콜 네 개를 따로 선언했고, Android·웹은 피처마다 `listener`를 받아 `handle`을 넘기는 같은 화면 클래스를 한 벌씩 두었다.

#### 결정

1. 피처 Interface의 뷰 계약은 `StateViewContract`의 별칭이다. `<피처>PresentableListener`·`<피처>Presentable`·`<피처>ViewControllable`은 없앤다. 라우터는 `ViewableRouter<_, any <피처>ViewContract>`를 쓴다.
2. 인터랙터는 `presenter.onAction = { [weak self] in self?.handle($0) }`로 입력을 받고, 비활성이 되면 nil로 지운다.
3. Android·웹의 `<피처><플랫폼>Screen`은 `StateChannelViewControllable<<피처>ViewState, <피처>ViewAction>`의 별칭이다. 피처별 팩토리 모듈(`Feature<피처>Android`·`Feature<피처>Web`)과 조립 코드는 그대로 둔다.
4. iOS·맥 어댑터와 테스트 가짜는 `onAction`을 구현한다. 구현 클래스는 별칭이 아니라 `StateViewContract`를 직접 채택한다(Xcode Swift는 타입 인자가 붙은 프로토콜 별칭을 상속하지 못한다). 별칭은 `any <피처>ViewContract` 자리에 쓴다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| 0.3 모양 그대로 둔다 | 라이브러리 기본 경로와 달라지고, 피처마다 같은 프로토콜 네 개와 화면 클래스 두 벌이 남는다 |
| Android·웹 피처 모듈을 라이브러리 샘플처럼 채널 팩토리 하나로 합친다 | 웹과 Android가 별개 패키지라 공유하려면 core에 `RIBsChannel`에 의존하는 모듈을 새로 둬야 한다. 조립 쪽의 `didMake`(화면을 자리에 두기)도 함께 바뀌어 이번 계약 이전과 섞인다. 필요해지면 따로 정한다 |

#### 결과

- 얻는 것: 피처 계약이 한 줄이 되고, 플랫폼 화면이 피처별 동작 없이 라이브러리 클래스를 쓴다. 활성 구간 관리(`setActive`)는 라이브러리가 맡는다.
- 비용: 테스트와 어댑터의 `listener?.handle(...)`이 `onAction?(...)`으로 바뀌었다. 뷰 쪽 리스너는 `weak` 참조에서 인터랙터를 약하게 잡는 클로저로 바뀐다.

#### 관련

ADR-0023, ADR-0025, carti-RIBs-Swift ADR 48번(docs/adr 안 state-slot-view-contracts), #376
