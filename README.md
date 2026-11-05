# ureka-docs

Ureka(kdt-ureka) 서비스 전체가 함께 따르는 **공통 기준 문서**를 한곳에 둔다. 서비스 간 문서가 서로 다르면 **이 저장소가 이긴다.**

## 어느 문서가 어디에 있나

| 종류 | 기준 위치 | 예 |
|---|---|---|
| 서비스 공통 기준 | **ureka-docs (여기)** | 요구사항, ERD, 서비스 간 계약, 아키텍처, 개발 규칙, 공통 가이드 |
| 서비스 자체 문서 | 각 서비스 저장소 | 실행 방법(README), 코드에서 생성한 OpenAPI, DB migration |
| 백로그·회의록·결정 요약 | Notion | 결정 요약은 여기 문서로 링크한다 |
| 화면 디자인 | Figma | 디자인 원본 |
| 배포 설정 | `ureka-gitops` | Helm·Argo CD·Terraform. **PUBLIC 저장소라 설계 문서를 두지 않는다** |

- 서비스 저장소의 문서는 여기의 계약을 **구현**한 결과다. 계약을 바꾸려면 먼저 여기에 PR을 올린다.
- 서비스 저장소에 같은 내용을 복사하지 않고 링크한다.

## 폴더

| 폴더 | 내용 | 상태 |
|---|---|---|
| [requirements/](requirements/) | 요구사항 명세 | 비어 있음 (김규진 작성 예정) |
| [api/](api/) | 공통 API 규칙, 서비스 간 계약 | 범위만 정함 |
| [db/](db/) | ERD v0.0.19, 검색 함수 계약 | AI팀과 합의한 기준선 |
| [architecture/](architecture/) | MSA 구조, 통신·인증 흐름 | Phase 2 설계 |
| [guides/](guides/) | 공통 가이드 (Docker) | |
| [conventions/](conventions/) | 브랜치·커밋·PR 규칙 | |

## 변경 방법

1. 이 저장소에서 브랜치를 만들고 PR을 올린다. main 직접 push 금지.
2. 문서만 바꾸는 PR은 승인 없이 병합할 수 있다([conventions/](conventions/README.md) 참고). 계약(api/, db/)과 요구사항(requirements/)을 바꾸는 PR은 영향받는 서비스 담당자와 다른 과정(AI·PD) 담당자에게 리뷰를 요청한다.
3. 병합 후 Notion 결정 요약에 PR 링크를 남긴다.
4. 계정 ID, 이메일, 키, 토큰, 개인 메모는 커밋하지 않는다.

## 출처

처음 내용은 CN 팀 로컬 초안(`drafts/`)에서 옮겼다(2026-11-05). Phase 1~2 문서의 "오늘한편"은 Ureka와 같은 서비스다(11/05 이름 변경).
