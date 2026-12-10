# API 공통 규칙과 서비스 간 계약

| 문서 | 상태 | 내용 |
|---|---|---|
| [ureka_API명세서_v1.0.md](ureka_API명세서_v1.0.md) | **정본** (2026-11-05) | 외부·내부 API 전체 명세 (Google Sheets 탭별 변환) |
| [Validation기준문서_v1.0.md](Validation기준문서_v1.0.md) | **정본** (2026-11-05) | 입력 검증 규칙과 경계값 테스트 |
| [JWT_actor_계약_v1.0.md](JWT_actor_계약_v1.0.md) | 초안 (2026-11-09) | 토큰 클레임·검증 순서, actor 생성 시점, 탈퇴 정리(INT-USER-001) |

- 처음 내용은 팀 Drive의 Google Sheets와 Markdown에서 옮겼다(2026-11-06). **이제 이 저장소만 고친다**(PR, 승인 1명). Drive는 쓰지 않는다.
- 각 서비스가 코드에서 생성하는 OpenAPI(`/scalar`)는 이 명세를 구현한 결과다. 서로 다르면 이 명세를 기준으로 맞춘다.
- **명세 버전 표기는 v1.0 하나로 통일한다**(2026-11-08 팀 결정). 서비스 저장소에 남은 "ureka_API명세서_v2"·"API 명세 v2" 표기는 이 v1.0을 가리키는 것으로 정리한다. 각 저장소 README·코드 주석에서 v1.0으로 고친다. 이미 적용된 Flyway 마이그레이션의 주석(ureka-content V3·V4)은 체크섬 때문에 그대로 둔다.

## 현재 기준

- 경로: 외부 `/api/{서비스}/v{n}/...`, 내부 `/internal/v1/...` ([architecture/01-클러스터-MSA-설계.md](../architecture/01-클러스터-MSA-설계.md) 4절)
- 추천 → 작품 검색: HTTP API가 아니라 DB 함수 `rag.search_contents_v1` 직접 호출 ([db/erd-v1.1/02_검색함수_인터페이스_정의서.md](../db/erd-v1.1/02_검색함수_인터페이스_정의서.md))
- 서비스 간 통신: HTTP + JSON, 내부 경로는 `X-Internal-Token`(최종 기준은 NetworkPolicy 차단 확인 후 토큰 제거). 메시지 큐는 현재 범위에서 쓰지 않는다 ([architecture/기술선정문서_v1.0.md](../architecture/기술선정문서_v1.0.md))

- [회원별 작품 별점 계약](회원별_작품_별점_계약.md) · 평가 완료 탭, 추천 클릭 자격, 저장·조회
- [회원별 클릭 취향 계약](회원별_클릭_취향_계약.md) · 상세 보기·보러 가기·관심 없음 기록, 요약 전달 (content 구현됨, chat·recommend 연결 전)

- [회원별 채팅 대화 계약](회원별_채팅_대화_계약.md)
