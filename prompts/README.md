# 프롬프트

그렙을 만들며 실제로 쓴 프롬프트를 모았다. 검토용 프롬프트 두 개는 `docs/planning/`에 원본이 있는 제출용 사본이고, 요약 프롬프트는 서버 코드에 원본이 있다.

| 파일 | 언제 | 무엇에 썼나 |
|---|---|---|
| [po-expert-review-prompt.md](po-expert-review-prompt.md) | 2026-11-26 | 그렙을 모르는 PO 전문가에게 기획서 첨삭을 받을 때 |
| [design-review-prompt.md](design-review-prompt.md) | 2026-11-26 | 화면 시안 18장을 디자인 관점에서 검토받을 때 |
| [summary-prompt.md](summary-prompt.md) | 2026-11-27 | 서비스가 자료를 요약할 때 Gemini에 보내는 시스템 프롬프트 |

작업 중 에이전트에게 준 지시는 프롬프트 파일 대신 저장소 규칙으로 남겼다.

- 에이전트가 매 턴 읽는 규칙: [AGENTS.md](../AGENTS.md)
- 작업마다 요청·AI 산출물·사람의 판단·검증을 적은 기록: [AI 활용 기록](../docs/ai-usage/log/README.md)
