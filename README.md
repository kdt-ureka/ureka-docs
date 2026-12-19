# ureka-docs

Ureka(kdt-ureka) 서비스 전체가 함께 따르는 **공통 기준 문서**를 한곳에 둔다. 서비스 간 문서가 서로 다르면 **이 저장소가 이긴다.**

## 어느 문서가 어디에 있나

| 종류 | 기준 위치 | 예 |
|---|---|---|
| 서비스 공통 기준 | **ureka-docs (여기)** | 요구사항, ERD, 서비스 간 계약, 아키텍처, 개발 규칙, 공통 가이드 |
| 서비스 자체 문서 | 각 서비스 저장소 | 실행 방법(README), 코드에서 생성한 OpenAPI, DB migration |
| 할 일·일정·진행 상태 | GitHub 이슈·프로젝트 | 저장소마다 이슈와 프로젝트가 있다. [사용 매뉴얼](guides/이슈와-프로젝트-관리.md) |
| 회의록·결정 요약 | Notion | 결정 요약은 여기 문서로 링크한다 |
| 화면 디자인 | Figma | 디자인 원본 |
| 배포 설정 | `ureka-gitops` | Helm·Argo CD·Terraform. **PUBLIC 저장소라 설계 문서를 두지 않는다** |

- 서비스 저장소의 문서는 여기의 계약을 **구현**한 결과다. 계약을 바꾸려면 먼저 여기에 PR을 올린다.
- 서비스 저장소에 같은 내용을 복사하지 않고 링크한다.

## 저장소 목록 (kdt-ureka, 2026-11-06)

| 저장소 | 역할 | 언어·도구 | 담당 |
|---|---|---|---|
| `ureka-auth` | 인증: 가입·로그인·토큰(JWT 발급)·약관·탈퇴 | Kotlin·Spring | 김규진 |
| `ureka-content` | 작품·검색·선택지·OTT, content_db Flyway | Kotlin·Spring (JPA + QueryDSL) | 코드·마이그레이션: AI팀(Joonkwakk) / CI·Docker·DB 권한·배포: 송준혁 |
| `ureka-ops` | 운영·관리자: 알림·장애·공지 | Kotlin·Spring | 조현우 |
| `ureka-chat` | 대화·페르소나·추천 호출 | Python·FastAPI | 박준우 |
| `ureka-recommend` | AI 추천 (채팅만 호출하는 내부 API) | Python·FastAPI | 나종원 |
| `ureka-frontend` | 사용자·관리자 화면 | React·Vite·pnpm | 조현우 |
| `ureka-ingest` | 작품 수집·적재·임베딩 worker | Python | 적재 로직·임베딩: AI팀(Joonkwakk) / DB 계약·실행 환경: 송준혁 |
| `ureka-common` | Kotlin 서비스 공통 라이브러리 (JWT 검증·공통 오류·요청 ID) | Kotlin | 김규진 |
| `ureka-gitops` | 인프라(Terraform)·Helm·Argo CD. **PUBLIC** | Terraform·Helm | 송준혁 |
| `ureka-local` | 개발자용 로컬 통합 실행 (Compose·seed·흐름 확인). 배포 대상 아님 | Docker Compose | 송준혁 |
| `ureka-docs` | 공통 기준 문서 (이 저장소) | Markdown | 전원 |

- 저장소는 한 폴더에 나란히 clone한다. `AGENTS.md`의 `../ureka-docs/` 경로와 `ureka-local` compose가 이 배치를 가정한다.
- 로컬은 ureka-local(Compose)로 기능·E2E를 확인하고, 배포 구조는 ureka-gitops + kind로 검증한다.
- 처음 개발을 시작한다면 [개발 시작 가이드](guides/dev-start.md)를 먼저 본다.

## 폴더

| 폴더 | 내용 | 상태 |
|---|---|---|
| [requirements/](requirements/) | 요구사항 정의서, 미결정 사항 | **v1.0 확정** (2026-11-05) |
| [api/](api/) | API 명세서, Validation 기준 | **v1.0 확정** (2026-11-05) |
| [db/](db/) | ERD, 검색 함수 계약 | **v1.1** (v1.0 + AI팀 v0.0.21). v1.0·v0.0.19는 이력 |
| [terms/](terms/) | 가입 약관 4개: [만 14세 이상](terms/만-14세-이상-확인.md), [서비스 이용약관](terms/서비스-이용약관.md), [개인정보 수집·이용](terms/개인정보-수집·이용-동의.md), [마케팅 수신](terms/마케팅-수신-동의.md) · 푸터에 게시하는 [개인정보처리방침](terms/개인정보처리방침.md) | 팀 확인 중 |
| [architecture/](architecture/) | MSA 구조, 기술 선정 | Phase 2 설계 + 기술선정 v1.0 |
| [guides/](guides/) | 공통 가이드: [이슈·프로젝트 관리](guides/이슈와-프로젝트-관리.md), [개발 시작](guides/dev-start.md), [Docker](guides/ai-docker-guide.md), 로컬 실행: [MSA와 ureka-local](guides/MSA와-ureka-local.md), [로컬 도커](guides/로컬-도커-실행.md), [완전 로컬](guides/완전-로컬-실행.md) | |
| [conventions/](conventions/) | 브랜치·커밋·PR 규칙, 코딩 컨벤션 | 코딩 컨벤션 v1.0 (Kotlin 컨벤션은 아직 없음) |

- [기술 결정 기록(ADR-01~15)](architecture/05-기술결정기록.md): 상황·선택지·근거·결과와 후속 확인 사항.

## 변경 방법

1. 이 저장소의 변경 작업은 GitHub 이슈를 먼저 만든다. 단순 오탈자처럼 추적 가치가 낮은 변경은 GitHub 이슈 없이 PR로 처리할 수 있다. 이 경우 브랜치는 `<타입>/<짧은-영문-설명>` 형식을 사용하고 PR 본문에 이슈 생략 사유를 적는다. 최신 main에서 작업 브랜치를 만들고, 이슈가 있는 작업은 `<타입>/<이슈번호>-<짧은-영문-설명>` 형식을 사용해 PR 본문에 이슈를 연결한다. main 직접 push 금지.
2. 문서 전용 PR은 CI 통과 시 승인 없이 작성자가 병합할 수 있다. 단, `api/`·`db/`·`requirements/` 변경이나 코드가 섞인 PR은 승인 1명 이상을 받은 뒤 작성자가 병합한다. 자세한 절차는 [git conventions](conventions/git%20conventions.md)을 따른다. 계약(api/, db/)과 요구사항(requirements/)을 바꾸는 PR은 영향받는 서비스 담당자와 다른 과정(AI·PD) 담당자에게 리뷰를 요청한다.
3. 병합 후 Notion 결정 요약에 PR 링크를 남긴다.
4. 계정 ID, 이메일, 키, 토큰, 개인 메모는 커밋하지 않는다.

## v1.0 확정 문서 (2026-11-06 반영)

- 팀 Drive "KT클라우드테크업_팀_ureka"의 확정 문서를 옮겼다. Google Sheets/Docs는 Markdown으로 변환했다.
- 이제 **이 저장소가 유일한 기준**이다. 팀 Drive는 2026-11-06부터 문서 관리에 쓰지 않는다(송준혁 결정). Drive에 남은 파일은 옮기기 전 사본이며 고치지 않는다.
- 옮기면서 고친 것: 채팅 서비스 언어를 **Python 3.12 + FastAPI**로 바로잡았다(기술선정문서, 코딩컨벤션 범위안내. 11/06 송준혁 결정).

## 출처

처음 내용은 CN 팀 로컬 초안(`drafts/`)에서 옮겼다(2026-11-05). Phase 1~2 문서의 "오늘한편"은 Ureka와 같은 서비스다(11/05 이름 변경).

## 계약 문서 수동 검증

저장소 루트에서 `python3 -m unittest discover -s tests -v`를 실행한다. Python 표준 라이브러리만 사용하며 현재 CI에 자동 연결된 검사는 아니다. 텍스트·공통 스키마 정합성 검사는 담당자 의미 검토나 실제 서비스 연동 검증을 대체하지 않는다.
