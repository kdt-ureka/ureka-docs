# **ureka 미결정 사항**

기준일: 2026-11-06. 기준 문서는 [요구사항 v1.0](ureka_요구사항정의서_v1.0.md), [API 명세 v1.0](../api/ureka_API명세서_v1.0.md), [통합 ERD v1.1](../db/erd-v1.1/00_먼저읽기.md), [Validation 기준](../api/Validation기준문서_v1.0.md)이다. 확정된 항목은 API 명세서의 미결정 사항 탭에 기록돼 있다.

## **결정 필요**

| 항목 | 현재 기준 | 결정할 내용 | 제안 | 영향 |
| :---- | :---- | :---- | :---- | :---- |
| 성인물 노출 | contents.is\_adult 저장만 정의됨 | 성인물을 검색과 추천에 보여줄지 | 초기에는 검색과 추천에서 제외 | API-CONTENT-002, API-CONTENT-003, INT-CONTENT-001, 요구사항 |
| 시간 조건 검색 | API의 minRuntimeMinutes, maxRuntimeMinutes가 검색 함수 입력에 없음 | 검색 입력에 러닝타임 범위를 추가할지, 시간 조건에서 TV를 제외할지 | 러닝타임 범위 추가, 러닝타임이 없는 TV는 시간 조건에서 제외 | REC-002, INT-CONTENT-001, API-CHAT-014 |
| 장르 추천 한도 | 비회원 3회, 회원 10회 (임시) | 실제 비용과 체험 횟수 기준의 최종값 | 비용 측정 후 확정 | API-CHAT-008, API-CHAT-016 |
| 관리자 계정 발급 | role=ADMIN | 계정 발급 방식 | 관리 서비스 구현 전 확정 | API-OPS-001\~013 |
| 관리자 IP 제한 | 미적용 | 적용 여부 | 관리 서비스 구현 전 확정 | /api/admin |

## **측정 후 확정**

| 항목 | 현재 기준 | 확정할 내용 | 영향 |
| :---- | :---- | :---- | :---- |
| chat → 추천 시간 제한 | 전체 p95 5초 목표, 요청 예산 15초 | 단계별 시간 제한 값 | INT-REC-001 |
| 추천 스트리밍 | JSON 1회 응답 | 토큰 단위 전송을 도입할 시점 | INT-REC-001 |
| SLO | 아직 없음 | 서비스별 목표와 측정 방법 | 운영, 관리 서비스 |

## **구현 전 확인**

| 항목 | 현재 기준 | 확인할 내용 | 영향 |
| :---- | :---- | :---- | :---- |
| 수집 OTT ID | 넷플릭스, 티빙, 왓챠, 웨이브, 디즈니+ 5개 수집 | 실제 TMDB provider ID와 UUID 매핑 | ott\_providers seed, API-CONTENT-001, API-CHAT-003 |
| 콘텐츠 유형 검색 조건 | 화면 유형은 영화·드라마, 애니메이션, 예능, 시사·교양, 공연. 작품 적재 분류와 API ID 변환은 확정 | contentTypeId를 검색 함수의 media_type·필수 장르·선택 장르 조건으로 변환하는 규칙 | API-CONTENT-001\~003, API-CONTENT-009, INT-CONTENT-001 |
| 내부 토큰 제거 | 최종 기준은 토큰 없음 | EKS의 NetworkPolicy 차단 테스트 후 코드에서 제거 | internal 탭 전체 |
| CSV 데이터 정리 | URL은 있으나 제공 상태가 false인 영화 67행, TV 138행은 격리 | 격리 행 처리, 인물 프로필 충돌, ID 없는 TV 제작자 처리 | 백필, 작품 상세 |
| 실행 환경 정합성 | 기술선정의 버전·데이터 접근 기준은 확정 | 각 서비스의 실제 설정·배포 버전과 맞는지 검증하고 차이를 기록 | [기술선정문서](../architecture/기술선정문서_v1.0.md) |

## **PD 확인**

| 항목 | 확인할 내용 | 영향 |
| :---- | :---- | :---- |
| 화면 ID | 피그마 화면과 요구사항의 SCR ID 대응 | 요구사항, API 화면 ID |
| 피그마 차이 | 요구사항과 다른 화면 수정 | 프론트 구현 |
| 초기 데이터 | 약관 문구, 장르, 시스템 페르소나의 운영 내용 | Flyway seed |

## **확정된 결정 이력**

| 항목 | 확정 내용 | 근거·남은 작업 |
| --- | --- | --- |
| 작품 범위 | 영화와 TV 시리즈를 함께 적재, 시즌·회차 추천 제외 | 요구사항 REC-005·API 미결정 표의 확정 항목. 콘텐츠 유형 매핑·백필은 별도 검증 |
| 작품 콘텐츠 유형 적재 | `media_type`은 movie/tv 구조 유형, `content_type`은 화면 작품 분류로 독립 관리. staging `primary_category`는 매핑 v1(`MOVIE_DRAMA→MOVIE`, `ANIMATION→ANIMATION`, `VARIETY→VARIETY`, `CURRENT_AFFAIRS_EDUCATION→FACTUAL`)의 4개만 적재하고 `STAGE`를 포함한 미지원 값은 quarantine | 이슈 #42. `contentTypeId`는 `preference_options(kind='CONTENT_TYPE', code=content_type).option_id` UUID. 검색 predicate 변환은 구현 전 확인 항목으로 유지 |
| 백엔드 버전 | Kotlin 1.9.25·Java 21·Spring Boot 3.5.16·Gradle 8.14.5 | 기술선정의 2026-11-06 수정 반영. 이전 Spring Boot 4.1.2 수정 요청은 종료 |
| content 데이터 접근 | JPA + QueryDSL, 복잡한 SQL은 네이티브 | PR #10 결정 반영. 실제 구현·DB 연동 검증은 별도 |
| 선택 장르 최소 개수 | 커스텀 생성·취향 수정과 시스템 장르 추천 모두 3개 이상 | 2026-11-06 후속 결정. API·Validation에 반영하며 서비스 구현·회귀 검증은 후속 작업 |

## **구현 상태**

> * 요구사항·API는 v1.0, 현행 ERD는 v1.1이다. ERD v1.0·v0.0.19는 이력이다.
> * 구조 DDL은 PostgreSQL 16에서 검증한 기록이 있다. 실제 서비스의 ERD v1.1 migration·백필·연동 적용 완료 여부는 별도 확인한다.
> * 현재 코드의 연동 테스트 결과는 아직 받지 못했다.  
> * 영화·TV 최종 CSV는 맥의 Downloads 폴더에 있고 드라이브에는 없다.

2026-11-08 박준우(AI) 결정: 해석·답변·페르소나 생성은 chat, recommend는 검색 전담이다. 호출별 재시도·전체15초·입출력·메타데이터의 현행 기준은 [AI 오케스트레이션](../architecture/02-chat-AI-오케스트레이션.md)을 따른다. 이전 협의 범위에 관한 문구는 이력이며 이 후속 결정의 구현 완료를 뜻하지 않는다.
