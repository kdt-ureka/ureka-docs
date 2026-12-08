# 오늘한편 클러스터 아키텍처·MSA 경계 정의서 v1.0

2026-11-02 · Phase 2 설계 제출용 정리본. 기존 클러스터 설계를 요약하고 최신 연계 문서와의 적용 기준을 보완했다. 실제 인프라 구축·측정 결과 또는 새 공동 합의를 뜻하지 않는다.

후속 기준은 [architecture README](README.md)를 우선한다. 특히 채팅 Spring 표기는 Phase 2 설계 이력이며, 2026-11-06 로컬 ureka-chat의 초기 구현은 Python 3.12·FastAPI다. 현재 실행 방법은 서비스 README와 Docker 가이드를 따른다. 검색 경로는 db/의 최신 ERD 기준선에 정의된 DB 함수 직접 호출을 따른다.

## 1. 목적·요구사항·운영 조건

인증·개인 대화·공용 작품·AI 계산·운영 업무의 책임을 나누고 서비스 간 통신과 데이터 접근을 제한한다. 테스트와 시연 기간에 EKS를 운영하고, 종료 후에는 보존 DB·산출물·백업·시크릿을 재사용한다. dev/prod는 한 EKS의 namespace로 구분하며 두 환경을 상시 운영한다는 뜻은 아니다.

총예산 30만 원은 기존 AWS+외부 AI 예산 조건이다. 현재 잔액·가동 시간·총비용은 미검증이다. 노드 수와 서비스 자원은 시작 설정이며 성능·예산 충족을 보장하지 않는다. 검색 저장소·배치 실행 환경의 선택은 실제 코드·부하 검증 뒤 구체화한다.

## 2. 클러스터 다이어그램

![클러스터·MSA 논리 구조](클러스터-MSA-논리구조.png)

아래 그림은 논리 구성과 데이터·배포·관측 경계를 설명한다. 서브넷/AZ·NAT 개수·구체 포트·도메인·인프라 생성 완료를 표현한 그림은 아니다. 외부 API 접근은 승인된 egress 경로를 구성하며 DB를 공개해 해결하지 않는다.

```mermaid
flowchart TB
  U[브라우저: 사용자·관리자] --> IN[HTTPS 진입: ALB / Ingress / Service]
  subgraph EKS[테스트·시연용 EKS 1개]
    subgraph DEV[namespace dev: 통합 확인]
      DV[인증 · 채팅 · 작품 · 추천 · 운영 / 각 1 replica 시작]
    end
    subgraph PROD[namespace prod: 사용자·시연]
      A[인증 Spring]
      C[채팅 Spring]
      W[작품 Spring]
      R[추천 FastAPI: 내부 전용]
      O[운영 Spring]
      C -->|내부 추천 요청·SSE| R
      C -->|작품 조회| W
      R -->|검색 API| W
    end
    MON[namespace monitoring: Prometheus · Grafana · Alertmanager]
    ARGO[namespace argocd: Argo CD]
    ESO[ESO / namespace별 Secret 참조]
    IN --> DV
    IN --> A
    IN --> C
    IN --> W
    IN --> O
    MON -->|prod 알림: 전용 토큰| O
  end
  DB[클러스터 외부 RDS: 환경별 auth/chat/content/ops DB·계정 분리]
  REDIS[클러스터 외부 인증 Redis: 환경별 자격·키 경계]
  SEARCH[작품·검색 저장소: 연동·제품 검증 중]
  AI[외부 AI API: 실제 모델 설정 기록]
  SECRET[Secrets Manager]
  GIT[코드 검사·ECR 게시 / 배포 Git: Helm values]
  OUT[CloudWatch Logs · X-Ray / 외부 배치 상태·알림]
  BATCH[수집·적재 worker: 최초·갱신 분리 / 실행 환경 미확정]
  KEEP[보존 원본·태그·벡터·게시 manifest·백업]
  A --> DB
  C --> DB
  W --> DB
  O --> DB
  A --> REDIS
  W --> SEARCH
  C --> AI
  R --> AI
  BATCH -->|검증 후 게시: 제한된 writer| SEARCH
  BATCH --> AI
  BATCH --> KEEP
  BATCH --> OUT
  PROD -.계측·로그·추적.-> MON
  MON --> OUT
  SECRET --> ESO
  GIT --> ARGO
  ARGO -.dev 자동 / prod 수동.-> DEV
  ARGO -.dev 검증 후 승격.-> PROD
```

검색 데이터와 일반 RDS의 물리적 통합·분리 여부는 확정하지 않았다. 그림에서 논리 상자를 나눴다는 이유로 DB 인스턴스가 추가된 것으로 계산하지 않는다. 프런트는 별도 산출물이며 정적 호스팅/S3 경로는 화면 런타임 확인 후 적용한다.

## 3. 서비스별 책임·데이터 소유권

| 서비스 | 책임·소유 데이터 | 다른 서비스 접근 |
|---|---|---|
| 인증 | 가입·로그인·토큰·약관·회원 탈퇴의 시작 및 인증 데이터 | 탈퇴 연계는 서비스별 삭제 처리·장벽 계약을 따름 |
| 채팅 | 페르소나·온보딩 취향·구독 OTT·대화·추천 요청/결과·일일 한도·해석/답변/전체 흐름 제어 | 해석·답변·페르소나 생성 외부 AI, 추천 검색 내부 API, 작품 상세 API. 공용 작품 DB 직접 JOIN 금지 |
| 작품 | 공용 작품·OTT 기준정보·제공 상태·검색/벡터 게시 데이터의 관리 책임. 회원 클릭 취향 기록(상세 보기·보러 가기·관심 없음, 구현 전 계약) | 검색 API 제공. 클릭 취향 기록·요약 내부 API 제공. 배치 writer 권한과 실행 코드는 별도 인계 |
| 추천 | 질의 임베딩·DB 함수 검색·후보 재정렬/선정·검색 근거 반환 | 전용 DB 검색 역할과 임베딩 제공자. 개인 대화·한도 데이터의 직접 저장 주체가 아님 |
| 운영 | 관리자 알림·장애·조치/안내 기록·변경 이력 | 별도 내부 알림 수신. 서버 제어 권한을 화면 기능으로 추가하지 않음 |

일반 서비스 ERD v0.0.18의 auth_db/chat_db/content_db/ops_db와 업무 계정을 유지한다. 물리 서버가 같아도 서비스 간 물리 FK·직접 JOIN·관리자 계정 공유를 도입하지 않는다. AI/RAG v2.1과의 통합은 별도 CN 권고안으로 관리하며 원본 ERD를 통합 완료했다고 표시하지 않는다.

우리 content_id(UUID)와 TMDB movie_id를 구분하고 매핑한다. OTT 공통 UUID·중복 제공 상태의 단일 관리안은 AI 연동 검토안이다. 실제 schema·필드 배치는 적용 전 대조한다. 추천 처리의 rec_logs 원문 요구는 별도 평가/업무 계약이며, 데이터 없는 추천 서비스 원칙과의 소유·쓰기 경계를 확인해야 한다. 이를 이유로 개인 대화 DB 직접 쓰기를 허용하지 않는다.

## 4. 통신·인증·실패 처리

| 경로 | 허용 목적 | 적용 기준 |
|---|---|---|
| 외부→인증/채팅/작품/운영 | 사용자·관리자 API | ALB/Ingress 경로 분리, 서비스별 JWT·권한 확인 |
| 채팅→추천 | 확정 검색 질의·조건·기한 전달, JSON 후보 응답 | 요청 ID·기한·멱등성·버전 기록. 추천 외부 직접 노출 금지 |
| 추천→작품 | 필터·벡터 검색 후보 조회 | 내부 검색 계약. 추천이 공용 DB를 직접 읽는 기존 AI 실행 코드는 별도 조정 대상 |
| 채팅→작품 | 작품 조회 | 내부 API, 요청별 필요한 필드만 |
| 서비스별→자기 DB | 소유 데이터 읽기/쓰기 | 서비스/환경별 최소 자격 |
| Alertmanager→prod 운영 | 알림 등록/해제 신호 | alerts:write 전용 serviceToken. 무토큰 내부 통신 원칙의 예외 |
| 배치→공용 검색 데이터 | 검증·적재·게시 | 제한된 writer, 개인 DB 접근 금지 |

기본 통신은 동기 HTTP이며 별도 메시지 브로커를 전제하지 않는다. HTTP 요청·네트워크 호출을 이용한다고 데이터 준비 배치가 사용자 요청에 동기 실행되는 것은 아니다. 배치와 사용자 추천은 별도 흐름이다.

외부 경로는 클러스터 원본의 `/api/{service}/v1/...`, 내부는 `/internal/v1/...` 구분을 기준으로 삼되, 팀 API 시트의 `/api/v1/...`와 실제 라우트 대응표를 구현 전에 맞춘다. 이 문서만으로 기존 팀 API 경로를 변경하지 않는다. ALB→Ingress 선언→Kubernetes Service/Pod의 연결과 AWS Load Balancer Controller 적용 여부·설정을 구현 시 검증한다.

내부 호출은 동일 환경만 허용한다. namespace 분리는 인증이나 네트워크 차단을 자동 제공하지 않는다. 기본 deny 후 DNS·필요한 호출·수집·외부 API egress만 허용하고 지원 CNI에서 집행을 시험한다. 내부 무토큰 호출은 네트워크 격리 가정 아래의 현재 기본안이며, 다른 신뢰 경계로 확장할 때 다시 검토한다.

타임아웃은 사용자가 기다리는 전체 기한에서 외부 AI·DB·저장·전송 시간을 배분한다. 상세 숫자는 실행 측정 후 고정한다. 내부 요청을 무조건 재시도하지 않고 외부 일시 오류는 제한된 재시도·기한·사용량을 기록한다. 저장 완료 전 done 금지, 저장 후 전송 단절 시 기존 결과 복구, 삭제 장벽 이후 늦은 결과 쓰기 금지를 적용한다. 한도는 2026-11-06 후속 정책을 따른다. 접수 트랜잭션 실패에는 차감이 남지 않지만 접수 완료 후 AI·검색·저장 실패에는 차감을 유지한다. Phase 2의 저장 실패 시 한도 반환안은 현행 기준으로 사용하지 않는다.

## 5. namespace·환경 분리

| namespace | 구성 | 정책 |
|---|---|---|
| dev | 서비스 5개, 각 1 replica 시작 | 통합 확인, 초기 수동 연결 확인 후 자동 sync |
| prod | 인증·채팅·작품·추천 2개씩, 운영 1개 시작 | dev 통과한 동일 digest·설정 조합 승격, 수동 sync |
| monitoring | Prometheus·Grafana·Alertmanager 및 필요한 수집 구성 | dev/prod 함께 관측, 운영 알림 대상 환경 구분 |
| argocd | Argo CD | Git·namespace·리소스별 제한 권한 |

환경마다 DB 이름/계정·Redis 자격/키·시크릿·도메인·접근 권한을 분리한다. 같은 RDS/노드를 공유하므로 부하·장애의 완전 격리는 아니다. 클러스터 분리로 전환할 때는 Argo 목적지 외에도 네트워크·OIDC/IAM·DNS·SecretStore·DB 접근을 다시 검증한다.

운영 서비스 1 replica는 비용을 줄이지만 중단 가능성이 있다. 재시작이 항상 수십 초 이내라는 보장은 없으며 노드·자원·의존성 상태에 따라 달라진다. EKS가 없는 기간에는 외부 배치 상태·알림 경로를 사용한다.

## 6. 자원 정책·비용 검증

원본의 자원 정책을 바탕으로 아래 값을 제출용 시작 설정안으로 정리한다. 실측값이나 계정 적용값이 아니며 정확한 manifest는 Helm values에서 검증한다.

| 대상 | requests 시작값 | limits 시작값 |
|---|---|---|
| 인증·채팅·작품 Spring | CPU 250m / 메모리 512Mi | CPU 미설정 / 메모리 1Gi |
| 추천 FastAPI | CPU 100m / 메모리 256Mi | CPU 미설정 / 메모리 512Mi |
| 운영 Spring | CPU 100m / 메모리 256Mi | CPU 미설정 / 메모리 512Mi |

운영 서비스 값은 실제 Spring 기동·JVM 비힙·스레드 여유를 측정해 조정한다. 같은 값을 사용해도 노드 하드웨어·부하가 다르면 성능이 같다고 보장하지 않는다. CPU limit 미설정은 현재 시작 정책이며 노드 경합·시작 시간·응답 지연을 보고 재검토한다.

requests는 스케줄링과 CPU 경합 시 배분의 기준이며 응답 성능의 절대 보장이 아니다. 메모리 limit 초과는 OOM 종료 위험이 있다. ResourceQuota의 requests 합계는 실행 중 CPU 사용량의 총 상한과 다르다. [Kubernetes 자원 관리](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

dev 요청 quota 1.5 CPU/3Gi·Pod 15, prod 3 CPU/6Gi·Pod 25를 기존 시작안으로 두고 LimitRange와 함께 검증한다. monitoring·argocd·ESO·로그/추적 수집기·CNI/CSI·시스템 예약량을 총합에 추가한다. 추천 후보 Pod 추가와 배치 동시 실행의 DB 연결·자원도 포함한다. quota 여유가 없으면 제한된 카나리 시험도 시작하지 않는다.

노드그룹 t3.large 3대는 기존 시험 시작 후보이며 최저비용 또는 충분한 용량이 입증된 선택이 아니다. 가동 기간·버스트 CPU·관측 저장·노드 장애 여유·NAT/ALB/RDS/AI를 포함한 비용을 검증한 뒤 생성한다. 연결 pool은 Spring당 최대 5를 시작안으로 검증하되 총 replica·후보·배치·관리/복원 연결을 합산해 DB 한도와 비교한다.

## 7. 배포·관측·복구 연결

Helm 공통 chart와 dev/prod values를 사용한다. CI는 검사·이미지 게시를, Argo CD는 동기화를 맡는다. 이미지 digest·프롬프트·실제 모델·데이터/schema 버전을 릴리스 묶음으로 기록한다. Secret은 Secrets Manager→ESO→Kubernetes Secret→환경변수 경로다.

카나리는 내부 추천 호출부의 stable/candidate 선택을 권고한다. Argo Rollouts/ALB 설치만으로 내부 추천 비율 제어가 구현됐다고 쓰지 않는다. 관측은 직접 메트릭·Prometheus/Grafana, Fluent Bit→CloudWatch Logs, OTel→X-Ray를 기준으로 하고 prod 운영 화면에는 전용 토큰 경로로 알림을 전달한다.

EKS 정리 대상과 DB·파일·백업·시크릿 보존 대상을 분리한다. DB 복원은 별도 인스턴스에서 검증하고 탈퇴/삭제 이력을 재적용한 뒤 공개한다. 복구 목표·정책·검증 시나리오는 별도 백업 문서를 따른다.

## 8. Phase 2 완료 범위·검증 계획

본 산출물은 서비스 책임·통신·데이터 소유권·환경/자원 정책·배포/관측/복구 경계를 정의한다. 실제 API 라우트 매핑·CNI 집행·기동 자원·DB 연결·동시 부하·비용·삭제/재생성은 Phase 3에서 시험한다.

구현 시험: 비허용 서비스/환경 접근 거부, 서비스별 DB 최소 권한, 내부 추천 비노출, 내부 알림 토큰·scope, 정상/실패 스트리밍·한도 정산·삭제 경합, 후보 추가 시 quota/DB 연결, EKS 재생성 후 데이터/시크릿/관측 복원.

## 근거

- [클러스터 설계 원본](https://app.notion.com/p/3f79e3e335cc80e886d5f04abb94bad4): 브라우저로 서비스 목록·환경 분리·자원 설명 재확인. 연결 도구에서는 404이므로 브라우저 확인 범위를 구분함.
- CI/CD·GitOps·시크릿 v1.2, GenAI↔CN v1.0, 관측 v1.0, 카나리/백업 v0.1.
- 일반 서비스 ERD v0.0.18, AI 연동 통합 검토 v0.1, 배치 실행·로컬 검증 v0.6, PD↔CN 운영 상태 v0.2.
- [Kubernetes NetworkPolicy](https://kubernetes.io/docs/concepts/services-networking/network-policies/): 지원 네트워크 플러그인과 허용 규칙 검증 필요.

원본 Notion·ERD·API를 덮어쓰지 않았다. 문서별 미정과 구현 연결 항목은 제출 묶음의 정합성 기록에 남긴다.
