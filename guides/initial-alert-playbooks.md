# 초기 관측 알림 장애 대응 플레이북

**상태: 검토 전 초안 / 2026-11-20 / 작성: 조현우 / docs#39·#44 후속, docs#56**

이 문서는 EC2(k3s)의 관측 알림과 서비스 장애를 위한 **대응 초안**이다. 팀에서 확인한 EC2 대시보드와 LLM 장애 사례를 반영했다. 아래 장애 대응 절차와 추가 알림 4개의 EC2 리허설 결과는 공동 검증 후 보완한다.

## 1. 사용 전제·책임

- 기준은 docs#44 계획과 GitOps `main`의 [`charts/ureka-observability/files/rules.yml`](https://github.com/kdt-ureka/ureka-gitops/blob/main/charts/ureka-observability/files/rules.yml)이다. 2026-11-18 확인 시 `main` HEAD는 [`95d0a0b`](https://github.com/kdt-ureka/ureka-gitops/commit/95d0a0b2f4c7ebdb31eea1c7c01662e03d9954de)였고, 이 파일의 3개 규칙(이름·쿼리·`for`·`severity`·`summary`)은 아래 표와 일치했다. 배포된 Prometheus가 이 커밋을 사용 중인지, 아래 알림이 현재 공유 환경에서 발생 중인지는 별도로 확인한다.
- Prometheus 규칙 **평가**와 Discord 등으로의 **알림 전달**은 별개다. 첫 설치 초안에는 Alertmanager·수신 채널·ops 자동 등록이 없다. 규칙 화면에서 보이는 firing을 자동 전송 완료로 기록하지 않는다.
- 담당: 현우는 지표·상황 기록·플레이북 정리, 준혁은 플랫폼·권한·공유 환경 변경 조율, 규진은 배포·복구·네트워크 차단 시험. 앱 원인 확인은 auth(규진), content(담당 AI팀), chat(박준우), recommend(나종원), ops(현우)와 함께 한다. 실제 호출·공지 담당과 수신 채널은 팀 협의 후 확정한다.
- 아래 kubectl 명령은 **준혁님이 연결한 EC2의 CN 셸**에서만 실행하는 읽기 전용 예시다. 현우의 AWS ReadOnlyAccess만으로 EC2를 켜거나 셸·Kubernetes에 접근할 수 있다는 뜻이 아니다. 개인 Mac의 `gamehouse` 등 다른 context에서 실행하지 않는다.
- 재시작·삭제·스케일·롤백·메모리 상향·Secret 교체·NetworkPolicy 수정·EC2 가동/중지는 이 문서의 명령에 넣지 않는다. 필요한 변경은 담당자와 합의하고 GitOps 리뷰·적용 절차를 따른다. 긴급 절차·대리 승인자는 아직 확정하지 않았다.

## 2. 초기 알림의 정확한 뜻

임계값을 선택한 근거, 점검 중 처리와 오탐·누락 조정안은 [초기 알림 규칙 정책 초안](initial-alert-policy.md)에 분리했다. 두 문서 모두 팀 검토·EC2 검증 전 제안이다.

세 규칙은 초기 제안이며 실측 근거가 충분한 운영 임계값은 아니다. `for`는 매 평가마다 조건이 연속 유지되어야 하는 시간이고, 발생 시간을 소급해 보장하지 않는다.

| 알림 | GitOps main 조건 | 해석·핵심 한계 |
|---|---|---|
| `ScrapeTargetDown` | `up == 0`, 5분 유지 | 등록된 대상 수집 실패. 서비스 장애일 수도 있고 인증·TLS·정책·관측 자체 문제일 수도 있음. discovery에서 대상이 아예 사라지면 `up=0`이 남지 않아 탐지하지 못할 수 있음 |
| `PodRestarted` | Pod별 `increase(kube_pod_container_status_restarts_total[15m])` 합계가 0보다 큼, 2분 유지 | 최근 15분 창의 컨테이너 재시작 증가. 증가값은 보간 때문에 소수일 수 있음. Pod 교체는 새 시계열이므로 이전 Pod 재시작과 같지 않음. 실제 원인이 OOM인지 별도 확인 |
| `PodMemoryNearLimit` | Pod별 working set / Pod별 memory limit 합계가 0.8보다 큼(80%), 10분 유지 (gitops#137에서 0.85→0.8) | working set과 한도의 비교. JVM heap 비율이나 정확한 네이티브 사용량이 아님. 일부 컨테이너 limit 누락·0·지표 단절이면 분모가 불완전해져 과대/누락 경보 가능 |

세 규칙의 `severity=warning`은 초안 label이다. 사용자 영향도나 대응 등급을 자동으로 확정하지 않는다. 수집 실패와 실제 사용자 실패, 예정된 배포와 예상치 못한 재시작을 구분한다. 알림 전달이 시작되면 영향 범위·반복 빈도·대응 시간을 보고 지속 시간과 임계값을 조정한다.

### #45에서 추가할 규칙

| 알림 | 조건 | 대응 |
|---|---|---|
| `PodNotReady` | Ready=false인 Job 외 Pod가 5분 지속 (warning) | [Pod 크래시·시작 실패](#pod-crash) |
| `ContainerStuckWaiting` | 크래시 반복, 이미지 다운로드 또는 컨테이너 설정 오류로 3분 대기 (critical) | [Pod 크래시·시작 실패](#pod-crash) |
| `NodeNotReady` | 노드의 Ready 상태가 5분간 true가 아님 (critical) | [노드 준비 상태·메모리 예약률](#node-health) |
| `NodeMemoryRequestsHigh` | 전체 노드 기준 메모리 예약률 85% 초과가 10분 지속 (warning) | [노드 준비 상태·메모리 예약률](#node-health) |

### gitops#137에서 추가한 규칙

| 알림 | 조건 | 대응 |
|---|---|---|
| `PodCpuNearLimit` | Pod별 CPU 사용량(`rate` 5분) / Pod별 CPU limit 합계가 0.8보다 큼(80%), 10분 지속 (warning) | [CPU 한도 접근](#pod-cpu-near-limit) |

## 3. 공통 초동 확인·증거

1. 시각(KST와 원본 시간대), 알림명, namespace/Pod/container/job/instance, pending/firing 시작, 관측 화면 시간 범위를 기록한다. label에 없는 Pod를 추정해서 적지 않는다.
2. EC2가 예정대로 중지된 상태인지, 점검·배포 중인지, 서비스의 오류 보고가 있는지 확인한다. 승인된 중지 시간을 장애로 자동 처리하지 않는다. 실제 켜기/접속은 준혁님 담당이다.
3. 알림의 Prometheus·Grafana가 살아 있는지, 대상 목록에서 한 서비스만 실패했는지 전부 실패했는지 본다. 데이터 없음과 0을 구분한다.
4. 해당 Pod/노드의 현재 상태·이벤트·종료 원인을 읽고, 필요하면 직전 컨테이너 로그를 먼저 보존한다. 모든 로그에서 토큰·이메일·질문 원문 등 민감값을 가린다. Secret, 전체 env, 인증 헤더를 진단용으로 출력하지 않는다.
5. 영향 범위와 근거를 담당자에게 전달한다. 증거 없이 재시작·메모리 증설을 먼저 하지 않는다. 이 문서에는 장애 통보·공지·유료 API 호출을 자동 실행하는 기능이 없다.

### EC2 CN 셸의 대상 확인

아래 블록은 실제 접근 권한이 있는 공동 확인 시간에만 실행한다. 작성 과정에서는 실행하지 않았다.

```sh
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl --context default config current-context
kubectl --context default get nodes -o wide
kubectl --context default -n argocd get applications
kubectl --context default -n observability get pods,pvc
kubectl --context default top nodes
kubectl --context default top pods -A --containers
```

노드 이름·아키텍처·환경을 공동 설치 기록과 대조한다. `top`은 현재값이고 과거 최고치를 복원하지 않는다. Metrics API가 없거나 거절되면 관측 자료 미확보로 기록하며, 다른 환경 수치로 대신하지 않는다.

### 특정 Pod의 읽기 전용 확인

`incident_pod`를 알림 또는 조회 결과의 실제 이름으로 바꾼다. 앱 컨테이너 기본 이름은 공통 차트의 `app`이며 관측 도구는 이름이 다르므로 `containerStatuses`에서 확인한다.

```sh
incident_namespace=dev
incident_pod=REPLACE_WITH_POD_NAME
incident_container=app
kubectl --context default -n "$incident_namespace" get pod "$incident_pod" -o wide
kubectl --context default -n "$incident_namespace" get pod "$incident_pod" -o jsonpath='{range .status.containerStatuses[*]}{.name}{"\t"}{.restartCount}{"\t"}{.state}{"\t"}{.lastState}{"\n"}{end}'
kubectl --context default -n "$incident_namespace" get events --field-selector "involvedObject.kind=Pod,involvedObject.name=$incident_pod" --sort-by=.metadata.creationTimestamp
kubectl --context default -n "$incident_namespace" logs "$incident_pod" -c "$incident_container" --previous --tail=100 --timestamps
```

`--previous`는 해당 Pod에 남은 직전 컨테이너 로그를 읽는다. 재시작이 없거나 Pod가 삭제된 경우 조회하지 못할 수 있다. 이 경우 아래 자료를 같은 시간대로 대조하고, 확보하지 못한 자료는 미확보로 기록한다.

| 자료 | 확인할 내용 |
|---|---|
| Kubernetes Events | 위 `kubectl get events`로 스케줄링·이미지 가져오기·probe 실패 등 보존 기간 내 이벤트를 확인한다. |
| Prometheus에 저장된 과거 시계열 | 사고 시각으로 시간 범위를 맞춰 이전 Pod의 준비 상태, 재시작 횟수, 마지막 종료 사유 등 실제로 수집된 kube-state-metrics 지표를 확인한다. |
| 별도 보존 로그 | 로그 수집 시스템이나 사고 당시 별도로 저장한 로그가 있으면 같은 시간대의 애플리케이션·컨테이너 로그를 확인한다. |

<a name="scrape-target-down"></a>

## 4. ScrapeTargetDown — 수집 실패

### 확인·분기

1. Targets에서 실패 job/instance와 last error·마지막 성공 시간을 확인한다. 화면·로그 공유 시 헤더/인증값을 제외한다.
2. 앱 포트·대상 수와 승인된 이미지/프로필을 대조한다. 아직 앱 수집을 켜지 않은 설치 단계는 활성화 오류와 구분한다.
3. 모든 대상 실패라면 Prometheus Pod/설정·DNS·API 접근·노드를 우선 확인한다. 한 앱만 실패하면 그 앱의 상태·인증·경로·정책을 좁혀 본다.

| 단서 | 먼저 확인할 것 | 협업 |
|---|---|---|
| 401·403 | auth·content는 전용 수집 토큰의 Secret과 파일 참조를 확인한다. kubelet은 Prometheus 서비스 계정과 최소 RBAC를 확인한다. 토큰 값은 출력하지 않는다. | 준혁 + 해당 서비스 담당 |
| x509/인증서 오류 | kubelet serving CA·주소/SAN·클러스터 인증 경로 | 준혁·규진. TLS 검증을 꺼서 해결하지 않음 |
| timeout·connection refused | Pod Ready, DNS/포트, 프로세스 기동·NetworkPolicy 허용 주체·다른 정책 합집합 | 규진 + 서비스 담당 |
| 404·예상 지표 없음 | auth/content 관측 승인 이미지와 프로필·9091, chat `/internal/v1/metrics`, 실제 endpoint 버전 | 서비스 담당 |
| 대상 자체가 없음 | discovery 선택자·새 Pod 이름/포트·대상 수. 경보가 안 떠도 별도 조사 | 현우·규진 |

auth·content 지표 수집에는 전용 `METRICS_SCRAPE_TOKEN`을 사용한다. 업무 API용 `INTERNAL_SERVICE_TOKEN`은 지표 수집에 재사용하지 않는다. Prometheus의 수집 토큰 참조와 서비스 쪽 설정이 연결됐는지 값 노출 없이 확인한다.

```sh
kubectl --context default -n dev get pods -L app.kubernetes.io/name
kubectl --context default -n observability get pods,service,networkpolicy
kubectl --context default -n dev get networkpolicy
kubectl --context default get clusterrole ureka-observability-prometheus
```

위 `obs-*`·ClusterRole 이름은 설치 초안 기준이다. 아직 설치되지 않았거나 이름이 바뀌면 NotFound가 나올 수 있다. Secret 값을 보는 명령이나 토큰을 curl 인자로 넣는 절차는 제공하지 않는다.

### 복구 확인

수집 성공 `up=1`과 마지막 scrape 시각·지표 갱신을 확인한다. **대상 수가 기대와 같은지** 함께 확인한다. 대상이 사라져 경보만 없어졌으면 복구로 종료하지 않는다. 연속 5분 정상은 이 초안의 관찰 제안이며 팀 승인 전 운영 기준이 아니다. 수집 회복만으로 업무 기능 회복까지 확정하지 않는다.

<a name="pod-crash"></a>

## 5. Pod 크래시·시작 실패

- **증상** — 컨테이너가 재시작을 반복하거나 계속 대기한다. 대기 상태에서는 프로세스가 한 번도 시작되지 않았을 수 있다. 준비되지 않은 Pod 때문에 업무 요청이 실패하는지 함께 본다.
- **확인할 곳** — Grafana **Ureka 서비스 상태**의 **Pod 재시작 (15분)**, **실행 중이 아닌 Pod**, **준비 안 된 Pod**, **메모리 한도 대비 사용률**. Prometheus의 `PodRestarted`, `ContainerStuckWaiting`, `PodNotReady`에서 namespace·Pod·container·reason을 확인한다. 3절의 상태·직전 로그·이벤트 조회와 Argo CD 배포 이력을 같은 시간대로 대조한다.
- **원인 후보** — `OOMKilled`면 6절에서 메모리 한도와 노드 압박을 확인한다. 종료 코드 137만으로 OOM을 확정하지 않는다. `CrashLoopBackOff`면 직전 로그·종료 이유·liveness/startup probe를 본다. `ImagePullBackOff`·`ErrImagePull`이면 이미지 tag·digest, 레지스트리 접근과 이미지 인증을 확인한다. `CreateContainerConfigError`면 필요한 Secret·ConfigMap 참조의 이름과 존재를 확인한다. 재시작 없이 Ready만 실패하면 readiness probe·의존 서비스·스케줄링 이벤트를 본다.
- **조치** — 원인별 증거를 서비스 담당과 규진·준혁에게 공유하고 승인된 이미지, 설정, probe 또는 자원값을 GitOps로 반영한다. 직전 배포 이후에 시작됐다면 이전 정상 digest를 대조해 승인된 롤백이나 수정 배포를 진행한다. 실제 변경 전 직전 로그와 이벤트를 보존한다.
- **다시 확인** — 필요한 Pod 수만큼 Ready인지, 대기 이유가 사라졌는지, 추가 재시작이 늘지 않는지, 실제 업무 흐름이 회복됐는지 확인한다. `PodRestarted`는 과거 15분 창의 증가로 잠시 남을 수 있다. Pod가 교체돼 경보가 사라졌다면 새 Pod 상태와 이전 장애 기록을 함께 확인한다.

<a name="pod-memory-near-limit"></a>

## 6. PodMemoryNearLimit — 메모리 한도 접근

### 분모부터 확인

1. numerator/denominator를 각각 열어 **같은 namespace·Pod의 컨테이너**인지, sidecar 포함 여부·한도 미지정/0·지표 단절이 있는지 확인한다. 일부 컨테이너에만 limit이 있으면 Pod 합계 비율이 왜곡될 수 있다.
2. 알림은 Pod 합계다. 특정 컨테이너만 한도를 넘을 위험이 Pod 합계에 가려질 수 있으므로 container별 메모리와 limit도 비교한다. 초기 규칙을 완전한 OOM 예측기로 쓰지 않는다.

### 원인 좁히기

- 컨테이너 working set의 증가 시점과 노드 메모리·MemoryPressure·OOMKilled/eviction을 비교한다. 현재 낮은 `top` 값은 재시작 전 메모리 급증을 부정하지 못한다.
- JVM은 heap·nonheap·committed·정의된 max·버퍼·스레드를 따로 본다. nonheap은 힙 바깥 전체가 아니고, working set에서 heap/nonheap을 뺀 값은 정확한 네이티브 사용량이 아니다.
- 새 배포·수집 대상/시계열 수·검색/적재 작업·관측 도구 자체의 메모리 증가를 대조한다. 메모리 비율만으로 누수나 공격을 확정하지 않는다.
- NMT·heap dump·profiling은 이 초안의 자동 조치가 아니다. 민감정보·부하·디스크 영향과 실행 가능 도구를 서비스 담당과 별도 검토한다.

```sh
kubectl --context default describe nodes
kubectl --context default -n "$incident_namespace" top pod "$incident_pod" --containers
kubectl --context default -n "$incident_namespace" get pod "$incident_pod" -o jsonpath='{range .spec.containers[*]}{.name}{"\t"}{.resources.requests.memory}{"\t"}{.resources.limits.memory}{"\n"}{end}'
```

### 변경·복구 확인

한도를 올리기 전에 증가 원인과 노드 여유·request 합계·현재 부하를 준혁·규진과 확인한다. 한도만 올려 노드 전체가 부족해지는 결정을 하지 않는다. 실제 변경은 Git의 승인된 values로 진행한다.

정상 비율 회복 외에 분모가 사라지거나 커져서 비율만 내려갔는지, Pod가 교체됐는지 확인한다. 사용자 영향 해소·Ready·추가 OOM 없음과 관측 정상 갱신을 같이 기록한다. 동일 작업 조건에서 15분 이상 안정 관찰은 **검토할 제안**이며 부하 실험이나 자동 적용을 허가하지 않는다.

<a name="pod-cpu-near-limit"></a>

## 6-1. PodCpuNearLimit — CPU 한도 접근

- **증상** — Pod의 CPU 사용량이 설정된 CPU limit의 80%를 10분 넘게 유지한다. **CPU는 limit에 닿아도 컨테이너가 죽지 않는다.** 메모리와 달리 OOMKilled·재시작이 없고, 대신 CPU 시간이 잘려(스로틀) 응답이 느려진다. 그래서 재시작 알림 없이 지연만 늘 수 있다.
- **확인할 곳** — Grafana **Ureka 서비스 상태**의 **Pod CPU**, **Ureka EC2 Pod and application metrics**의 **Pod CPU (cores)**·**Pod CPU request**·**Pod CPU limit**을 같은 Pod·시간대로 비교한다. 지연이 의심되면 **Ureka 지연·비용**의 **auth·content 평균 응답 시간**을 함께 본다. 현재 대시보드에는 스로틀 횟수 패널이 없으므로, 느려짐은 응답 시간과 사용량 추이로 판단한다.
- **분모 확인** — 알림은 Pod 합계다. 일부 컨테이너에 CPU limit이 없거나 0이면 분모가 작아져 비율이 왜곡되거나 알림이 빠질 수 있다. 아래 명령으로 컨테이너별 request·limit을 확인한다.

```sh
kubectl --context default -n "$incident_namespace" top pod "$incident_pod" --containers
kubectl --context default -n "$incident_namespace" get pod "$incident_pod" -o jsonpath='{range .spec.containers[*]}{.name}{"\t"}{.resources.requests.cpu}{"\t"}{.resources.limits.cpu}{"\n"}{end}'
```

- **원인 후보** — 새 배포 이후 처리량 증가, 적재·검색 같은 무거운 작업, 요청 급증, 기동 직후의 일시적 사용량 증가, limit이 실제 부하보다 낮게 잡힌 경우.
- **조치** — 증가 시점과 배포·Job 이력을 대조해 서비스 담당과 원인을 좁힌다. limit 상향은 노드 여유와 request 합계를 준혁·규진과 확인한 뒤 GitOps로 진행한다. 이 문서에서 재시작·스케일·limit 변경을 직접 하지 않는다.
- **다시 확인** — CPU 비율이 80% 아래로 내려왔는지, 응답 시간이 평소 수준으로 돌아왔는지 확인한다. limit이 바뀌어 비율만 내려간 것인지도 함께 기록한다.

## 7. 점검·해제·에스컬레이션 초안

- 예정된 점검은 환경·대상·시작/종료 예정·담당·관련 PR을 미리 기록한다. 첫 구성에는 자동 silence 기능이 없다. 알림을 끄려고 규칙/토큰/수집 대상을 삭제하지 않는다.
- 노드 불가·다중 서비스 영향·반복 OOM·인증/정책 문제는 해당 담당과 CN 리드에게 현황·근거를 묶어 전달한다. 연락 채널·대리 담당·응답 시간은 아직 미확정이다. 리드 부재 시 대리 담당과 연락 순서는 팀 협의로 보완한다.
- 공개 장애 공지가 필요하면 승인된 ops 관리자 절차로 별도 판단한다. 경보 firing만으로 `userNotice.active=true`를 자동 실행하지 않는다. 알림→ops 자동 연동은 미구현이다.
- 복구 종료는 알림 해제뿐 아니라 대상 수·실제 지표·Pod 상태·사용자 영향 회복·원인/조치/잔여 위험을 확인한 뒤 기록한다. SLO 성공률·Error Budget 소모량을 이 세 알림만으로 계산하지 않는다.

## 8. PR #57와 GitOps main 대조 결과

2026-11-18에 PR #57의 플레이북·정책 문서와 GitOps `main` HEAD `95d0a0b2f4c7ebdb31eea1c7c01662e03d9954de`의 [알림 규칙 원문](https://github.com/kdt-ureka/ureka-gitops/blob/main/charts/ureka-observability/files/rules.yml), [오프라인 규칙 시험](https://github.com/kdt-ureka/ureka-gitops/blob/main/tests/observability/rules-test.yml)을 다시 대조했다.

- **규칙 조건의 차이: 없음.** `ScrapeTargetDown`, `PodRestarted`, `PodMemoryNearLimit`의 PromQL, `for` 기간(5분/2분/10분), `severity: warning`, 요약 문구가 모두 일치한다.
- **문서 기준의 차이: 있음.** 기존 문서는 미게시 초안 커밋 `5e63e2a`를 기준으로 적고 있었으므로, 현재 공개된 GitOps `main`과 커밋 링크로 갱신했다.
- GitOps `main`의 시험 파일은 여전히 수집 실패와 메모리 지속 시간 사례만 검사한다. `PodRestarted`, 경계값, 누락·0 분모, 대상 소실, 실제 전달 채널은 검증 범위에 포함되지 않는다.
- 따라서 이 대조는 **GitOps 원문과 문서의 일치 확인**이며, EC2에 해당 커밋이 배포되었거나 Alertmanager/수신 채널이 동작한다는 증거는 아니다.

## 9. 장애 기록 양식

아래는 기록 틀이며 실제 사고나 완료된 대응 사례가 아니다.

| 항목 | 기록할 내용 |
|---|---|
| 식별·시각 | 기록 ID, 환경, 최초 발견·firing·영향 시작·조치·복구 확인 시각(KST와 원본 시간대) |
| 대상·증상 | alert/job/instance, namespace/Pod/container, 마지막 성공 scrape, 재시작 수·직전 상태 |
| 사용자 영향 | 확인한 기능·범위, 미확인 항목. 실제 문의와 추정 구분 |
| 근거 | 대시보드 시간 범위·쿼리·이벤트·마스킹한 로그·관련 PR/배포 digest |
| 판단·조치 | 확인된 사실과 가설, 담당/검토자, 승인된 변경·대안·실행 여부 |
| 복구·잔여 | 대상 수·up·Ready·재시작/OOM·업무 흐름 결과·관찰 기간, 남은 문제 |
| 후속 | 재현/시험 결과, 임계값/플레이북 수정안, 담당·다음 검토 |

API 키·내부 토큰·쿠키·개인 이메일·사용자 질문 원문을 증거에 넣지 않는다. 확인하지 못한 값·명령은 성공으로 채우지 않는다.

## 10. 초안 검토·리허설 체크리스트

- [ ] 준혁·규진: 배포된 alert/labels/이름·kubelet/앱 수집 보호 경로 대조
- [ ] 팀: 수신 채널·대응/대리 담당·점검 처리·관찰 시간·임계값 협의
- [ ] 공동 EC2 시험: 대상 1개 수집 중단→복구, discovery에서 사라진 경우도 구분
- [ ] 공동 EC2 시험: 재시작 증가와 Pod 교체 구분, 남은 15분 창 해석 확인
- [ ] 공동 EC2 시험: 컨테이너별 limit 누락·지표 누락·working set 비율과 실제 OOM 구분
- [ ] 각 시험의 업무 영향·환경·버전·증거·원복·남은 위험 기록

실제 장애 유발 시험의 대상·시간·부하·원복은 사전 협의한다. 공유 서비스에서 임의로 수집 차단·프로세스 종료·메모리 압박을 실행하지 않는다. 체크리스트는 아직 실행하지 않았다.

## 11. LLM API 장애 — Gemini 429

- **증상** — 적재 작업의 임베딩 호출이 HTTP 429로 연속 실패한다. 이번 주 적재에서는 **29,026건**이 Gemini 429로 실패했다.
- **확인할 곳** — 적재 Job 로그·실패 목록에서 429 건수, 오류 사유, 실패 시작 시각, 모델·프로젝트별 할당량을 확인한다. Grafana **Ureka LLM 사용량**의 **AI 호출 실패율 (1시간)**·**재시도 횟수 (1시간)**은 지표가 수집될 때 참고한다. 적재 임베딩에서 이 패널에 데이터가 잡히는지 확인이 필요하며, 기존 규칙과 #45 추가안에는 LLM API 전용 알림이 없다.
- **원인 후보** — 이번 사례는 Gemini 무료 등급 일일 한도 소진이었다. 다른 429는 분당 요청·토큰 한도나 급격한 병렬 호출에서도 발생할 수 있으므로 응답의 한도 종류를 먼저 확인한다.
- **조치** — 429가 계속되면 자동 재시도를 멈추고 실패 항목을 격리한다. 한도가 풀렸음을 확인한 뒤 이미 성공한 대상을 제외하고 실패분만 다시 처리한다. 이번 사례에서는 유료 등급으로 전환한 뒤 재실행했다.
- **다시 확인** — 승인된 소량 재실행에서 429가 없고 임베딩이 저장되는지 확인한다. 이어서 실패 목록의 처리·잔여 건수를 대조한다. 이번 사례는 재실행에서 **429가 0건**이었다.

## 12. DB 장애 — RDS PostgreSQL 초안

- **증상** — 로그인·검색 같은 DB 의존 흐름이 느려지거나 5xx가 발생한다. 여러 서비스에서 연결 타임아웃이나 연결 풀 대기 오류가 보이면 공통 시각을 기록한다.
- **확인할 곳** — Grafana **Ureka 지연·비용**의 **auth·content 평균 응답 시간**과 **auth·content 5xx 비율**은 앱 지표가 수집될 때 영향 확인에 사용한다. AWS RDS 콘솔에서 인스턴스 상태와 이벤트를 확인하고, CloudWatch에서 DB 연결 수·CPU·여유 저장 공간을 확인한다. 앱 로그의 연결 오류를 같은 시간대로 대조한다. 기존 규칙과 #45 추가안에는 DB 전용 알림이 없다.

RDS PostgreSQL 인스턴스 1대에 논리 DB 4개가 있다.

| 논리 DB | 사용하는 서비스 |
|---|---|
| `auth_db` | auth |
| `content_db` | content, recommend 검색, ingest |
| `chat_db` | chat API, worker |
| `ops_db` | ops |

**먼저 장애 범위를 구분한다.**

1. 같은 시간대의 앱 오류를 서비스와 논리 DB별로 묶고, 다른 논리 DB를 사용하는 서비스의 연결 상태도 확인한다.
2. 여러 논리 DB에서 동시에 타임아웃이 나면 공통 RDS 인스턴스나 네트워크를 우선 확인한다. RDS 상태·이벤트와 연결 수·CPU·여유 저장 공간을 함께 본다.
3. 다른 논리 DB가 정상이고 한 DB나 계정에서만 오류가 나면 해당 서비스의 DB 이름, 접속 계정, Secret 참조, DB·스키마 권한을 확인한다. 같은 DB를 쓰는 서비스끼리도 오류 유형을 비교한다.

- **원인 후보** — 공통 구간은 예정된 RDS 중지·점검, DNS·네트워크, 연결 한도와 자원 부족을 확인한다. 특정 DB나 서비스에 집중되면 DB 이름·자격 증명·권한, 연결 풀 고갈, 오래 걸리는 쿼리·잠금을 확인한다.
- **조치** — DB 담당에게 오류 유형·시각·영향 서비스·논리 DB와 마스킹한 로그를 전달한다. RDS 재시작·설정 변경·SQL 조치는 담당 검토 후 진행한다.
- **다시 확인** — RDS 상태와 연결 오류 추이를 확인하고 영향받은 서비스의 업무 흐름을 다시 시험한다. 공통 장애였다면 서로 다른 논리 DB를 사용하는 서비스에서도 회복을 확인한다. 응답 시간·5xx가 안정화됐는지 확인한다. 세부 기준은 준혁님 검토 후 보완한다.

<a name="node-health"></a>

## 13. 노드 준비 상태·메모리 예약률

- **증상** — `NodeNotReady`가 발생하거나 `NodeMemoryRequestsHigh`가 지속된다.
- **확인할 곳** — Prometheus에서 `NodeNotReady`의 node 라벨을 확인한다. Grafana **Ureka 서비스 상태**의 **노드 메모리 예약률**은 전체 Pod 컨테이너의 메모리 request 합을 전체 노드의 할당 가능한 메모리 합과 비교한다. 실제 메모리 사용량은 노드 상태·이벤트 및 사용량과 별도로 확인한다.
- **원인 후보** — 노드 중지·재부팅, kubelet·런타임·네트워크 문제, MemoryPressure, 배포 또는 적재 작업에 따른 request 합계 증가.
- **조치** — 예정된 EC2 중지인지 먼저 확인한다. 신규 배포·Job과 미스케줄 Pod를 확인하고 플랫폼 담당과 노드와 워크로드 중 원인을 좁힌다. 자원 조정은 영향 범위를 확인한 뒤 GitOps로 진행한다.
- **다시 확인** — 노드 Ready와 필요한 Pod의 Ready 상태를 확인한다. 예약률이 임계값 아래로 내려오고 새 Pending 또는 eviction이 없는지, 영향받은 기능이 회복됐는지 확인한다.

## 근거·관련 문서

- [상위 관측 작업 docs#39](https://github.com/kdt-ureka/ureka-docs/issues/39)
- [EC2 관측 계획 PR docs#44](https://github.com/kdt-ureka/ureka-docs/pull/44): 미병합 계획과 확정 구현을 구분
- [본 초안 작업 docs#56](https://github.com/kdt-ureka/ureka-docs/issues/56)
- [gitops EC2 배포 기준](https://github.com/kdt-ureka/ureka-gitops/blob/main/docs/ec2-dev.md)
- [공통 GitOps 변경 원칙](../conventions/git%20conventions.md)
- [Prometheus alerting rules](https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/): pending/firing·for·해제의 의미
- [Kubernetes 실행 중 Pod 진단](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/): 상태·이벤트·직전 컨테이너 로그
- [Kubernetes 컨테이너 자원 관리](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/): request/limit·메모리 초과 동작
