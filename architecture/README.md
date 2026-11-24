# 아키텍처

| 문서 | 내용 |
|---|---|
| [01-클러스터-MSA-설계.md](01-클러스터-MSA-설계.md) | 클러스터·MSA 경계 정의서 v1.0 (Phase 2, 2026-11-02). 서비스 책임·데이터 소유권, **4절 통신·인증·실패 처리**, namespace·자원·배포 |
| [기술선정문서_v1.0.md](기술선정문서_v1.0.md) | 서비스별 기술 선정 v1.0 (2026-11-03, 11-06 수정). **채팅은 Python FastAPI로 고쳐 반영** |
| [클러스터-MSA-논리구조.png](클러스터-MSA-논리구조.png) / [.svg](클러스터-MSA-논리구조.svg) | 논리 구조 그림 |
| [04-보안-위협모델.md](04-보안-위협모델.md) | 보안 위협 8개, 기존 통제와 남은 작업, 외부 공개·실제 추천 활성화 전 완료 조건 (#81) |
| [04-카나리-배포.md](04-카나리-배포.md) | 카나리 배포 개념 설명 (docs#70). 우리 구조, Service, Argo CD·Rollouts, Terraform과 YAML, 차트, 사람이/알아서 되돌리기, 정한 것. 처음 보는 팀원용 |
| [05-NetworkPolicy-작업계획.md](05-NetworkPolicy-작업계획.md) | EC2 dev NetworkPolicy 작업 계획과 결과 (gitops#39·#40·#41). 열린 길 15개, 시험 방법과 11/19 결과, 남은 일 |
| [06-카나리-작업계획.md](06-카나리-작업계획.md) | auth 카나리 작업 계획 (gitops#47 → Prometheus 연결 → #48). 바꿀 파일, 순서, 확인, 실패 기준, 되돌리기, 정할 것 |
| [07-봇확인-Turnstile.md](07-봇확인-Turnstile.md) | 봇 확인(Cloudflare Turnstile) 기능과 적용 범위 (auth#44 + 프론트). 비회원 발급(구현)·인증 메일 발송(예정). 개념, 토큰 두 개, 에러 처리, 스위치, 확인 방법, 잘못되면, 정할 것 |

- [chat AI 오케스트레이션](02-chat-AI-오케스트레이션.md): 2026-11-16 추천 전체는 recommend, chat은 접수·저장·SSE·페르소나 생성AI. 일반 대화AI 제거. 전체 15초·호출별 시도 규칙.

## 이후 결정으로 바뀐 것

이 문서는 Phase 2 제출본이다. 아래는 이후 결정이 우선한다.

- **추천 → 작품 검색**: 문서와 그림의 "작품 검색 API"는 **DB 함수 `rag.search_contents_v1` 직접 호출**로 바뀌었다(ERD v1.0, [db/](../db/)).
- **dev 환경**: S6~S7은 kind(로컬) + Argo CD로 자동 배포를 증명하고, EKS는 S8과 S10~S11에만 켠다(2026-11-04 결정).
- **DB 기준선**: 현재 기준은 [ERD v1.1](../db/erd-v1.1/00_먼저읽기.md)이다. 본문 내 이전 버전·AI 통합 미완료 표시는 Phase 2 이력이며, 실제 DB 구축·migration·검증 완료와 구분한다.
- 서비스 이름 "오늘한편"은 Ureka로 바뀌었다.
- **채팅 서비스 언어**: Python 3.12 + FastAPI (2026-11-05, AI팀 담당). 인증·콘텐츠·운영은 Kotlin/Spring.
- **AI 호출 책임**: [2026-11-16 박준우(AI) 결정](02-chat-AI-오케스트레이션.md)을 우선한다. 추천 전체는 recommend, 페르소나 생성은 chat이며 일반 대화AI는 제거한다.
- **메시지 큐**: 현재 범위에서 쓰지 않는다(기술선정 v1.0). 서비스 간 동기화(탈퇴 등)는 HTTP + 재시도 방식.

## 2026-11-06에 추가된 저장소의 역할

- **ureka-ingest (적재 worker)**: content_db의 공용 데이터(`catalog`·`rag`·`ingest`)만 쓴다. 적재 전용 계정을 쓰고, 테이블 구조는 ureka-content Flyway가 만든다(ingest는 DDL을 실행하지 않음). **검색에 노출되게 하는 활성 전환은 content가 제공하는 전용 함수로만** 한다(ERD v1.1 03 인계 3.1). 담당(2026-11-09 결정): 적재 로직·임베딩은 AI팀, DB 계약(content Flyway·적재 전용 권한)과 실행 환경(Job/CronJob·시크릿)은 CN(송준혁). 수집 주기: 실운영 기준 3일마다 변경분 최신화(2026-11-05 AI팀과 합의). 프로젝트 기간에는 EKS·로컬 환경을 켤 때 변경분을 한 번 최신화한다(실행 위치는 Job/CronJob 중 결정 예정).
- **ureka-common (Kotlin 공통 라이브러리)**: auth·content·ops가 같이 쓰는 JWT 검증·공통 오류·`X-Request-Id`. 업무 로직은 넣지 않는다. GitHub Packages로 발행한다. Python 서비스(chat·recommend)는 쓰지 않는다. 사용자 JWT를 받는 chat은 이 저장소의 계약 문서([api/JWT_actor_계약_v1.0.md](../api/JWT_actor_계약_v1.0.md))로 맞추고, recommend는 사용자 JWT를 받지 않는다(`X-Internal-Token`).
- **ureka-local (로컬 통합 실행)**: 개발자 노트북용. 배포 설정과 별개다.

## 구현 현황 (2026-11-08)

- content_db: ERD v1.1 정합 Flyway V11 적용(ureka-content#12), 적재 전용 권한·활성 전환 함수 V12 적용(ureka-content#14, 2026-11-06 병합).
- pgvector 확장은 현재 Flyway 설정상 `catalog` 스키마에 설치된다. 검색 함수·권한 설계 때 위치를 다시 정한다.

CI/CD·시크릿, 관측, 카나리·백업 설계(Phase 2)는 아직 옮기지 않았다.
