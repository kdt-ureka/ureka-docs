# Ureka Docker 시작 가이드 (Mac)

Docker를 처음 쓰는 분을 위한 문서입니다. 설치부터 Ureka 서비스 실행까지 30분 정도 걸립니다.

> 원본: `drafts/phase3/AI팀-Docker-가이드.html` (2026-11-05, CN 팀)을 Markdown으로 옮겼습니다.

목차: [Docker란](#00-docker를-왜-쓰나) · [설치](#01-docker-desktop-설치) · [설치 확인](#02-설치-확인) · [코드 받기](#03-코드-받기) · [서비스 실행](#04-ureka-서비스-실행) · [명령어 정리](#05-자주-쓰는-명령어) · [문제 해결](#06-막힐-때) · [지킬 것](#07-꼭-지킬-것)

## 00. Docker를 왜 쓰나

"내 컴퓨터에서는 되는데 다른 사람 컴퓨터에서는 안 돼요"를 없애려고 씁니다. 프로그램과 프로그램이 돌아가는 환경(Python 버전, 라이브러리)을 상자 하나에 같이 담아서, 어느 컴퓨터에서든 똑같이 실행합니다.

| 용어 | 뜻 | 비유 |
|---|---|---|
| **Dockerfile** | 상자를 만드는 순서를 적은 파일 | 레시피 |
| **이미지** | Dockerfile로 만든 완성본. 바뀌지 않음 | 밀키트 |
| **컨테이너** | 이미지를 실제로 실행한 것 | 밀키트로 만든 요리 |

Ureka는 서버(EKS)에도 이 이미지를 그대로 올립니다. 그래서 로컬에서 Docker로 돌아가면 서버에서도 같은 방식으로 돌아갑니다.

> 참고: 기존처럼 `.venv`로 개발해도 됩니다. Docker는 PR을 올리기 전에 "서버와 같은 환경에서도 되는지" 확인하는 용도로 쓰면 충분합니다.

## 01. Docker Desktop 설치

### ① 내 Mac 칩 확인

화면 왼쪽 위 Apple 메뉴 → **이 Mac에 관하여**에서 **칩** 항목을 봅니다.

- **Apple M1·M2·M3·M4…** → Apple Silicon용
- **Intel** → Intel용

### ② 내려받기 (둘 중 하나)

**방법 A. 공식 사이트**: [docker.com/products/docker-desktop](https://www.docker.com/products/docker-desktop/)에서 내 칩에 맞는 **Download for Mac**을 누릅니다. 받은 `Docker.dmg`를 열고, 고래 아이콘을 **Applications** 폴더로 끌어 놓습니다.

**방법 B. Homebrew**를 이미 쓰고 있다면:

```bash
brew install --cask docker
```

### ③ 처음 실행

1. 응용 프로그램에서 **Docker**를 엽니다.
2. 약관 화면이 나오면 읽고 동의합니다. 학습·교육 목적 사용은 무료 범위입니다.
3. 설정 도구 설치를 위해 **Mac 로그인 비밀번호**를 물어볼 수 있습니다. 본인 Mac 비밀번호를 넣으면 됩니다.
4. Docker 계정 로그인은 **건너뛰어도 됩니다**(Skip).
5. 화면 위쪽 메뉴 막대에 **고래 아이콘**이 생기고, 움직임이 멈추면 준비 완료입니다.

> ⚠️ Docker Desktop은 **켜져 있어야** docker 명령이 동작합니다. Mac을 재시동했다면 다시 열어 주세요.

## 02. 설치 확인

터미널(응용 프로그램 → 유틸리티 → 터미널)을 열고 차례로 입력합니다.

```bash
docker version
```

**Client**와 **Server** 두 부분이 모두 나오면 정상입니다. Server 부분에 오류가 나면 Docker Desktop이 아직 켜지는 중입니다.

```bash
docker run --rm hello-world
```

✅ `Hello from Docker!`로 시작하는 문장이 나오면 설치 끝입니다. `--rm`은 실행이 끝난 컨테이너를 자동으로 지우는 옵션입니다.

## 03. 코드 받기

Ureka 저장소는 비공개라 **GitHub `kdt-ureka` 조직 초대를 수락**한 계정이어야 받을 수 있습니다. 초대 메일이 없으면 CN 팀(송준혁)에게 GitHub 아이디를 알려 주세요.

GitHub CLI가 있으면 가장 쉽습니다.

```bash
brew install gh
gh auth login
```

질문에는 **GitHub.com → HTTPS → 브라우저로 로그인**을 고르면 됩니다. 그다음 작업 폴더에서 저장소를 받습니다.

```bash
gh repo clone kdt-ureka/ureka-recommend
cd ureka-recommend
```

## 04. Ureka 서비스 실행

### 추천 서비스 (ureka-recommend)

**① 이미지 만들기.** 저장소 폴더 안에서 실행합니다. 처음에는 몇 분 걸리고, 두 번째부터는 빨라집니다.

```bash
docker build -t ureka-recommend:local .
```

빌드 중에 **코드 검사(ruff)와 테스트(pytest)**가 자동으로 돕니다. 하나라도 실패하면 빌드가 멈춥니다. CI(GitHub Actions)도 같은 검사를 합니다.

**② 실행하기.**

```bash
docker run --rm --name ureka-recommend-check -p 127.0.0.1:8000:8000 ureka-recommend:local
```

- `-p 127.0.0.1:8000:8000`: 내 Mac의 8000번 포트를 컨테이너의 8000번에 연결합니다. `127.0.0.1`을 붙이면 같은 와이파이의 다른 사람은 접속할 수 없습니다.
- `--name`: 컨테이너 이름입니다. 멈추거나 로그를 볼 때 이 이름을 씁니다.

**③ 확인하기.** 터미널 창을 **하나 더** 열고 입력합니다.

```bash
curl -fsS http://localhost:8000/healthz
curl -fsS http://localhost:8000/readyz
```

`{"status":"ok"}`, `{"status":"ok","mode":"mock"}`가 나오면 성공입니다. 브라우저에서 `http://localhost:8000/docs`를 열면 API 화면(Swagger)도 볼 수 있습니다.

mock 추천 응답도 받아 볼 수 있습니다.

```bash
curl -N -H 'Content-Type: application/json' -d '{"question":"비 오는 날 볼 영화","scenario":"ok-3"}' http://localhost:8000/internal/recommend
```

**④ 끄기.** 실행 중인 터미널에서 `Ctrl + C`를 누릅니다. `--rm` 때문에 컨테이너는 자동으로 지워집니다.

**⑤ 코드를 고쳤다면** ①부터 다시 합니다. 이미지는 만들 때의 코드를 담고 있어서, 다시 만들어야 고친 코드가 반영됩니다.

### 환경 변수(.env)가 필요할 때

지금 mock 모드는 .env 없이도 돕니다. 키를 넣어야 할 때는 이렇게 합니다.

```bash
cp .env.example .env
docker run --rm --name ureka-recommend-check --env-file .env -p 127.0.0.1:8000:8000 ureka-recommend:local
```

### 채팅 서비스 (ureka-chat)

2026-11-06 로컬 저장소의 README·pyproject.toml·Dockerfile 확인 기준, 현재 초기 실행 기반은 **Python 3.12·FastAPI**이며 Ruff·pytest를 실행합니다. Phase 2 아키텍처의 채팅 Spring 표기는 이전 설계이며 현재 실행 스택과 구분합니다. 이 확인은 업무 API·DB 연결이나 장기 스택 전환 완료를 뜻하지 않습니다.

추천 서비스와 같은 순서입니다. ureka-chat 저장소 폴더 안에서 실행합니다.

```bash
docker build -t ureka-chat:local .
docker run --rm --name ureka-chat-check -p 127.0.0.1:8082:8080 ureka-chat:local
```

- 컨테이너 내부 포트는 `8080`, 내 Mac 포트는 `8082`입니다.
- 빌드 중 `ruff check`·`ruff format --check`·`pytest`가 돌고, 하나라도 실패하면 빌드가 멈춥니다.

터미널을 하나 더 열고 확인합니다.

```bash
curl -fsS http://127.0.0.1:8082/healthz
curl -fsS http://127.0.0.1:8082/readyz
curl -fsS http://127.0.0.1:8082/internal/bootstrap
```

끄는 방법과 코드 변경 후 다시 빌드하는 방법은 추천 서비스와 같습니다. 8082번이 사용 중이면 `127.0.0.1:8082:8080`의 `8082`와 확인 주소를 함께 바꿉니다.

## 05. 자주 쓰는 명령어

| 하고 싶은 일 | 명령어 |
|---|---|
| 지금 실행 중인 컨테이너 보기 | `docker ps` |
| 내 Mac에 있는 이미지 보기 | `docker images` |
| 컨테이너 로그 보기 (계속 따라가기) | `docker logs -f ureka-recommend-check` |
| 다른 터미널에서 컨테이너 멈추기 | `docker stop ureka-recommend-check` |
| Docker가 쓰는 디스크 용량 보기 | `docker system df` |
| 안 쓰는 이미지 정리 | `docker image prune` |

Docker Desktop 앱의 **Containers**, **Images** 탭에서도 같은 내용을 버튼으로 볼 수 있습니다.

## 06. 막힐 때

| 증상 | 원인과 해결 |
|---|---|
| `Cannot connect to the Docker daemon` | Docker Desktop이 꺼져 있습니다. 앱을 열고 고래 아이콘이 멈출 때까지 기다리세요. |
| `command not found: docker` | 설치 직후라면 터미널을 닫고 새로 여세요. 그래도 안 되면 Docker Desktop을 한 번 실행해야 명령이 등록됩니다. |
| `port is already allocated` / `address already in use` | 8000번을 다른 프로그램이 쓰고 있습니다. `.venv`로 띄운 uvicorn이나 이전 컨테이너일 가능성이 큽니다. `docker ps`로 확인해 멈추거나, `lsof -i :8000`으로 누가 쓰는지 봅니다. |
| `The container name ... is already in use` | 같은 이름의 컨테이너가 남아 있습니다. `docker stop ureka-recommend-check` 후 다시 실행하세요. |
| 빌드 중 `ruff`나 `pytest`에서 멈춤 | Docker 문제가 아니라 **코드 검사·테스트 실패**입니다. 출력된 파일과 줄을 고치세요. 서식 문제는 `.venv`에서 `python -m ruff format app tests`로 정리할 수 있습니다(파일이 바뀌니 diff 확인). |
| 빌드 중 `hash` 관련 오류 | 의존성 고정 파일(requirements*.txt)과 pyproject.toml이 안 맞습니다. 라이브러리를 추가했다면 README의 "공통 의존성 고정 파일" 절차로 다시 만들어 함께 커밋하세요. |
| 디스크가 부족하다고 나옴 | `docker system df`로 확인하고 `docker image prune`으로 안 쓰는 이미지를 지웁니다. 무엇을 지우는지 모르겠으면 실행 전에 물어봐 주세요. |
| Mac이 많이 느려짐 | Docker Desktop → Settings → Resources에서 메모리를 조정할 수 있습니다. 쓰지 않을 때는 Docker Desktop을 종료해도 됩니다. |

위에 없는 오류는 **오류 문장 전체**와 **실행한 명령어**를 같이 보내 주세요. 키나 비밀번호가 들어 있으면 그 부분은 지우고 보냅니다.

## 07. 꼭 지킬 것

1. **`.env`는 커밋하지 않습니다.** 키는 `.env`나 실행 옵션으로만 넣고, Dockerfile이나 코드에 적지 않습니다.
2. **포트는 `127.0.0.1:`을 붙여 엽니다.** 붙이지 않으면 같은 네트워크의 다른 사람도 접속할 수 있습니다.
3. **출처를 모르는 이미지를 받지 않습니다.** Ureka Dockerfile이 쓰는 공식 이미지(`python:3.12-slim`)만 쓰면 됩니다.
4. **AWS(ECR)에 직접 이미지를 올리지 않습니다.** main에 합쳐지면 CI가 자동으로 올립니다. AWS 키를 만들거나 받지 마세요.
5. **PR 올리기 전에 `docker build`가 통과하는지** 한 번 확인하면 CI 실패가 줄어듭니다.

---

Ureka CN 팀 · 2026-11-05 · 문의: 송준혁. 수정은 이 저장소(ureka-docs)에 PR로 올립니다.
