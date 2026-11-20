# NetworkPolicy 작업 계획 (gitops#39, #40, #41)

EC2 공유 환경(dev)에서 서비스끼리 필요한 연결만 열고 나머지를 막는 작업의 계획입니다. 무엇을 바꾸고, 어떻게 시험하고, 잘못되면 어떻게 되돌리는지 적었습니다. 시험 기록은 4번에 있습니다.

## 한눈에 보기

| 일 | 내용 | 누가 | 바꾸는 곳 |
|---|---|---|---|
| gitops#39 | dev로 들어오는 연결은 기본으로 전부 막는다 | 준혁님 | gitops#76 |
| gitops#40 | 서비스마다 필요한 연결만 연다 | 준혁님 | gitops#76 |
| gitops#41 | 막혀야 할 연결이 실제로 막히는지 시험하고 표로 남긴다 | 규진, 준혁님 | `scripts/netpol/probe.sh`, `flow.py` |
| 이어서 할 일 | 지표 포트(9091) 시험 | 규진 | 관측 수집을 켤 때 ([카나리 작업 계획](06-카나리-작업계획.md) 2장) |
| 이어서 할 일 | EKS에서도 같은 시험 | 규진 | gitops#49 |

<details>
<summary>처음 보는 분을 위한 설명: 왜 필요하고, 내부 토큰과 무엇이 다른가</summary>

서버 안의 파드는 기본으로 서로 전부 연결할 수 있습니다. 파드 하나가 뚫리면 거기서 다른 파드로 바로 갈 수 있습니다. 그래서 필요한 길만 열어 두고 나머지는 막습니다. 11/13에 이 일을 Istio 대신 **NetworkPolicy + 내부 토큰**으로 하기로 정했습니다.

![NetworkPolicy는 도착 전에 끊고, 토큰은 도착 후 401을 준다](images/np-01-policy-vs-token.svg)

| | 내부 토큰 | NetworkPolicy |
|---|---|---|
| 누가 막나 | 서비스 코드 | 서버의 네트워크 |
| 언제 막나 | 요청이 도착한 **뒤** | 요청이 도착하기 **전** |
| 막히면 보이는 것 | 401 응답 | 시간 초과 또는 연결 거부 |
| 어디에 적나 | 서비스 레포의 코드 | gitops 레포의 YAML |

NetworkPolicy는 파드의 **이름표**(label)로 "누가 누구에게 들어와도 되나"를 적은 규칙입니다. 규칙이 여러 개면 **하나라도 허용하면 통과**합니다. 그래서 규칙 파일만 보고 판단하지 않고, 실제로 연결을 시도해서 확인합니다.

</details>

---

## 1. 바꾸는 것

전부 gitops 레포이고, gitops#76 하나로 넣습니다.

| 파일 | 내용 |
|---|---|
| `environments/ec2/dev/networkpolicy/default-deny-ingress.yaml` | dev로 들어오는 연결 기본 거부 (#39) |
| `environments/ec2/dev/networkpolicy/allow-ingress.yaml` | 아래 15개 길만 허용 (#40) |
| `tests/networkpolicy/expected.json` | 열려야 할 길·막혀야 할 길 표 (시험의 정답지) |
| `scripts/netpol/probe.sh` | 보내는 쪽 × 받는 쪽 조합을 전부 찔러 보고 표와 비교 |
| `scripts/netpol/flow.py` | 정문(Traefik)부터 가입 → 로그인 → 추천까지 실제 흐름 확인 |
| `docs/ec2-networkpolicy.md` | EC2에서 넣고 시험하고 되돌리는 순서 |

## 2. 열린 길

![열린 길 15개](images/np-02-paths.svg)

화살표는 **먼저 연결을 거는 방향**입니다. 답장은 같은 연결로 자동으로 돌아오고, 반대 방향으로 먼저 거는 것은 막힙니다. 예: auth → content는 열려 있지만 content → auth는 막힙니다.

| 출발 → 도착 | 이유 |
|---|---|
| Traefik → frontend | 밖에서 들어오는 요청의 입구 |
| frontend → auth, chat, content, ops | frontend의 nginx가 `/api/*`를 넘기는 곳. 다른 서비스는 auth를 부르지 않음(JWT는 공개키로 각자 검증) |
| auth → chat, content | 회원 탈퇴 때 그 서비스의 데이터 정리 |
| auth → Redis, Mailpit | 리프레시 토큰 저장, 인증 메일 보내기(SMTP 1025) |
| chat → content, recommend | 작품 정보, 추천 |
| chat-worker → content, recommend | 작품 정보, 추천 |
| content → Redis | 로그아웃 등으로 폐기된 토큰인지 확인 |
| recommend → content | 실제 모드에서 작품 목록 조회 (모의 모드에서는 호출 없음) |

이유는 gitops `environments/ec2/dev/networkpolicy/allow-ingress.yaml`의 주석에서 옮겼습니다. 이 15개 말고는 모두 막힙니다. DB(RDS)는 서버 밖에 있어 이 규칙의 대상이 아니고, DB 보안 그룹과 서비스별 DB 계정으로 막습니다.

## 3. 시험 방법

EC2 안에서 두 스크립트를 돌립니다. 손으로 `curl`을 하나씩 칠 필요가 없습니다.

| 순서 | 무엇 | 통과 기준 |
|---|---|---|
| 1 | 규칙을 넣기 **전** `flow.py` | 모두 PASS (기준선) |
| 2 | gitops#76 병합 → Argo CD 동기화 | 규칙 앱 Synced·Healthy |
| 3 | `probe.sh` | 표와 다른 줄 0개 |
| 4 | 규칙을 넣은 **뒤** `flow.py` | 모두 PASS |
| 5 | 파드·Argo CD 상태 | 모두 Ready, 재시작 늘지 않음, 앱 Synced·Healthy |

명령은 gitops `docs/ec2-networkpolicy.md`의 "EC2 시험"에 있습니다.

**결과 읽는 법**

| 보이는 것 | 뜻 |
|---|---|
| 시간 초과 (TimeoutError) | 규칙이 막음 |
| 연결 거부 (ConnectionRefusedError) | 규칙이 막음. EC2에서는 이것도 나옴 (kind에서는 모두 시간 초과였음) |
| 401 | 연결은 됨. 토큰이 막은 것이라 **규칙으로는 안 막힌 것** |
| 200 등 응답 | 연결됨 |

## 4. 시험 기록 (2026-11-19, EC2)

**152개 조합 모두 규칙대로 동작했고, 가입 → 로그인 → 추천도 정상이었습니다.** 전체 표는 gitops#41에 있습니다.

| 시험 | 결과 |
|---|---|
| 넣기 전 `flow.py` | 모두 PASS |
| `probe.sh` | 152개 조합, 표와 다름 0개 (열림 15개, 막힘 137개) |
| 넣은 뒤 `flow.py` (정문 Traefik부터) | 모두 PASS |
| 파드 | 모두 Running. chat-worker 재시작 1회는 DNS 일시 실패로 규칙과 무관 |

짚을 점

- 다른 네임스페이스에서 이름표만 흉내 낸 파드(Traefik 흉내, Prometheus 흉내)도 막혔습니다. 규칙이 이름표뿐 아니라 네임스페이스까지 보고 있다는 뜻입니다.
- 지표 포트(9091)는 수집이 꺼져 있어 이번에 시험하지 않았습니다.

## 5. 이어서 할 일

| # | 무엇 | 언제 | 통과 기준 |
|---|---|---|---|
| 1 | 9091 시험: auth·content 지표 포트는 Prometheus만 들어오는지 | 관측 수집을 켤 때 ([카나리 작업 계획](06-카나리-작업계획.md) 2장 Prometheus 연결) | `probe.sh`에 9091 대상을 더해 돌렸을 때 Prometheus 말고는 막힘 (`docs/ec2-networkpolicy.md` "EC2 시험" 5번) |
| 2 | Rollouts → Prometheus 길을 연 뒤 다시 시험 | 카나리 작업 계획 2장에서 길 규칙을 넣은 뒤 | 새 규칙이 Prometheus 9090만 열고 dev에는 영향 없음 |
| 3 | EKS에서 같은 시험 | gitops#49 | EKS에서도 152개 조합이 표대로 |
| 4 | 내부 토큰을 코드에서 뺄지 논의 | EKS 시험까지 끝난 뒤 | 그 전까지는 NetworkPolicy와 토큰을 둘 다 둠 |

## 6. 잘못되면

| 상황 | 되돌리는 법 |
|---|---|
| 필요한 길이 막혀 서비스가 안 됨 (급함) | "전부 허용" 임시 규칙을 손으로 넣음. 몇 초 만에 다 열림. 9091까지 dev 전체에 열리므로 원인을 고치면 바로 지움 |
| 길 하나만 빠짐 | `allow-ingress.yaml`과 시험 표(`tests/networkpolicy/expected.json`)에 그 길을 더하는 PR |
| 보통 (관측 수집 꺼짐) | gitops#76을 되돌리는 PR |
| 막혀야 할 길이 열려 있음 | 준혁님께 알리고 규칙을 고친 뒤 그 줄을 다시 시험 |

**관측 수집을 켠 뒤에는 되돌리는 순서가 달라집니다.** 관측 규칙이 auth·content를 지표 포트만 받게 묶기 때문에, dev 규칙만 되돌리면 업무 연결(8080)이 계속 막힙니다. 자세한 순서는 gitops `docs/ec2-networkpolicy.md`의 "되돌리기"에 있습니다.

## 7. 용어

| 말 | 뜻 |
|---|---|
| 파드 | 우리 프로그램이 실제로 도는 단위 |
| 네임스페이스 | 서버 안을 나눈 칸. 우리 서비스는 `dev`, 관측 도구는 `observability` |
| NetworkPolicy | 어느 파드가 어느 파드에 연결해도 되는지 적은 규칙 |
| 기본 거부 | 허용한 것 말고는 전부 막는 것 |
| 이름표 (label) | 파드에 붙인 꼬리표. 규칙은 이것으로 대상을 고름 |
| 내부 토큰 | 서비스끼리 부를 때 붙이는 비밀값(`X-Internal-Token`). 틀리면 401 |
| 9091 | auth·content가 지표(숫자)를 내보내는 포트. Prometheus만 들어와야 함 |
