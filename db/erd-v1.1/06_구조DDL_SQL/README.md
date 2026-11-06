# v1.1 구조 DDL

빈 격리 검증 DB용 구조 DDL이다. auth/chat/content/ops 파일은 각 검증 DB에 나누어 적용한다. [2026-11-06 검증 기록](../07_정적검증.md)에 따르면 PostgreSQL 16 + pgvector의 일회용 DB 4개에서 구조 DDL 적용과 v1.0→v1.1 content/auth 이행 정합성을 확인했다. 대상 버전 PostgreSQL 18 재검증과 검색 함수·업무 무결성 trigger·권한·백필·성능·운영 적용 검증은 대기다. 운영 migration/전체 업무함수/보안설정 파일이 아니다.

- 의도하지 않은 접속을 막기 위해 각 세션의 todaymovie.bootstrap_target_db를 실제 검증 DB명과 일치하도록 사람이 명시 설정해야 한다. 서비스·운영 DB에 이 설정이나 DDL을 자동 적용한다는 뜻이 아니다.
- UUID는 등록 경로가 발급하며 기존 사용자/작품 UUID를 새로 치환하지 않는다. 각 표의 의미상 필수 필드는 명시 입력한다.
- content_db는 vector 확장과 catalog/rag/ingest를 사용한다. 확장 설치 스키마/버전/역할 권한을 Phase 3에서 검증한다.
- 구조 제약·인덱스·updated_at trigger를 포함한다. 콘텐츠별 활성 벡터1개/귀속불변/완전스냅샷 최종화/검색 함수/개인 정산·삭제 경합은 03 문서의 필수 구현 의무이며 이 DDL만으로 완료되지 않는다.
- v0.0.18 SQL·AI 원본 SQL을 덮어쓰지 않았다. 실제 데이터 백필과 롤백은 기존 구현/seed 상태를 확보한 뒤 별도로 작성한다.
## 버전별 이행

`01_content_db_schema.sql`은 v1.1의 인물·배역·TV 등급·대표 영상·OTT 딥링크 구조를 포함한다. 기존 DB에 구조 DDL을 덮어쓰지 않는다.

- v1.0 → v1.1: [변경 설명](../14_v1.1_변경목록_및_마이그레이션.md), [content_db 증분 초안](../15_v1.0_to_v1.1_migration.sql), [auth_db 증분 초안](../15_v1.0_to_v1.1_migration_auth.sql)
- 과거 v0.0.19 → v0.0.20: [변경 설명](../10_v0.0.20_변경목록_및_마이그레이션.md), [11번 content_db 증분 초안](../11_v0.0.19_to_v0.0.20_migration.sql)
- 과거 v0.0.20 → 팀 확정 v1.0: [13번 제품 결정 SQL](../13_v0.0.20_to_v0.0.21_migration.sql). chat_db·content_db·ops_db별 구간을 구분한다.

증분 SQL은 설계·검증용 초안이다. 실제 DB의 버전·상태·백필·참조 제거·잠금·복귀 계획을 확인한 뒤 별도로 운영 migration을 작성한다.
