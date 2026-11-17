# EC2 Pod·앱 지표 관측 실행 계획

2026-11-17 / docs #39의 1단계 / 정리: 조현우 / EC2 설치: 송준혁·김규진·조현우 공동 진행

## 목표와 현재 상태

첫 설치는 **EC2(k3s), observability 네임스페이스**다. 전 서비스 Pod의 CPU·메모리·재시작과 auth·content JVM 힙/비힙, chat 앱 지표를 시간 그래프로 본다. 설치 설정을 준비하는 단계이며 이 문서는 설치·수집 성공 보고가 아니다.

| 측정 환경 | 노드·서비스 메모리 | 의미와 제한 |
|---|---|---|
| 11/16 EC2 x86, t3.large 8GiB | 노드 44%(약 3.5GiB), auth 355Mi, content 334Mi, 두 JVM 서비스 limit 768Mi | 준혁님 docs#44 리뷰의 실측 보고. 작성자가 직접 재측정한 값은 아님. 평시 값이며 AI·적재·부하 최고치를 대신하지 않음 |
| 과거 kind, Apple Silicon/Rosetta | Pod 합계 약 3.3GiB, 노드 4,220Mi; auth 509Mi, content 507Mi | gitops#24·#26·#31의 과거 조건. x86 이미지 번역 비용이 섞이므로 EC2 용량 판단에 그대로 쓰지 않음 |

11/16 EC2 실측 3.5GiB에 관측 초기 limit 합계 1.75GiB를 더하면 약 5.25GiB다. 8GiB에서 첫 설치를 검토할 수 있는 근거이며 설치 후 메모리 최고치·MemoryPressure·재시작을 다시 본다. kind 설치를 선행하거나 16GiB 비교를 첫 설치 조건으로 두지 않는다.

## 1. 설치 구성·범위

| 구성 | 수집·역할 |
|---|---|
| Prometheus 단일 서버 | 30초 간격 수집, 규칙 평가. 단일 EC2 k3s용으로 최소 Helm chart를 gitops에서 관리 |
| Grafana 단일 서버 | 데이터 소스·대시보드 자동 등록, 익명 접근 끔 |
| kubelet/cAdvisor | 앱 수정 없이 **전체 네임스페이스의 전 서비스 Pod** CPU·메모리 시계열. 노드의 HTTPS 10250, CA·서비스 계정 인증 |
| kube-state-metrics 단일 서버 | Pod 재시작·상태·컨테이너 request/limit. Pod·node만 읽는 최소 RBAC |
| auth·content | 승인된 관측 이미지에서 observability 프로필, 내부 9091 `/actuator/prometheus`, **수집 전용 토큰** 보호 |
| chat API | `/internal/v1/metrics` 경로 유지. 현재 업무 내부 토큰을 쓰므로 전용 수집 자격 지원을 담당자와 확인한 뒤 별도 활성화. worker별 HTTP endpoint가 있다고 가정하지 않음 |
| 후속 | ops 앱 지표는 다음 주, recommend 앱 지표는 담당자 별도 요청. 둘의 **Pod 지표는 첫 설치부터** 포함 |

Alertmanager·Loki/CloudWatch·Tempo·node-exporter·Pushgateway는 이번 설치에 추가하지 않는다. 로그 방식은 CN 공동 결정 전이다. 알림 규칙 초안을 Prometheus에서 평가하되, 알림 수신·ops 자동 등록까지 완료됐다고 하지 않는다.

배포 설정은 공개 ureka-gitops, 설계·의사결정은 비공개 ureka-docs에 둔다. 계정 ID·ARN·사설 주소·비밀값은 공개 저장소에 쓰지 않는다. 도구 버전을 고정하고 공유 설치 전 이미지 digest/취약점과 실제 클러스터 지원을 검토한다.

## 2. 인증과 네트워크 경계

### JVM·chat 앱 수집

- auth#29·content#42는 Spring Boot 관리 버전의 Prometheus registry와 별도 관리 포트 9091을 추가한다. 기본 프로필은 health만 노출한다.
- 기존 업무 포트 8080·Service 80·healthz/readyz·JWT 규칙을 유지한다. 관측 프로필·수집 설정은 각 서비스의 승인 이미지가 나온 뒤 명시적으로 활성화한다.
- auth·content는 `METRICS_SCRAPE_TOKEN` → `ureka.observability.scrape-token`을 사용한다. 업무용 `INTERNAL_SERVICE_TOKEN`을 재사용하지 않고 서비스별 수집 값도 분리한다. 헤더 이름은 `X-Internal-Token`을 유지하되 지표 조회에 사용하는 값은 별도다. 빈 값·공백·잘못된 값·토큰 없음은 거절하며, 업무 토큰의 지표 조회와 수집 토큰의 `/internal` 접근도 거부 시험으로 확인한다.
- 수집 자격은 dev의 `ureka-auth-metrics`·`ureka-content-metrics` Secret(`METRICS_SCRAPE_TOKEN` 키)에 준비하고, Prometheus에는 필요한 수집 값만 observability의 `ureka-metrics-tokens` 파일로 마운트한다. 기존 업무 Secret을 그대로 복제하지 않는다. 실제 토큰은 Git·명령 인자·출력·ConfigMap에 넣지 않으며 Prometheus에는 Secret 조회 RBAC가 없다.
- 설치 준비 스크립트는 수집 값을 별도로 생성하고 기존 수집 값은 보존한다. 업무 토큰과의 동일 값·서비스 간 중복·빈 값·관측 측 불일치를 확인하면 덮어쓰지 않고 중단한다. 회전은 양쪽 Secret·앱 재기동·수집 복구 순서를 공동 검토한다.
- chat의 기존 내부 토큰을 Prometheus에 넘기면 업무 API 자격 공유 문제가 남는다. 목표에서 제외하지는 않지만, 전용 수집 자격 지원·승인 이미지·Secret 연결 확인 전에는 `appMetrics.chatEnabled=false`로 job과 토큰 파일 마운트를 끈다. 기존 업무 토큰으로 우회하지 않는다. 이 선행 조건은 chat 담당·CN과 별도 조율해야 하며 현재 완료로 표시하지 않는다.
- 9091은 Ingress·NodePort·hostPort·외부 포트로 공개하지 않는다. frontend의 업무 프록시에도 추가하지 않는다.
- **EC2의 k3s는 NetworkPolicy 강제 기능이 기본으로 켜져 있다.** kind의 CNI 부재 조건은 EC2 설치 보류 조건이 아니다. 다만 해당 서버에서 비활성화하지 않았는지와 규칙의 실제 효과는 규진님과 확인한다.
- 9091은 observability 네임스페이스의 지정 Prometheus Pod만 허용한다. 기존 다른 ingress 허용 정책과 합쳐져 넓어지지 않는지 검사한다. chat 8080은 업무 통신도 사용하므로 전체 업무 허용 목록과 함께 조율하고 전용 수집 자격의 지원도 확인한다.

### kubelet·클러스터 상태

Prometheus는 노드 목록 읽기와 `nodes/metrics` GET만 사용해 kubelet `/metrics/cadvisor`로 직접 접근한다. TLS 인증서 검증을 끄지 않는다. `nodes/proxy`는 폭넓은 kubelet API 권한이므로 주지 않는다. EC2 k3s의 kubelet webhook 인증·인가와 serving CA를 현장에서 확인한다. 오류가 나면 인증 경로를 수정하며 무조건 관리자 권한이나 insecure_skip_verify로 우회하지 않는다.

kube-state-metrics에는 pods·nodes의 get/list/watch만 허용하고 `--resources=pods,nodes`로 범위를 맞춘다. Secrets·ConfigMaps·쓰기 권한은 없다. Grafana에는 Kubernetes API 토큰을 마운트하지 않는다.

관측 UI는 ClusterIP만 만들고 CN 운영자의 명시적인 localhost port-forward와 SSM 터널로 확인한다. 공개 Ingress·NodePort·익명 Grafana는 사용하지 않는다. restricted Pod Security, 비root·읽기 전용 루트와 전용 데이터/tmp 볼륨을 유지한다.

## 3. 대시보드·지표 해석

| 그래프 | 수집 지표 / 예시 | 해석 |
|---|---|---|
| 전 Pod CPU | `sum by(namespace,pod)(rate(container_cpu_usage_seconds_total{container!="",container!="POD",image!=""}[5m]))` | CPU 코어 단위, 노드 간 namespace/pod 집계. rate 계산에 필요한 두 표본 전에는 데이터 없음 |
| 전 Pod 메모리 | `sum by(namespace,pod)(container_memory_working_set_bytes{container!="",container!="POD",image!=""})` | working set. RSS·JVM heap·전체 네이티브 메모리와 같지 않음 |
| 재시작 | `sum by(namespace,pod)(increase(kube_pod_container_status_restarts_total[15m]))` | 컨테이너 재시작 증가. 새 Pod로 교체되면 별개 Pod임을 유지 |
| request/limit | `kube_pod_container_resource_requests`, `kube_pod_container_resource_limits` | 메모리 bytes·CPU cores의 단위를 구분, 무제한/지표 없음은 0 한도로 표시하지 않음 |
| JVM heap/nonheap | `jvm_memory_used_bytes{area="heap"}` / `area="nonheap"` | application·instance·Pod별 풀 합계. nonheap은 힙 바깥 전체가 아님 |
| JVM 보조 | `jvm_memory_committed_bytes`, `jvm_memory_max_bytes`, `jvm_buffer_memory_used_bytes`, `jvm_threads_live_threads`, `process_uptime_seconds` | max=-1은 미정의; 직접 버퍼·스레드 스택·네이티브 사용량을 중복 합산하지 않음 |
| chat·수집 상태 | 실제 `/internal/v1/metrics`의 HTTP·작업 상태·AI 호출/토큰, `up` | 실제 label과 단위를 확인. 사용자 질문 성공률이나 답변 완료 p95로 확대 해석하지 않음 |

namespace·Pod/instance·시간 범위를 제공한다. 수집 중단을 `or vector(0)` 등으로 0Mi에 연결하지 않는다. 재시작/Pod 교체 전후를 구분한다. heap/nonheap을 working set에서 뺀 값을 정확한 네이티브 메모리라고 부르지 않는다.

chat은 먼저 API의 단일 집계 대상을 수집한다. DB 기반 작업/AI 지표를 API·worker replica마다 합산하면 중복되므로 임의로 전체 replica 합계를 만들지 않는다. HTTP histogram bucket이 없으면 p95를 만들지 않는다. HTTP 시간 계측 범위와 SSE 최종 완료 시간을 구분한다. token label은 현재 코드의 `stage/outcome/type`과 대조하며 개인정보·질문 원문·토큰을 label에 넣지 않는다.

## 4. 초기 자원·보관 예산

아래 값은 **초기 배정 제안이며 실측이 아니다.** kube-state-metrics를 포함해 기존 총 limit 1.75GiB 안에서 Grafana 배정을 조정한다. 준혁님 리뷰 후 확정한다.

| 도구 | memory request | memory limit | CPU request / limit | 저장 |
|---|---:|---:|---:|---:|
| Prometheus | 512Mi | 1Gi | 100m / 500m | PVC 5Gi, 3일/2GB 상한 |
| Grafana | 384Mi | 512Mi | 100m / 500m | PVC 1Gi |
| kube-state-metrics | 128Mi | 256Mi | 50m / 200m | 영속 저장 없음 |
| 합계 | **1Gi** | **1.75Gi** | **250m / 1.2 CPU** | **6Gi** |

보관 상한은 시간·크기 중 먼저 도달한 조건이다. WAL·압축 공간은 따로 남기며 디스크 제한이 RAM 한도를 대신하지 않는다. local-path PVC는 EC2 중지/시작에는 남지만 노드·루트 디스크 재생성 시 복구를 보장하지 않는다. 백업 작업은 규진님 후속 범위다. `down -v`, PVC 삭제로 정리하지 않는다.

설치 전/후 `kubectl top node`, `kubectl top pods -A --containers`, `kubectl describe node`로 requests/allocatable·MemoryPressure·디스크를 확인한다. 평시 및 가입·검색 반복 작업에서 Prometheus head series·도구 메모리·CPU·재시작을 기록한다. 첫 설치에 Gemini 유료 호출이나 부하 테스트를 임의 실행하지 않는다. 11/30~12/01 EKS 부하 시험은 그래프가 준비된 뒤 별도 합의로 진행한다.

## 5. 초기 알림과 이번 주 완료 조건

초기 규칙은 수집 실패 5분, Pod 재시작 증가, 메모리 limit 대비 working set 85% 지속 등을 검토한다. 임계값은 사용자 트래픽 실측 전의 초안이며 노이즈와 점검 시간 처리 규칙을 설치 후 조정한다. Prometheus 규칙 평가와 실제 수신 채널 전달은 별도 단계다.

1. docs#44 네 가지 수정 반영 → 준혁님 검토·승인.
2. auth#29·content#42 Ready for review → 준혁님 관측/내부 보호 검토 → 서비스 담당의 업무 API·기존 인증 규칙 유지 확인. 이 순서를 지킨다. 11/17 추가 요청인 전용 수집 토큰·정확한 거부 코드/지표 본문 미포함·관리 health 상세 비노출·비활성 프로필의 실제 포트 미개방 시험을 반영하고 새 CI 결과로 재검토한다.
3. gitops 설치 PR: 버전·resources·PVC·RBAC·NetworkPolicy·대시보드·규칙·9091 연결. 승인 전 자동 설치를 켜지 않는다. 서비스 승인 이미지 digest 반영 후 앱 수집을 활성화한다.
4. EC2 가동·접속은 준혁님, NetworkPolicy 허용/차단 시험은 규진님과 함께, 지표·화면 검증과 기록은 현우가 담당한다. 팀원 ReadOnlyAccess로 EC2를 켜거나 설치할 수 있다고 가정하지 않는다.
5. local#18은 **Docker Compose 선택 구성**이며 kind 설치 manifest가 아니다. EC2 필수 경로가 아니므로 Draft 후순위로 유지한다.

- [ ] 전 서비스 Pod의 CPU·메모리·재시작 그래프가 실제 데이터로 갱신됨(ops·recommend 포함)
- [ ] auth·content JVM·chat 수집이 up=1, 서비스·Pod 식별 및 시계열 중복 없음
- [ ] 토큰 없음/오류·업무 토큰의 지표 조회·수집 토큰의 업무 내부 API 호출은 거절, 업무 포트에서 지표 본문 없음, 허용되지 않은 Pod는 9091 차단
- [ ] Prometheus의 노드·클러스터 조회는 최소 RBAC, kubelet TLS·인증 성공
- [ ] 수집 중단을 0으로 위장하지 않고 재기동/교체를 구분
- [ ] Grafana 인증 필요·외부 노출 없음·대시보드 Git 복원·PVC 보관 확인
- [ ] 관측 추가 전후 메모리·CPU·디스크·OOM/재시작·버전·환경·측정 기간 기록

SLO·Error Budget, 사용자 답변 최종 성공률/p95, 보안 알림, 큐 모니터링, 로그, 알림→ops 자동 수신·해제는 docs#39 후속으로 남긴다. 첫 그래프 설치로 전체 관측 업무를 완료 처리하지 않는다.

## 6. 기존 준비와 출처

auth#29·content#42는 임의 업무/관리 포트 통합 테스트에서 수집 전용 인증·heap/nonheap·기본 프로필 미노출·기존 probe/업무 인증을 검사한다. 기존 CI 성공은 수정 전 결과이며, 토큰 분리·보강 시험을 반영한 새 커밋의 CI 결과는 각 PR에서 확인한다. Ready 전환과 코드 시험은 EC2 배포·화면 확인 성공과 다르다.

규진님의 로컬 chat 체험판은 Grafana provisioning과 쿼리 구조의 참고 자료다. `host.docker.internal`, 익명 Viewer, 보관/자원 미설정은 EC2에 그대로 옮기지 않는다. 컨테이너 실행을 대신한 코드·설정 검토 기록과 실제 수집 성공 기록을 구분한다.

## 참고

- [상위 관측 설계 docs#39](https://github.com/kdt-ureka/ureka-docs/issues/39)
- [이번 계획 docs#44 / 11/16 EC2 실측 및 네 가지 요청 리뷰](https://github.com/kdt-ureka/ureka-docs/pull/44)
- [EC2 배치 gitops#32](https://github.com/kdt-ureka/ureka-gitops/issues/32)
- [auth#29](https://github.com/kdt-ureka/ureka-auth/pull/29) / [content#42](https://github.com/kdt-ureka/ureka-content/pull/42) / [선택 Compose local#18](https://github.com/kdt-ureka/ureka-local/pull/18)
- [Spring Boot metrics](https://docs.spring.io/spring-boot/reference/actuator/metrics.html)
- [Prometheus 설정](https://prometheus.io/docs/prometheus/latest/configuration/configuration/)
- [Prometheus 저장 정책](https://prometheus.io/docs/prometheus/latest/storage/)
- [Kubelet 인증·인가와 nodes/metrics](https://kubernetes.io/docs/reference/access-authn-authz/kubelet-authn-authz/)
- [Grafana 설치](https://grafana.com/docs/grafana/latest/setup-grafana/installation/)
