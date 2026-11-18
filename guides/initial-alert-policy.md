# 초기 알림 규칙의 근거·점검·조정 기준

상태: **팀 검토 전 제안 / 2026-11-17 / 조현우 / docs#56·PR #57 후속**

GitOps `main`의 세 알림을 기준으로 왜 이 조건으로 시작하는지와 놓칠 수 있는 상황을 정리한다. 공유 환경에 적용하거나 수신 채널을 연결한 결과가 아니다. 임계값을 확정하지 않으며 실제 적용은 준혁·규진과 검토한 GitOps 변경으로 진행한다.

## 1. 근거를 구분한다

| 구분 | 확인한 내용 | 이 자료로 확정할 수 없는 것 |
|---|---|---|
| 실제 코드 | GitOps `main` HEAD [`95d0a0b`](https://github.com/kdt-ureka/ureka-gitops/commit/95d0a0b2f4c7ebdb31eea1c7c01662e03d9954de)의 [`charts/ureka-observability/files/rules.yml`](https://github.com/kdt-ureka/ureka-gitops/blob/main/charts/ureka-observability/files/rules.yml), 수집·평가 주기 30초 | EC2에 이 버전이 설치됐는지, 경보가 실제 전달되는지 |
| 팀원 실측 보고 | docs#44에 인용된 11/16 EC2 x86 평시 auth 355Mi·content 334Mi, 각각 limit 768Mi | 부하 최고치·GC/기동 최고치·메모리 누수 여부 |
| 초기 설계 제안 | 수집 실패 5분, 재시작 15분 창/2분 지속, 메모리 85%/10분 지속 | SLO·응답 시간·서비스별 최적 임계값 |

11/16 수치는 작성자가 재측정하지 않았다. 실제 `kubectl top` 보고값과 cAdvisor working set은 측정 시각·계측 경로가 다를 수 있으므로 아래 비율은 단순 참고다. 경보에 쓸 기준선은 설치 후 동일 지표로 다시 측정한다.

## 2. 현재 규칙과 초기 선택 이유

### ScrapeTargetDown

```promql
up == 0
```

- `for: 5m`, `severity: warning`.
- 단일 timeout·재배포 중 잠깐의 연결 실패에 즉시 통보하지 않고 지속 실패를 확인하려는 초기 절충이다. 5분은 실측에서 도출한 SLA가 아니다.
- 수집 주기 30초·평가 주기 30초와 경계 정렬·scrape timeout 때문에 실제 실패 시작부터 정확히 5분 만에 탐지된다고 보장하지 않는다. 알림 전달 지연은 별도다.
- 재시작·9091 활성화 전 단계·토큰 준비·인증서 오류·NetworkPolicy 차단은 사용자 장애와 구분한다. 여러 job이 동시에 실패하면 앱 전체보다 Prometheus·클러스터 경로부터 확인한다.
- discovery에서 대상 자체가 없어지면 `up == 0`이 남지 않을 수 있다. Prometheus 자체 중단도 자신의 규칙으로 외부에 통보할 수 없다. 기대 대상 목록과 관측 자체의 외부 감시는 별도 보완 항목이다.
- 짧은 실패가 반복되지만 5분 연속을 채우지 않는 경우는 놓칠 수 있다. 그런 패턴이 확인되면 실패 비율/반복 횟수 규칙 추가를 검토하고 무조건 `for`부터 줄이지 않는다.

### PodRestarted

```promql
sum by (namespace, pod) (
  increase(kube_pod_container_status_restarts_total[15m])
) > 0
```

- `for: 2m`, `severity: warning`.
- 개발 환경에서도 예기치 않은 재시작 1회는 원인 기록 대상으로 보되, 첫 표본이나 잠깐의 시계열 변화로 즉시 알리지 않으려는 제안이다. `2m`는 재시작이 2분 동안 계속 발생했다는 뜻이 아니다.
- `increase`는 counter reset을 처리하고 경계로 보간하므로 정수가 아닐 수 있다. 이 값을 사고 발생 횟수로 반올림 집계하지 않는다.
- 15분 창에 1회 증가만 남아 있어도 조건이 유지된다. 원인이 해결돼도 창에서 증가분이 빠질 때까지 경보가 남을 수 있다. 반복 알림 주기는 향후 Alertmanager 설정에서 다룬다.
- Deployment 배포로 새 Pod가 생기는 것과 같은 Pod의 컨테이너 재시작은 다르다. 새 Pod 초기 counter가 이미 1이면 증가 전 표본이 없어 탐지하지 못할 수 있고, Pod가 2분 안에 사라져도 경보가 성립하지 않을 수 있다.
- 의도된 시험이나 기동 probe 문제는 변경 이력과 대조한다. `exitCode=137`만으로 OOM으로 확정하지 않는다.

### PodMemoryNearLimit

```promql
sum by (namespace, pod) (
  container_memory_working_set_bytes{container!="",container!="POD",image!=""}
)
/
sum by (namespace, pod) (
  kube_pod_container_resource_limits{resource="memory",unit="byte"}
) > 0.85
```

- `for: 10m`, `severity: warning`.
- 한도에 도달하기 전 조사 여유 15%를 남기고, 짧은 GC·기동 급증보다 지속 사용을 먼저 보려는 제안이다. 85%는 업계 공통 안전선이나 OOM 예측 보장이 아니다.
- 768Mi의 85%는 **652.8Mi**, 남은 차이는 **115.2Mi**다. 11/16 보고값을 단순 나누면 auth 약 46.2%, content 약 43.5%다. 평시 한 점만으로 85%가 충분하다고 결론내리지 않는다.
- 짧은 급증으로 10분 전에 OOM이 나면 놓칠 수 있다. `PodRestarted`·종료 원인·노드 압박과 함께 확인한다.
- working set은 JVM heap·RSS·전체 네이티브 메모리와 다르다. heap/nonheap·buffer·thread 그래프와 비교하되 서로 빼서 정확한 네이티브 메모리로 표기하지 않는다.
- 현재 규칙은 Pod 합계라서 한 컨테이너의 높은 비율이 다른 컨테이너의 여유에 가려질 수 있다. 반대로 일부 컨테이너 limit이 누락되면 분모가 작아져 과대 경보가 날 수 있다.
- 분모가 사라지면 결과가 없어질 수 있고 0이면 나눗셈 결과가 무한대/NaN이 될 수 있다. `image` label이 비어 분자가 제외되는 경우와 cAdvisor/KSM 수집 중단도 확인한다. 경보 해제를 정상 회복과 동일하게 취급하지 않는다.

**설치 전 검토할 보완:** 일반 앱 컨테이너 전부의 양수 limit과 분자·분모 대상 일치를 확인한다. 맞지 않는 Pod는 현재 합계 비율을 신뢰하지 않는다. 컨테이너별 양수 limit과 매칭하는 규칙으로 변경하거나, 비율 판단 불가 대상을 별도 표시하는 방안을 CN 리뷰에서 결정한다. 이번 문서는 쿼리를 바꾸지 않으며 무제한 컨테이너 문제를 숨기기 위해 제외만 하는 방식으로 완료하지 않는다.

## 3. 점검 중 처리

### 현재 초안: 자동 전달 없음

1. 환경·대상·시작/종료 예정(KST와 원본 시간대)·담당·관련 PR·예상 증상을 점검 기록에 남긴다.
2. 규칙 평가와 수집은 유지한다. 관측 화면의 pending/firing을 점검 기록과 대조해 예정된 현상인지 확인한다. 대상을 삭제하거나 규칙을 꺼서 정상으로 표시하지 않는다.
3. 예상 범위를 벗어난 대상·사용자 영향·반복 OOM은 점검으로 묶어 무시하지 않는다. 담당과 CN 리드에게 근거를 전달한다.
4. 점검 종료 후 기대 대상 수·`up=1`·지표 갱신·Ready·추가 재시작·업무 흐름을 확인한다. 점검 시간도 원본 시계열·장애 기록에 보존한다.

### 향후 수신 연결 시 제안

- Alertmanager를 도입하면 단발 점검은 **종료 시간이 있는 silence**, 반복 점검은 필요할 때 time interval로 처리하는 방안을 검토한다. 현재 설치된 기능이 아니다.
- 매칭 범위는 환경·alertname·namespace/대상으로 좁힌다. 현재 규칙에는 환경/클러스터 label이 없으므로 EKS·여러 Prometheus를 묶기 전에 외부 label과 알림 label 전파를 먼저 설계한다. 없는 label로 silence가 동작한다고 가정하지 않는다.
- 책임자·사유·연결 PR·자동 종료 시각을 기록하고, 종료 뒤 정상 수신 회복을 확인한다. silence는 통보를 억제할 뿐 원인·규칙 평가·장애를 해결하지 않는다.
- 채널·수신자·반복 주기·inhibition은 공동 결정 대상이다. 시간대 설정과 실제 API/설정 형식은 채택한 Alertmanager 버전으로 검증한다.

## 4. 오탐·누락 조정 절차

아래 횟수와 기간은 운영 합의 전 검토 제안이다. 초기 수집 후 **서로 다른 가동일 3일 이상**, 평시·기동·배포·합의된 반복 작업을 포함해 관찰한다. EC2 중지 시간과 미수집 구간은 정상 0으로 채우지 않는다. 부하 최고치 검증은 별도 합의된 시험에서 한다.

| 기록 | 구체 항목 |
|---|---|
| 식별 | 규칙명·버전·환경·대상·시작/종료 시각·평가/수집 주기 |
| 사실 | 실제 영향·원인·예정 점검/배포 여부·원본 쿼리·그래프 시간 범위 |
| 결과 | 조치 필요 경보 / 예상된 사건 / 데이터·쿼리 오류 / 놓친 사건으로 구분 |
| 지연 | 실제 사건 시작·첫 관측·pending·firing·통보 시각. 미수신은 지연 0이 아님 |
| 변경 제안 | 현재값→제안값, 근거와 놓칠 수 있는 반례, 담당·리뷰·재검토일 |

- 같은 원인의 불필요 통보가 반복되면 먼저 집계/중복/점검 매칭/label을 고친다. `for`나 임계값을 올리는 것은 그 다음이다.
- 메모리 경고 없이 OOM이 났다면 짧은 급증·limit 누락·Pod 교체·데이터 단절을 먼저 확인한다. 원인 없이 85→80으로만 바꾸지 않는다.
- 재시작 한 번에 장시간 경보가 남는 것은 15분 창의 의도된 동작일 수 있다. 알림 반복 횟수와 새 사고 횟수를 분리한다.
- 수집 실패가 사용자 영향보다 늦게 확인됐다면 5분 지속 시간을 검토하되 업무 실패를 직접 보는 후속 SLI/알림도 필요하다.
- 한 번에 하나의 조건을 변경하고 동일한 기간/작업에서 전후를 비교한다. 제안 수치를 운영에 반영할 때는 GitOps PR과 CN 리뷰를 거친다. SLO·Error Budget 기준은 이 문서로 대신 확정하지 않는다.

## 5. 검증 범위와 다음 확인표

작성 시 GitOps `main` HEAD `95d0a0b2f4c7ebdb31eea1c7c01662e03d9954de`의 규칙 원문·주기·기존 오프라인 시험 파일을 대조했다. 규칙 조건은 PR #57의 기존 표와 차이가 없었다. GitOps `main`의 `tests/observability/rules-test.yml`은 **수집 실패와 메모리 지속 시간 사례 2개**를 검사한다. 재시작·경계값·누락/0 분모·점검 억제까지 검증한 것으로 확대 해석하지 않는다. 이번 문서 작업에서 promtool이나 EC2 시험을 새로 실행하지 않았다.

| 확인할 사례 | 기대 결과·주의 | 상태 |
|---|---|---|
| 수집 실패 5분 미만/이상 | pending과 firing을 구분, 주기 경계 확인 | 기존 오프라인 사례만 있음; EC2 미검증 |
| 대상이 discovery에서 제거됨 | 경보가 없어도 대상 수 감소를 발견해야 함 | 추가 검증 필요 |
| 재시작 1회·counter reset·새 Pod | 15분 창과 새 시계열의 차이 확인 | 추가 오프라인/현장 검증 필요 |
| 메모리 정확히 85% / 초과 | `>`이므로 85% 일치는 비활성, 초과 10분 유지 때 firing | 경계 사례 추가 필요 |
| 메모리 limit 누락/0/sidecar | 왜곡·누락을 정상으로 기록하지 않음 | 설치 전 규칙/대상 검토 필요 |
| 점검 종료·관측 자체 중단 | silence 만료와 수신 회복, 외부 감시를 별도 확인 | 기능 미구현·공동 결정 필요 |

## 관련·근거

- [장애 대응 플레이북](initial-alert-playbooks.md): 실제 확인·분기·복구 기록 순서
- [docs#44 관측 계획](https://github.com/kdt-ureka/ureka-docs/pull/44): EC2 실측 보고·구성
- [Prometheus alerting rules](https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/): `for`·pending/firing·전달 분리
- [Prometheus functions](https://prometheus.io/docs/prometheus/latest/querying/functions/#increase): `increase`와 보간
- [Alertmanager 개념](https://prometheus.io/docs/alerting/latest/alertmanager/): grouping·silence·inhibition
- [Alertmanager 설정](https://prometheus.io/docs/alerting/latest/configuration/): route와 time intervals
