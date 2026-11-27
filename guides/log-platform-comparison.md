# EC2→EKS 로그 방식 비교: Loki와 CloudWatch Logs

상태: **2026-11-27 채택: CloudWatch Logs + Fluent Bit, 앱 로그만, 보관 7일** / 조사 조현우(2026-11-23 갱신) / 결정 규진 / docs#58

설치와 현장 검증은 gitops#46, 로그 줄의 요청 ID는 auth#31에서 이어갑니다.

## 1. 이번 공개에 추천하는 방식

앱 로그를 한곳에 모아, 파드가 사라진 뒤에도 이미 전송된 오류 기록을 찾을 수 있게 한다. **이번 공개는 CloudWatch Logs Standard + Fluent Bit로 시작하는 것을 추천한다.** 우리 팀은 EKS에 Fluent Bit을 설치하고 로그를 보낼 권한과 통신 경로를 설정한다. AWS는 로그를 저장하고 검색하는 서비스를 운영한다.

| 비교할 점 | CloudWatch Logs + Fluent Bit | Loki + Alloy |
|---|---|---|
| 누가 로그를 보내나 | Fluent Bit이 앱 로그를 CloudWatch로 보낸다. | Alloy가 앱 로그를 Loki로 보낸다. |
| 누가 저장·검색 시스템을 운영하나 | AWS가 CloudWatch Logs를 운영한다. 팀은 AWS 콘솔에서 로그를 검색한다. | 팀이 Loki 서버와 저장소를 운영한다. 팀은 Grafana에서 로그를 검색한다. |
| EKS를 내린 뒤 어떻게 조회하나 | 전송이 끝난 로그는 보관 기간 안에 AWS 콘솔에서 조회할 수 있다. | 조회하려면 로그가 저장소에 남아 있고 Loki가 실행 중이어야 한다. Loki를 EKS와 함께 내렸다면 다시 띄우거나 별도로 운영해야 한다. |

**회의에서 정할 것**은 CloudWatch로 시작할지, 이번 공개에서 앱 로그만 모을지, 초기 보관 기간을 7일로 할지다. 채택 전에는 **기존 EKS 통신 경로를 재사용할 수 있는지**와 **Fluent Bit에 지정한 로그 그룹의 쓰기 권한을 줄 수 있는지**를 확인한다. 비용표는 가정별 예시다. 실제 로그량과 전송 비용을 확인한 뒤 예산을 판단한다.

### 상세 비교에 사용한 전제

- 첫 지표 관측 대상은 EC2의 단일 k3s이고 이후 EKS로 이동한다. docs#44의 11/16 팀원 실측 보고는 t3.large 8GiB, 노드 약 3.5GiB 사용이다. 새로 측정한 값은 아니다.
- [EC2 GitOps 설정][G1]의 Prometheus·Grafana·kube-state-metrics 메모리는 request 합계 **1,152MiB**, limit 합계 **2,304MiB**다. 첫 관측 설치 후 [gitops#38 확인 기록][G2]의 노드 메모리 예약률은 53.6%였다. 현재 사용량과 로그 추가 후 피크는 다시 측정한다.
- 첫 목표는 auth·content·chat·ops·recommend 등 **현재 배포된 앱 컨테이너의 stdout/stderr를 모아 시간·서비스·Pod·요청 식별자로 찾는 것**이다. 노드 시스템 로그·EKS control plane 감사 로그는 별도 범위로 결정한다.
- 아직 일별 로그량, 서비스별 비중, 수집 후 저장 비율, 검색 빈도, EKS 노드 수를 측정하지 않았다. 아래 가격·메모리는 실측 결과가 아니다.

Loki를 택할 경우 소규모 monolithic부터 검토하되, 파일시스템 저장을 그대로 EKS 운영 저장소로 승격하지 않는다. Grafana 공식 문서는 파일시스템 저장을 실험·저용량 용도로 설명하고 운영 지원·확장·내구성 한계를 명시한다.[L1][L2]

## 2. 같은 범위로 비교 — 기술 상세

| 항목 | Loki + Grafana Alloy | CloudWatch Logs + Fluent Bit |
|---|---|---|
| 구성 | 로그 수집기 + Loki 서버 + 저장소. 기존 Grafana 재사용 | 로그 수집기 + AWS 관리형 저장·검색. 기존 Grafana 연동은 선택 |
| EC2 k3s | Alloy에서 Pod API 또는 노드 파일 수집. 작은 Loki 단일 구성 검토 | 노드 파일을 읽는 Fluent Bit 호스트 서비스 또는 DaemonSet 검토 |
| EKS | 수집·label 규칙 재사용 가능. S3·IAM·스토리지·복구/가용성 설계 필요 | DaemonSet과 Pod별 IAM(IRSA/Pod Identity)로 이동, EC2/EKS 로그 그룹 분리 |
| 메모리 | 수집기 외에 Loki ingester·검색·compactor 부담도 노드에 추가 | 수집기·로컬 버퍼는 필요하지만 저장·검색 서버는 클러스터 밖 |
| 비용 항목 | 증분 노드·EBS/S3·요청/전송·백업과 운영 시간. 오픈소스라도 무료 운영이 아님 | 수집 GB·저장 GB-month·검색 스캔 GB와 전송 경로·부가 기능 |
| 검색 | label로 범위를 줄이고 LogQL로 문자열·JSON 검색. Grafana Explore에서 지표와 같이 확인 | Logs Insights QL로 시간·그룹·필드 검색. Grafana에서도 조회 가능하나 별도 읽기 IAM 필요 |
| 보관 | compactor와 retention 설정·저장소 수명주기·용량 감시 필요 | 로그 그룹 retention을 명시. 기본 무기한 보관을 그대로 두지 않음 |
| 노드 장애 | local-path면 로그 저장소도 같은 장애에 영향. S3를 써도 서버 가용성·미전송 버퍼는 별개 | 이미 전송된 로그는 노드 밖에 남음. 전송 전 로그·버퍼는 유실 가능 |
| 접근 통제 | Loki에 기본 인증 계층이 포함되지 않으므로 신뢰 경계·필요 시 인증 프록시 설계 | 수집 쓰기 권한과 운영자/Grafana 읽기 권한 분리, AWS TLS·IAM 사용 |
| 우리 팀 추가 일 | Loki 자체 장애·저장·업그레이드·retention·복구까지 운영 | 요금·IAM·전송 실패/재시도·데이터량 통제 운영 |

공식 적용 근거: Loki 구성·저장·보관·인증 [L1–L4], Alloy 수집 [L5], CloudWatch/Fluent Bit [C1–C4], Grafana datasource [C5].

CloudWatch 첫 설치에는 로그 그룹·7일 보관 설정, 수집기의 파일 접근과 쓰기 역할, 전송 경로가 필요하다. Loki에는 이와 별도로 Loki 서버·저장소·보관 삭제·용량 경보·복구 담당이 필요하다. Alloy의 Pod API 수집을 쓰면 노드 파일 마운트 부담이 줄지만 Kubernetes API 권한과 kubelet 부하를 검증한다.

## 3. EC2에서 시작해 EKS로 옮기는 방법

### A. Loki 후보

1. EC2에서 최초 범위를 앱 stdout/stderr로 제한한다. Alloy의 `loki.source.kubernetes`는 API를 통해 Pod 로그를 읽어 비root·hostPath 없이 시작할 수 있지만, 파일 수집보다 kubelet CPU·네트워크 부담이 커질 수 있다. 노드 로그를 이 방식으로 수집할 수 있는 것은 아니다.[L5]
2. 파일 수집을 선택하면 CRI 파싱·다중 줄 예외·rotation·읽은 위치 보존을 설계한다. hostPath/사용자 권한·Pod Security 예외 여부를 CN과 검토한다. 전체 namespace의 restricted 정책을 꺼서 해결하지 않는다.
3. Loki monolithic과 PVC 또는 S3, compactor/retention·쓰기 제한·인증 경계를 함께 설계한다. Loki는 공개 Ingress로 열지 않고 Grafana·수집기만 접근하는 내부 경계를 검토한다. NetworkPolicy만으로 사용자 인증이 완성됐다고 하지 않는다.
4. EKS에서 S3 기반 저장과 해당 서비스 계정 IAM을 구성한다. EC2 local-path 데이터가 새 클러스터에 자동 승계되지 않으므로, 과거 로그 유지/검색·이관 여부를 별도 결정한다. 이관·중복 수집·노드 증가에 따른 자원도 검증한다.
5. 신규 수집기로 Promtail은 채택하지 않는다. 공식적으로 **2026-03-02 EOL**이며 Alloy를 우선 검토한다.[L6]

### B. CloudWatch 후보

1. 서울 리전의 앱 로그 그룹을 환경별로 미리 만들고 Standard·retention **7일을 초기 제안**으로 둔다. 수집기가 임의 그룹을 계속 만들거나 retention을 변경하지 않도록 준비한다. 7일은 확정 보안/개인정보 보관 정책이 아니다.
2. EC2 k3s는 Fluent Bit가 실제 CRI 파일 경로를 읽을 수 있는지 확인한다. 호스트 서비스는 인스턴스 역할, DaemonSet은 파일 접근·IMDS 자격 경계를 각각 검토한다. 노드에 IRSA/EKS Pod Identity가 이미 있다고 가정하지 않는다.
3. 사전 생성한 그룹에 stream 생성·로그 전송 등 필요한 쓰기 권한만 설계한다. 일괄 관리자 권한이나 개인 SSO 토큰을 수집기에 넣지 않는다. 인스턴스 역할의 자격을 다른 앱 Pod가 얻지 못하게 하는 경계는 준혁·규진이 확인한다.
4. EKS에서는 노드당 Fluent Bit DaemonSet과 전용 서비스 계정의 IRSA 또는 Pod Identity를 검토한다. 선택한 이미지의 해당 자격 방식 지원·agent/add-on 전제조건·최소 IAM은 실제 버전으로 확인한다. EKS control plane 로그·Container Insights의 추가 지표까지 자동으로 켜지 않는다.[C1][C2]
5. 앱 수집만으로 시작하며 host/dataplane 로그는 별도 결정한다. EC2/EKS는 서로 다른 그룹/stream으로 구분해 중복 수집·요금과 조회 혼선을 막는다. 애플리케이션에 CloudWatch SDK를 붙이는 변경은 첫 도입 범위에서 제외한다.
6. CloudWatch 콘솔부터 조회 가능하도록 하고, 필요하면 기존 Grafana에 CloudWatch datasource와 읽기 IAM을 추가한다. 현재 Prometheus용 Grafana 설정만으로 AWS 조회 권한이 생기지 않는다. EC2/EKS 각각의 workload 자격과 `logs:StartQuery` 등 조회 권한을 별도 검토한다.[C5]

두 후보 모두 수집기 이미지 버전/digest·필터·buffer·재시도·rotation·수집 중단 복구·삭제 정책을 GitOps PR에서 검토한다. Fluent Bit 등의 파일 수집에는 read-only hostPath 등 restricted 정책과 충돌할 수 있는 권한이 있으므로 설치 전에 범위를 정한다. 예외 승인은 문서 작성만으로 얻은 것이 아니다.

## 4. 메모리·저장 예산 비교

아래는 **저용량 실험을 시작할 때 검토할 임의 배정안**이다. 공식 최소값이나 동작 보장이 아니며 현재 Helm 설정도 아니다. 선택한 구성·로그량·stream 수·검색 동시성으로 직접 확인해야 한다.

| 추가 구성 | memory request / limit 제안 | 별도 저장·부담 |
|---|---:|---|
| Loki monolithic | 512Mi / 1Gi | PVC/S3·WAL·index·compactor·검색. 재시작/동시 조회 최고치 미측정 |
| Alloy 수집기(1개 가정) | 128Mi / 256Mi | 파일 위치/버퍼 지속성, API 수집 시 kubelet 부담 |
| Fluent Bit(노드당) | 128Mi / 256Mi | 디스크 버퍼·tail 상태 DB 필요. 호스트 서비스면 Pod request가 아닌 호스트 사용량으로 추적 |

- Loki+Alloy의 추가 메모리 가정은 request **640MiB**, limit **1,280MiB**다. Fluent Bit은 노드당 request **128MiB**, limit **256MiB**로 시작해 실측한다. EKS 노드 2대에서 Fluent Bit 두 개의 합은 request **256MiB**, limit **512MiB**다.
- 노드 사용량 실측과 컨테이너 request/limit는 따로 비교한다. 노드 allocatable, 예약량, 평시·배포 중 메모리와 버퍼 디스크 최고치를 확인한 뒤 실제 배정량을 정한다.
- 로그 저장 크기는 `일 로그량 × 보관일 × 저장 비율 + index/WAL/buffer/여유`로 계산한다. 실제 저장 비율은 측정한다. Prometheus PVC 5Gi와 로그용 디스크를 같은 공간으로 중복 계산하지 않는다.
- Loki retention은 compactor 실행·삭제 지연·오브젝트 수명주기를 함께 확인한다. 파일시스템 저장은 디스크가 찼다고 자동으로 오래된 파일을 지우는 용량 상한 기능이 아니다.[L2][L3]
- 두 방식 모두 버퍼가 꽉 차거나 원본이 rotation/Pod 삭제되면 유실될 수 있다. 버퍼 상한·재시도·drop/전송 오류 지표와 로컬 디스크 고갈 경보를 설치 설계에 포함한다.[C4]

## 5. 서울 리전 비용 산식·예시

### CloudWatch Logs Standard

**2026-11-17 조회한 AWS 공개 Price List**의 서울 리전 가격이다. 원본 publicationDate `2026-11-16T19:46:20Z`, version `20261116194620`. 재현 URL과 SKU는 아래와 같다.[P1][P2]

| 항목 | Usage type / SKU | USD 단가 |
|---|---|---:|
| 일반 앱 로그 수집 Standard | `APN2-DataProcessing-Bytes` / `5P9Q77R2ADUJCNJ2` | $0.76 / GB |
| 로그 저장 Current | `APN2-TimedStorage-ByteHrs` / `E7V5NF3GN7MQKCB6` | $0.0314 / GB-month |
| 일반 Logs Insights 스캔 | `APN2-DataScanned-Bytes` / `RM8PWXJUH7AKMWHX` | $0.0076 / GB |

Price List에는 별도 CloudWatch Omni 스캔 SKU도 있다. 이 표는 **일반 Logs Insights** 예시이며 Omni·다른 클래스·vended logs 가격을 혼합하지 않았다. 실제 채택 기능의 청구 항목과 적용 시점 가격은 다시 확인한다.

`I`=월 유입 GB, `S`=월평균 과금 저장 GB, `Q`=월 검색 스캔 GB라면 기본 비교식은:

```text
월 기본비용(USD) = 0.76 × I + 0.0314 × S + 0.0076 × Q
```

실제 로그량이 아닌 **가정별 산술 예시**다. 30일 가동, 7일 보관의 정상상태, 저장 비율 1(압축 이득을 가정하지 않음), 월 스캔량=월 유입의 2배를 사용한다. 저장은 `S=일 유입×7`로 가정한다. 첫 달의 채워지는 기간이나 과금 메타데이터·최소 이벤트 오버헤드 등을 세밀히 모델링한 청구 예측은 아니다.

| 가정: 일 유입 | 월 유입 I | 평균 저장 S | 월 스캔 Q | 수집+저장+스캔 소계 |
|---:|---:|---:|---:|---:|
| 0.1GB | 3GB | 0.7GB | 6GB | **$2.35** |
| 1GB | 30GB | 7GB | 60GB | **$23.48** |
| 5GB | 150GB | 35GB | 300GB | **$117.38** |

무료 구간·크레딧·계정 내 공유 사용량·세금·환율은 적용하지 않았다. 예시는 소계이지 총 AWS 비용이 아니다. NAT Gateway/VPC interface endpoint·전송·KMS·Live Tail·추가 Container Insights 지표/로그·감사 로그·다중 전송 등은 선택에 따라 추가된다. 특히 private EKS 전송 경로의 시간당 고정비가 작은 로그 비용보다 클 수 있으므로 기존 네트워크 재사용 여부를 준혁님과 확인한다. 예산 상한과 알림은 사용 중단을 보장하는 차단 기능이 아니다.

그룹·시간 범위를 좁히고 dashboard 자동 새로고침과 반복 전체 검색을 제한한다. `limit`을 붙였다는 이유만으로 스캔 비용이 일정하거나 0이라고 보지 않는다.[C6]

### EKS를 며칠만 켜는 경우

EC2·EKS 로그량을 분리해 `월 유입 = EC2 일 유입 × EC2 수집일 + EKS 일 유입 × EKS 수집일`로 계산한다. EKS에서 하루 1GB씩 **5일**만 모으면 수집은 5GB다. 스캔을 10GB로 가정하고, 각 로그가 7일 보관되며 같은 30일 청구 기간에 보관 구간이 모두 들어온다면 평균 저장은 약 1.17GB이고 **EKS 로그 소계는 약 $3.91**이다. 5일은 계산 예시이며 실제 가동일과 조회량은 확인한다. EKS를 내려도 이미 저장한 로그에는 보관·이후 검색 비용이 발생할 수 있다.

[현재 EKS Terraform][G3]은 사설 서브넷의 NAT Gateway 경로를 정의한다. 기존 NAT를 재사용하면 로그로 늘어나는 처리량과 해당 전송 비용을 먼저 계산한다. NAT가 꺼지는 시점은 실제 리소스 삭제로 확인한다. 인터넷 송신 없이 구성할 경우 Logs 인터페이스 엔드포인트와 자격 발급 경로(IRSA는 지역 STS, Pod Identity는 EKS Auth)를 확인한다. 인터페이스 엔드포인트는 생성된 가용 영역·시간·처리량 기준으로 계산한다.[C7][C8][C9]

### Loki 자체 운영

Loki 사용료만 보고 $0으로 비교하지 않는다. 같은 보관·검색·내구성 조건에서 다음을 더한다.

```text
증분 EC2/EKS 노드 시간 + EBS 용량/IOPS + S3 저장/요청
+ 전송/NAT/endpoint + 백업·복구 + 운영 시간
```

기존 노드 여유로 운영할 수 있는지는 실측 전이다. 더 큰 EC2로 올려야 한다면 증가분 전체가 비용 비교에 들어간다. S3 저장 단가만으로 CloudWatch 총액과 비교하거나, 로컬 PVC의 낮은 비용을 같은 내구성의 대안으로 계산하지 않는다. Loki의 수집/검색 메모리·압축률·S3 요청 수가 미측정이라 현재 단계에서 숫자로 우열을 확정하지 않는다.

## 6. 수집·검색 범위와 데이터 보호

- 공통 필드 제안: UTC timestamp, 환경/클러스터, namespace, 서비스, Pod/컨테이너, severity, request/trace 식별자. 실제 앱 로그에 이 필드가 모두 있다고 가정하지 않는다. 서비스별 포맷·멀티라인·access 로그·health 로그량을 먼저 확인한다.
- Loki label은 환경·namespace·서비스 등 제한된 값부터 시작한다. 요청 ID·사용자 ID·질문 원문·매번 달라지는 값을 index label로 만들지 않는다. 검색 필드/structured metadata 후보와 식별 보관 정책은 따로 정한다.[L7]
- CloudWatch는 환경/목적 단위 그룹과 Pod/컨테이너를 구분할 stream을 검토한다. 개인이나 요청마다 새 로그 그룹을 만들지 않는다. 로그 그룹 retention 기본값은 무기한이므로 선택한 보관 기간을 명시한다.[C3]
- 토큰·Authorization·쿠키·비밀번호·API 키·개인 이메일·질문/응답 원문은 수집 전 단계부터 제외한다. 검색 화면에서만 가리는 것을 원본 유출 방지로 보지 않는다. 정상 request ID도 개인정보와 연결될 수 있어 열람/보관 범위는 협의한다.
- 오류 로그만 남기면 성공 요청과 지연의 연결이 끊길 수 있다. 반대로 전체 DEBUG를 켜면 비용·개인정보 위험이 커진다. 초기 INFO/WARN/ERROR와 health/access 로그 제외·샘플링 여부는 서비스 담당과 정한다.
- Grafana에서 메트릭→로그로 이동할 때 namespace/service/Pod와 시간 범위를 맞춘다. request ID 전파가 실제로 구현되지 않았다면 서비스 간 추적이 된다고 시연하지 않는다.

확인할 검색 흐름은 “알림의 시간·서비스 확인 → 해당 Pod 로그 → 오류 종류/요청 식별자 필터 → 직전 배포·재시작 시각 비교”다. LogQL·Logs Insights 실제 쿼리는 선택 후 실제 필드명으로 검증한다. 현재 문서에는 실행 가능한 것처럼 보이는 가짜 앱 필드 쿼리를 넣지 않았다.

### 검색 시연과 개인정보 확인

[docs#74][G4] 시연은 합성 데이터로 진행한다. 앱에서 같은 요청 ID가 전파되는 경로를 확인한 뒤 요청 한 건을 보내고, 시간과 서비스 범위를 좁혀 **동일 ID가 서로 다른 두 서비스의 로그에 보이는지** 확인한다. 별도로 통제된 오류 한 건을 시간·서비스·오류 수준으로 찾아 검색 조건과 결과 화면을 문서에 남긴다. [auth 구조화 로그 #31][G5]과 대상 서비스의 ID 기록 상태를 확인하고, ID 연결이 빠진 경우 단일 서비스 검색 결과와 남은 구현을 기록한다.

비밀값·개인정보는 앱에서 기록하지 않는 것을 우선하고 수집기에서도 민감 필드를 제거한다. JSON에 없는 자유 형식 메시지·예외·URL 쿼리에도 값이 들어갈 수 있으므로 구조화 필드만 제거하는 설정에 의존하지 않는다. 시험에는 실제 값 대신 합성 이메일·토큰 표식을 사용해 원본 앱 로그·수집 결과·공유 캡처를 확인한다. 열람은 팀의 지정 역할에 한정하고 7일 보관 제안은 회의에서 정한다.

## 7. 공동 결정 및 현장 검증

| 결정할 항목 | 제안·확인 자료 | 함께 확인 |
|---|---|---|
| 첫 방식 | CloudWatch Standard 우선 후보, 비용·권한 조건 불충족 시 Loki 재검토 | 준혁·규진·현우 |
| 범위 | 현재 앱 stdout/stderr 우선; host/dataplane/EKS control plane 별도 | CN·각 서비스 담당 |
| 보관·비용 | 7일 초기 제안, 로그량 실측 후 월 USD 상한·조회 빈도 결정 | CN 리드·팀 |
| IAM·수집기·네트워크 | 수집 쓰기/조회 읽기 분리, EKS IRSA/Pod Identity, 제한된 hostPath와 HTTPS egress | 준혁·규진 |
| 실측 | 일 유입량·stream 수·평시/배포 최고 메모리·버퍼·검색 스캔량 | 현우, 환경 접속은 공동 |
| 이관·장애 | EC2/EKS 분리·중복 방지, 미전송 유실·retention 삭제·복구 범위 | 규진·현우 |

채택 후 별도 GitOps PR과 공동 설치 시간에 아래를 검증한다. 현재는 모두 미수행이다.

- [ ] 마스킹한 샘플로 앱별 시간/필드·한글·멀티라인·CRI 파싱 확인
- [ ] 노드/수집기 재시작·배포/rotation 때 위치 복구·중복/유실 범위 확인
- [ ] 목적지 일시 불가 시 제한된 버퍼·재시도·drop/전송 오류와 디스크 상한 확인
- [ ] 실제 workload의 쓰기/읽기 권한·접근 거절·비밀값 제외 확인
- [ ] retention 만료·삭제 지연·기존 기간 변경의 영향 확인
- [ ] 서비스/Pod/시간 검색, 지표→로그 이동과 기존 Grafana/앱 영향 확인
- [ ] 가동일 로그량·월 환산 비용·추가 노드/네트워크 비용을 재계산
- [ ] EKS 이전 후 EC2 로그 열람·중복 수집 중단·보관 종료 담당 기록

## 공식 자료·현재 프로젝트 근거

모두 2026-11-17 열람. 11/23에는 현재 GitOps·시연 이슈와 EKS 전송 경로를 추가 대조했다. 공식 latest 문서는 바뀔 수 있어 구현 PR에서 채택 버전으로 다시 검증한다.

- [현재 관측 계획 docs#44](https://github.com/kdt-ureka/ureka-docs/pull/44), [상위 관측 작업 docs#39](https://github.com/kdt-ureka/ureka-docs/issues/39)
- [L1 Loki deployment modes](https://grafana.com/docs/loki/latest/get-started/deployment-modes/)
- [L2 Filesystem storage](https://grafana.com/docs/loki/latest/operations/storage/filesystem/)
- [L3 Loki retention](https://grafana.com/docs/loki/latest/operations/storage/retention/)
- [L4 Loki local installation·인증 주의](https://grafana.com/docs/loki/latest/setup/install/local/)
- [L5 Alloy loki.source.kubernetes](https://grafana.com/docs/alloy/latest/reference/components/loki/loki.source.kubernetes/)
- [L6 Promtail EOL](https://grafana.com/docs/loki/latest/send-data/promtail/)
- [L7 Loki label 권고](https://grafana.com/docs/loki/latest/get-started/labels/bp-labels/)
- [C1 AWS Fluent Bit DaemonSet](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Container-Insights-setup-logs-FluentBit.html)
- [C2 Fluent Bit AWS credentials](https://docs.fluentbit.io/manual/administration/aws-credentials)
- [C3 CloudWatch Logs·retention 기본값](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/)
- [C4 Fluent Bit buffering](https://docs.fluentbit.io/manual/administration/buffering-and-storage)
- [C5 Grafana CloudWatch datasource](https://grafana.com/docs/grafana/latest/datasources/aws-cloudwatch/configure/)
- [C6 Logs Insights QL·검색 범위 권고](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/CWL_QuerySyntax.html)
- [P1 CloudWatch 가격·리전별 과금 안내](https://aws.amazon.com/cloudwatch/pricing/)
- [P2 AWS Price List 서울 리전 원본 JSON](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonCloudWatch/current/ap-northeast-2/index.json): 위 표의 usage type·SKU·version으로 확인

[C7]: https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/cloudwatch-logs-and-interface-VPC.html
[C8]: https://docs.aws.amazon.com/eks/latest/userguide/private-clusters.html
[C9]: https://aws.amazon.com/privatelink/pricing/
[G1]: https://github.com/kdt-ureka/ureka-gitops/blob/main/environments/ec2/observability/values.yaml
[G2]: https://github.com/kdt-ureka/ureka-gitops/issues/38#issuecomment-7014533818
[G3]: https://github.com/kdt-ureka/ureka-gitops/blob/main/infra/environments/eks/main.tf
[G4]: https://github.com/kdt-ureka/ureka-docs/issues/74
[G5]: https://github.com/kdt-ureka/ureka-auth/issues/31
