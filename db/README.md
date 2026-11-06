# DB

| 문서 | 상태 | 내용 |
|---|---|---|
| [erd-v1.0/](erd-v1.0/) | **정본** | 통합 ERD v1.0 (2026-11-05). 설계 이력 v0.0.21과 같은 내용. 54개 표(auth 9, chat 14, content 25, ops 6), 434개 속성. 먼저 [00_먼저읽기.md](erd-v1.0/00_먼저읽기.md) |
| [erd-v1.0/검색함수_계약/](erd-v1.0/검색함수_계약/) | 정본 | `rag.search_contents_v1` 입력·결과 JSON schema와 예제 |
| [erd-v0.0.19/](erd-v0.0.19/) | 이력 | v1.0 이전 기준선 (2026-11-04). 변경 경로는 erd-v1.0의 `10_…변경목록`, `11_…migration.sql`, `13_…migration.sql` |

- 앞으로 ERD 버전은 v1.0부터 올린다.
- DB 4개 논리 분리(auth/chat/content/ops), DB 간 물리 FK 없음, recommend 전용 DB 없음.
- 실제 migration은 각 서비스 저장소에 둔다. migration이 ERD와 다르면 먼저 여기에 ERD 변경 PR을 올린다.
- 구조 DDL(`06_구조DDL_SQL/`)은 빈 검증 DB용이며 운영 migration이 아니다. 세션 변수 이름 `todaymovie.bootstrap_target_db`는 이전 이름이다(변경 여부 미정).
- `09_원본보존목록.json`(원본 파일 해시)은 작성자 PC 경로가 들어 있어 올리지 않았다. `08_출처.md`의 로컬 경로는 파일 이름만 남겼다.
- 원본 데이터 경고: 영화 67행, TV 138행은 OTT 링크가 있으나 제공 상태가 false다. 적재 때 격리한다(`07_정적검증.md`).
