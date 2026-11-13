# auth·content 메모리 관측 실행 계획

2026-11-13 / docs #39의 1단계 / 담당: 조현우 / 설치: 송준혁님과 공동 진행

## 목표와 현재 상태

첫 목표는 auth·content의 **힙(객체를 저장하는 공간)**과 **비힙(클래스·실행 코드 등을 저장하는 공간)** 사용량을 시간 그래프로 보는 것이다. 재시작 원인을 관측으로 확인하고, 공유 EC2 환경에 필요한 메모리를 판단할 근거를 남긴다. 이 문서는 설치 전 계획이며 배포·성능 검증 완료 보고가 아니다.

- gitops #24 측정: kind Pod 합계 약 3.3GiB, 노드 사용량 4,220Mi. Docker Desktop 할당 7.75GiB. AI 꺼짐·추천 mock·부하 없음·20초 간격 3회라는 제한된 조건이다.
- 당시 auth 509Mi, content 507Mi이며 한도 512Mi에서 OOMKilled가 발생했다. #26은 두 서비스의 request를 512Mi, limit을 768Mi로 올리는 완화 조치다.
- 이 수치는 설치 직전의 현재값이 아니다. #26 반영 후 새로 측정한다. MaxRAMPercentage=70은 실제 사용량이 아닌 최대 힙의 비율이다.
- 현재 서비스에 Actuator는 있지만 Prometheus 수집 형식과 인증 경로가 준비됐는지는 각 서비스 변경 PR에서 검증해야 한다. metrics-server의 kubectl top만으로 JVM 힙·비힙은 분리되지 않는다.

## 1. 설치 구성

| 구성 | 제안 | 역할 |
|---|---|---|
| Prometheus | 단일 서버 1개 / prometheus-community/prometheus chart | auth·content 지표를 30초 간격으로 수집 |
| Grafana | 1개 / grafana/grafana chart | 서비스·인스턴스별 메모리 그래프 |
| 저장 공간 | Prometheus PVC 5Gi, Grafana PVC 1Gi | 지표 3일 보관, 대시보드·접속 설정 유지 |
| Prometheus 보관 상한 | 3일 또는 2GB 중 먼저 도달하는 조건 | WAL·압축 작업 공간을 별도로 남김. 디스크 한도가 RAM 사용량을 제한하는 것은 아님 |
| 접속 | 내부 ClusterIP, 운영자 port-forward | 외부 Ingress·NodePort·익명 Grafana 접속 없음 |

처음에는 auth·content와 Prometheus 자체 상태만 수집한다. Alertmanager·Loki·Tempo·X-Ray·node-exporter·Pushgateway·kube-state-metrics는 이번 단계에 설치하지 않는다. chart의 부속 구성 기본 설치를 명시적으로 끈다. 통합 스택 전체를 설치하지 않는다. 정확한 chart·image 버전과 digest, 지원 values 키는 설치 PR에서 고정하고 렌더링 결과로 확인한다.

지표 수집과 Grafana 데이터 소스·대시보드는 GitOps로 관리한다. 설계 문서는 비공개 ureka-docs, 배포 설정은 ureka-gitops에 둔다. 기존 앱의 비root·읽기 전용 루트 파일 시스템 조건을 유지하며, 관측 도구가 필요한 쓰기 경로는 전용 volume으로 분리해 설치 전에 시험한다.

## 2. auth·content에 필요한 준비

1. Spring Boot가 관리하는 버전의 `io.micrometer:micrometer-registry-prometheus` 의존성을 추가한다. 라이브러리 버전을 별도로 올리지 않는다.
2. 관리용 포트 9091에 `/actuator/prometheus`를 제공하는 구성을 제안한다. 업무 API의 8080·Service 포트·healthz/readyz probe는 유지하고, 분리 포트 적용 후 기존 probe도 다시 확인한다.
3. `management.metrics.tags.application=${spring.application.name}`으로 서비스 이름을 붙이고, 수집 설정에 namespace·pod·instance 구분을 남긴다. 사용자·이메일·토큰·요청 원문은 label에 넣지 않는다.
4. auth의 Spring Security와 공통 AccessTokenFilter가 관리 포트의 수집 요청을 막지 않는지 확인한다. 사용자 JWT나 일반 사용자 로그인에 의존하지 않는 별도 관리 경로 인증을 서비스 담당과 구현한다. 업무 API의 인증 규칙은 그대로 유지한다.
5. 관리 포트는 Prometheus의 선택된 Pod만 접근하도록 NetworkPolicy와 실제 적용 가능한 네트워크 구성을 함께 확인한다. NetworkPolicy를 강제하는 CNI가 없으면 정책 파일만으로 보호됐다고 판단하지 않는다. 그 경우 내부 수집 인증을 먼저 구현하거나 설치를 보류한다. 포트를 외부에 열어 해결하지 않는다.
6. `/actuator/metrics/jvm.memory.used?tag=area:heap`과 `area:nonheap`은 진단 확인용이다. 상시 수집은 JSON metrics가 아닌 `/actuator/prometheus`를 사용한다. 진단 metrics endpoint는 상시 공개하지 않는다.

### 화면에 표시할 지표

| 화면 | Actuator 이름 / Prometheus 예시 | 해석 |
|---|---|---|
| 힙 사용량 | jvm.memory.used / jvm_memory_used_bytes, area=heap | 객체 저장 공간의 현재 사용량 |
| 비힙 사용량 | jvm.memory.used / jvm_memory_used_bytes, area=nonheap | Metaspace·Code Cache 등. **힙 바깥 전체가 아님** |
| 확보한 메모리 | jvm.memory.committed / jvm_memory_committed_bytes | JVM이 사용하도록 확보한 공간, used와 구분 |
| 최대값 | jvm.memory.max / jvm_memory_max_bytes | 실제 노출값을 확인. -1(정의되지 않음)을 용량으로 더하지 않음 |
| 직접·매핑 버퍼 | jvm.buffer.memory.used / jvm_buffer_memory_used_bytes | 비힙 그래프에 잡히지 않는 부분을 보완 |
| 스레드 수 | jvm.threads.live / jvm_threads_live_threads | 스레드 증가 추세. 스택 바이트의 정확한 합계는 아님 |
| 수집·기동 상태 | up, process.uptime / process_uptime_seconds | 수집 단절과 프로세스 재기동 구분 |

비힙 합계만 보고 스레드 스택·직접 버퍼·네이티브 메모리·컨테이너 캐시까지 설명했다고 하지 않는다. 첫 단계에서는 같은 시각의 `kubectl top pod/node`, OOMKilled·재시작 횟수와 함께 비교한다. metrics-server 값을 Prometheus에 자동 보관하는 구성은 이번 설치에 포함되지 않는다.

컨테이너 전체 사용량의 연속 그래프가 필요하면 kubelet/cAdvisor의 수집 인증·RBAC·대상 범위를 후속으로 정한다. 이때 `container_memory_working_set_bytes` 같은 지표의 의미를 명시한다. 전체 사용량에서 heap·nonheap을 뺀 값을 정확한 네이티브 사용량이라고 부르지 않는다.

추가 원인 분석에 NMT가 필요하면 서비스 담당과 별도로 진행한다. 현재 JRE 이미지에서 jcmd 이용 가능 여부, 재기동·측정 부하를 먼저 확인한다. NMT도 외부 네이티브 코드의 모든 메모리를 측정하지 않는다.

### 대시보드와 쿼리 예시

auth·content 선택, Pod/instance 선택, 시간 범위를 제공한다. 아래 이름과 label은 설치 후 실제 scrape 결과와 대조한다.

```promql
sum by (application, instance) (
  jvm_memory_used_bytes{application=~"ureka-(auth|content)", area="heap"}
) / 1024^2
```

```promql
sum by (application, instance) (
  jvm_memory_used_bytes{application=~"ureka-(auth|content)", area="nonheap"}
) / 1024^2
```

힙·비힙·버퍼는 별도 패널로 표시한다. 재시작한 Pod의 전후를 한 프로세스의 연속값처럼 연결하지 않는다. 768Mi 컨테이너 한도와 heap 최대값은 서로 다른 값으로 설명한다. 한도 수치를 표시하면 배포 values에서 가져온 값인지 고정 참고선인지 적고, 변경 시 함께 갱신한다.

## 3. 메모리·디스크 예산과 설치 전 판단

아래는 **초기 배정 제안**이며 실측값이 아니다. 두 도구의 합계와 컨테이너 한도는 구분한다. Grafana 공식 최소 메모리 512MB를 참고하되 실제 환경에서는 다시 측정한다.

| 도구 | memory request | memory limit | CPU request / limit | 디스크 |
|---|---:|---:|---:|---:|
| Prometheus | 512Mi | 1Gi | 100m / 500m | 5Gi |
| Grafana | 512Mi | 768Mi | 100m / 500m | 1Gi |
| 추가 합계 | **1Gi** | **1.75Gi** | **200m / 1 CPU** | **6Gi** |

Prometheus 메모리는 수집 시계열 수와 쿼리에 따라 변한다. auth·content의 풀별 지표도 여러 시계열을 만든다. 추가 후 `prometheus_tsdb_head_series`, Prometheus 자체 메모리, Grafana Pod 메모리와 재시작을 기록한다. 한도에 붙으면 무작정 상향하지 않고 대상·label·패널·수집 간격을 먼저 점검한다.

### kind 설치 전 — 준혁님과 함께 확인

```sh
docker info --format '{{.MemTotal}}'
docker stats --no-stream
kubectl top nodes
kubectl top pods -A --containers
kubectl describe node
```

실행 중인 context가 대상 kind인지 먼저 확인한다. Docker 전체 할당량, kind 외 컨테이너, 노드 현재 사용량·할당 가능량·스케줄링 request를 구분한다. 위 명령은 사용자의 Mac/kind에서 실행해야 하며 이 계획 작성 환경에서는 실행하지 않았다.

설치 판단 제안: 관측 도구 최대 배정 1.75Gi를 더한 뒤에도 Docker/노드에 **최소 1Gi 여유**를 남기고 MemoryPressure가 없어야 한다. request 증가로 두 Pod를 실제 배치할 수 있는지도 확인한다. 부족하면 설치를 미루고 Docker 할당 조정 또는 불필요한 컨테이너 종료를 같이 판단한다.

기존 4,220Mi 노드 사용량에 auth·content 상향분을 보수적으로 512Mi, 관측 한도 1,792Mi로 더하면 약 6.37Gi이다. 과거 할당 7.75Gi에서 산술 여유는 약 1.38Gi지만, **서로 다른 시점의 실측·한도를 섞은 임시 추정**이다. 설치 가능 판정이나 OOM이 없다는 근거로 쓰지 않는다.

### 공유 EC2 크기 검토

현재는 다음 주 공유 EC2(k3s) 배치 검토이며 AWS 생성·인스턴스 크기 확정 요청이 아니다. kind의 컨트롤 플레인 사용량을 k3s로 그대로 복사하지 않는다.

- gitops #24의 앱 limit 합계 약 4.5Gi + Argo CD 약 0.5Gi + k3s/OS 임시 예산 1Gi + 관측 limit 1.75Gi = **약 7.75Gi**이다. 이는 측정·예산이 섞인 검토용 합계다.
- 8Gi 인스턴스는 이 예산만으로도 여유가 거의 없다. 실제 사용량이 더 낮을 수 있지만, AI·실제 추천·적재 작업을 켰을 때 충분하다고 볼 근거도 없다.
- **16Gi를 비교 기준 후보**로 두고 켜 두는 시간·비용과 함께 결정한다. 확정 전에 새 메모리 측정표, 전체 requests/limits, 실제 부하 최고치, CPU와 디스크를 준혁님과 검토한다.
- 평시 30분 + 가입·로그인·검색 등 합의한 반복 작업 30분의 평균/최댓값과 관측 도구 자체 사용량을 남긴다. 실제 Gemini 호출은 이번 JVM 메모리 시험에 필요하지 않으며 호출하지 않는다. 이 결과를 동시 사용자 성능 검증으로 대신하지 않는다.


## 4. 규진님 chat 지표 체험판에서 활용할 부분

2026-11-13 공유한 `ureka-obs-demo.zip`은 기존 chat 지표를 Prometheus와 Grafana로 연결하는 **별도 로컬 Compose 체험판**이다. README에는 로컬 Docker에서 확인했다고 적혀 있으나, 이 계획 검토에서는 파일·쿼리와 현재 chat 코드를 대조했으며 컨테이너를 직접 실행하지 않았다. auth·content JVM 그래프나 kind 배포 검증을 완료한 자료는 아니다.

| 부분 | 활용 방향 |
|---|---|
| Grafana 데이터 소스·대시보드 자동 등록 | provisioning 구조와 데이터 소스 UID 연결을 참고. 첫 대시보드는 auth·content의 JVM 지표로 작성 |
| chat 수집 설정 | 현재 내부 인증값을 파일로 읽는 구성은 로컬 chat 확인용으로 참고. 공유 환경의 서비스 주소·인증·보호 정책은 별도 검증 |
| 수집 성공·작업 상태·AI 사용량 패널 | chat을 추가하는 후속 단계의 초안으로 활용. 이번 첫 설치에 chat을 자동으로 추가하지 않음 |
| p95 패널 | bucket이 없어 데이터가 나오지 않는다는 제한을 명확히 밝힌 점을 유지. 계산 가능한 p95로 표시하지 않음 |

가져올 때 아래 사항을 보완한다.

- 체험판은 `host.docker.internal:8082`를 바라본다. 이는 해당 로컬 구성의 주소이며 kind 서비스 주소로 그대로 사용할 수 없다.
- Grafana는 localhost 접속에 한해 익명 Viewer를 켜 둔 체험 구성이다. 공유 배포는 기존 계획대로 익명 접근을 끄고 인증한다.
- 도구의 resources, 이미지 digest 고정, 실제 지표 보관 volume을 추가한다. 현재 Compose에는 resource 한도와 명시적인 지표 데이터 volume이 없다. `down -v`로 데이터를 지운 결과를 보관·복원 검증으로 판단하지 않는다.
- AI 토큰 그래프의 legend가 `{{kind}}`를 사용하지만 현재 chat 코드는 `type` label을 낸다. `{{stage}}/{{outcome}}/{{type}}`처럼 실제 label과 맞추고, 호출 수와 토큰 수는 단위가 달라 패널을 분리한다.
- 평균 시간 쿼리는 현재 chat HTTP 계측의 평균이다. 해당 계측은 스트림 답변 완료까지의 전체 시간을 재지 않으므로 제목을 **HTTP 응답 시작까지의 평균 시간** 등 측정 범위에 맞추고, 사용자에게 답변이 모두 전달되는 시간이나 SLO 근거로 사용하지 않는다.
- 요청 수에는 health·지표 수집 호출도 섞인다. 이를 사용자 대화 요청 수·정상 완료율로 표시하지 않는다.
- DB 기반 AI 사용량과 작업 상태를 여러 replica에서 수집하면 동일 값이 중복될 수 있다. 후속 chat 수집 단계에서 단일 집계 대상과 합산 규칙을 먼저 정한다.
- 실제 토큰 파일은 저장소에 넣지 않는다. 체험판에 .gitignore가 없으므로 로컬 재사용 시 토큰 파일 제외를 먼저 설정한다.
- README의 Alertmanager 인증 불일치 지적은 후속 검토 항목으로 남긴다. 현재 API 명세의 결정 #15는 토큰 없음이며, 문서에 `alerts:write`를 확정 기준으로 추가하지 않는다. NetworkPolicy 강제·차단 시험 전 토큰 제거를 진행하지 않으며, 관측 인증 방식은 최신 계약·배포 조건과 함께 맞춘다.

## 5. 진행 순서와 완료 조건

| 순서 | 작업 | 진행 |
|---|---|---|
| 1 | 공개 공지 API 수정·테스트·승인 및 kind 반영 | ops #20 / PR #21, 관측 설치와 분리 |
| 2 | 이 계획의 도구·메모리·수집 인증 경로 검토 | 현우 정리, 준혁과 설치 범위 확인 |
| 3 | auth·content Prometheus 의존성·관리 포트·보호 설정 PR | 서비스 담당과 현우·준혁 협업, 승인 후 반영 |
| 4 | Docker·kind 여유와 기존 메모리 조정 결과 재측정 | 준혁님 환경에서 공동 확인 |
| 5 | 버전 고정·최소 구성 Helm values 및 Argo CD 설정 PR | 준혁과 함께 설치, 직접 apply로 GitOps 상태를 우회하지 않음 |
| 6 | 대시보드·보관 설정·동작 및 자원 검증 | 현우 정리, 재현 증거를 docs #39에 연결 |

- [ ] auth·content scrape가 모두 up=1이며 비회원 업무 경로로 수집 endpoint에 접근할 수 없음
- [ ] 두 서비스의 힙·비힙 그래프가 실제 요청 전후로 갱신됨. 버퍼·스레드 수 표시와 한계를 설명
- [ ] 메모리 합계는 서비스 인스턴스를 구분하고 중복 scrape하지 않음
- [ ] 수집 중단 시 0Mi가 아닌 데이터 없음/끊김으로 표시. 재기동 시 instance·uptime 변화 확인
- [ ] 정상·점검 시험 전후 Pod 메모리·재시작·OOMKilled와 Docker/노드 여유를 기록
- [ ] Grafana 익명 접근 차단, 외부 노출 없음, 허용되지 않은 Pod의 수집 접근 거부 확인
- [ ] 대시보드와 데이터 소스가 Git으로 복원되고 PVC의 3일/용량 보관 설정 확인
- [ ] 관측 추가 전후 사용량과 환경·버전·조건·기간을 남겨 EC2 크기 결정에 전달

SLO 최종 성공률·p95, AI 사용량 중복 제거, 자동 알림→ops 수신·해제는 docs #39의 후속 단계로 유지한다. 이번 메모리 대시보드만으로 그 작업들을 완료 처리하지 않는다.

## 6. 구현 준비 현황 (2026-11-13)

- [auth #28 / PR #29](https://github.com/kdt-ureka/ureka-auth/pull/29): observability 프로필·내부 인증 관리 지표·회귀 테스트를 초안으로 준비.
- [content #41 / PR #42](https://github.com/kdt-ureka/ureka-content/pull/42): 같은 방식으로 준비. 기존 JVM 메모리 한도와 업무 JWT 규칙은 변경하지 않음.
- [local #17 / PR #18](https://github.com/kdt-ureka/ureka-local/pull/18): 선택 Compose overlay, 대시보드 8개 패널, 시크릿 준비, 실행 안내. Python 12개 통과·실제 mock 스택이 필요한 2개 skipped. JSON·YAML 점검 통과.
- [auth CI #44](https://github.com/kdt-ureka/ureka-auth/actions/runs/43356807034)·[content CI #71](https://github.com/kdt-ureka/ureka-content/actions/runs/43356842023)의 `test bootJar`가 통과했다. 실제 임의 포트에서 내부 인증·힙/비힙 지표·기본 프로필 미노출·기존 probe/업무 인증을 검증했다.
- 세 구현 PR은 초안이다. 서비스 담당 승인은 아직 받지 않았으며, 초안 정책에 따라 Docker 이미지 빌드·Trivy 검사는 생략됐다. 테스트 통과는 Compose·kind 수집이나 설치 완료를 뜻하지 않는다.
- 로컬 이미지는 공식 릴리스에서 확인한 Prometheus v3.16.0·Grafana 13.3.1 태그를 사용한다. 공유 배포 전 digest·이미지 취약점·Helm 버전을 별도로 확인한다.
- Docker Compose config·promtool·실제 도구 실행·Grafana 화면은 아직 미검증이다. Docker/kind 메모리 확인과 설치는 준혁님과 함께 진행한다.

## 참고 자료

- [상위 설계 검토 docs #39](https://github.com/kdt-ureka/ureka-docs/issues/39)
- [kind 메모리 측정 gitops #24](https://github.com/kdt-ureka/ureka-gitops/pull/24)
- [auth·content 메모리 상향 gitops #26](https://github.com/kdt-ureka/ureka-gitops/pull/26)
- [Spring Boot 3.5 Prometheus endpoint](https://docs.spring.io/spring-boot/3.5/api/rest/actuator/prometheus.html)
- [Spring Boot metrics](https://docs.spring.io/spring-boot/reference/actuator/metrics.html)
- [Grafana 설치·메모리 조건](https://grafana.com/docs/grafana/latest/setup-grafana/installation/)
- [Prometheus 저장·보관 정책](https://prometheus.io/docs/prometheus/latest/storage/)
- [Java 21 Native Memory Tracking 한계](https://docs.oracle.com/en/java/javase/21/vm/native-memory-tracking.html)
