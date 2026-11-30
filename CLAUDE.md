@AGENTS.md

# grep (Claude Code용 요약)

전체 규칙은 위에서 불러오는 [AGENTS.md](AGENTS.md)에 있다. 핵심만 적는다.

- **최신화**: 작업 전에 `git fetch origin main`을 하고 `origin/main`에서 브랜치를 딴다. 푸시 전에 `origin/main` 위로 리베이스한다.
- **정책이 근거**: 서비스 동작·값·문구는 [docs/policies/](docs/policies/README.md)를 따른다. 정책과 다르게 구현하지 않고, 없거나 모호하면 `open-questions.md`에 적고 묻는다.
- **설계 결정**: 대안을 비교해 고른 결정은 [docs/adr/](docs/adr/README.md)에 남긴다. 채택한 ADR은 고치지 않고 새 ADR로 대체한다.
- **AI 활용 기록**: 작업마다 `docs/ai-usage/log/`에 새 파일을 만든다. 기존 기록은 고치지 않는다.
- **구조**: 판단은 Swift 공유 코어(`core/`)에 두고, 플랫폼은 화면만 그린다([docs/architecture.md](docs/architecture.md)).
- **검사**: 문서를 고치면 `bash Scripts/check-docs.sh`, 코드 배치를 바꾸면 `bash Scripts/check-architecture.sh`를 돌린다.
