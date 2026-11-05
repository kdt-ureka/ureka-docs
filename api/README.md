# API 공통 규칙과 서비스 간 계약

여기에는 **여러 서비스가 함께 지켜야 하는 것만** 둔다.

- 공통 규칙: 경로 형식, 오류 응답 형식, 인증 헤더, 시간 형식, 요청 ID 전달 등
- 서비스 간 계약: chat→recommend, chat→content 같은 내부 호출의 요청·응답·오류·타임아웃

각 서비스의 전체 API 명세(OpenAPI)는 **코드에서 생성해 그 서비스 저장소에 둔다.** 여기에 복사하지 않는다.

## 현재 기준

- 경로: 외부 `/api/{서비스}/v{n}/...`, 내부 `/internal/...` ([architecture/01-클러스터-MSA-설계.md](../architecture/01-클러스터-MSA-설계.md) 4절)
- 추천 → 작품 검색: HTTP API가 아니라 DB 함수 `rag.search_contents_v1` 직접 호출 ([db/erd-v0.0.19/02_검색함수_인터페이스_정의서.md](../db/erd-v0.0.19/02_검색함수_인터페이스_정의서.md))

## 아직 없는 것

- chat ↔ recommend 내부 API·SSE 계약
- 공통 오류 응답 형식

Phase 2 초안(GenAI-CN 인터페이스, AI 연동 검토)은 아직 옮기지 않았다. 확정되면 PR로 추가한다.
