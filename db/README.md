# DB

| 문서 | 내용 |
|---|---|
| [erd-v0.0.19/](erd-v0.0.19/) | 통합 ERD v0.0.19 — AI팀과 합의한 설계 기준선 (2026-11-04). 먼저 [00_먼저읽기.md](erd-v0.0.19/00_먼저읽기.md) |
| [erd-v0.0.19/검색함수_계약/](erd-v0.0.19/검색함수_계약/) | `rag.search_contents_v1` 입력·결과 JSON schema와 예제 |

- DB 4개 논리 분리(auth/chat/content/ops), DB 간 물리 FK 없음, recommend 전용 DB 없음.
- 실제 migration은 각 서비스 저장소에 둔다. migration이 ERD와 다르면 먼저 여기에 ERD 변경 PR을 올린다.
- 구조 DDL(`06_구조DDL_SQL/`)은 빈 검증 DB용이며 운영 migration이 아니다. 세션 변수 이름 `todaymovie.bootstrap_target_db`는 이전 이름이다(변경 여부 미정).
- `09_원본보존목록.json`(원본 파일 해시)은 작성자 PC의 경로가 들어 있어 올리지 않았다. [08_출처.md](erd-v0.0.19/08_출처.md)에는 파일 이름만 남겼다.
