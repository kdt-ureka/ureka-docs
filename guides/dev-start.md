# Ureka 개발 시작 가이드

최종 확인: 2026-11-08(ureka-local#3 병합 반영) · 각 저장소 `main`의 README·Dockerfile·`.env.example`·CI 기준

Ureka(kdt-ureka) 저장소에서 처음 개발을 시작할 때 보는 문서입니다. 저장소별 실행·검사 명령, 환경 변수·배포 원칙, `ureka-gitops` 규칙을 모았습니다.

- 작업 흐름·이슈·커밋·PR·리뷰·병합 규칙은 [git conventions](../conventions/git%20conventions.md)이 기준입니다. 이 문서에 다시 적지 않습니다.
- 서비스별 세부 실행 방법은 각 저장소 README가 기준입니다. 이 문서와 README가 다르면 README를 확인하고, 둘 중 틀린 쪽을 PR로 고칩니다.
- 버전이나 실행 방법이 문서와 다르면 임의로 업그레이드하지 말고 담당자와 확인합니다.

> 이전 판: 팀 개발 시작 가이드 v1.3(2026-11-04, Notion). 그 뒤 바뀐 것: 채팅 Kotlin → **Python 3.12 FastAPI**(11/05), 프론트 npm → **pnpm**(11/06), 정본 Notion·Drive → **ureka-docs**(11/06), 저장소 7개 → **11개**, 7개 이미지 저장소의 **ECR 자동 게시**(11/08).

목차: [1. 시작 전](#1-시작-전) · [2. 저장소별 개발 환경](#2-저장소별-개발-환경과-실행) · [3. 작업 흐름](#3-작업-흐름과-작성-규칙) · [4. 환경 변수·배포](#4-환경-변수연동배포-원칙) · [5. ureka-gitops](#5-ureka-gitops-규칙)

## 1. 시작 전

### 저장소 받기

저장소는 모두 `kdt-ureka` 조직에 있습니다. 비공개 저장소는 조직 초대를 수락한 계정만 받을 수 있습니다. 저장소 목록과 담당은 [README의 저장소 목록](../README.md#저장소-목록-kdt-ureka-2026-11-06)을 봅니다.

**한 폴더에 나란히 clone합니다.** 각 저장소의 `AGENTS.md`가 `../ureka-docs/`를, `ureka-local` compose가 `../../ureka-*`를 찾기 때문입니다. 상위 `kdt-ureka/` 폴더 자체는 Git 저장소가 아닙니다.

```text
kdt-ureka/
  ureka-docs/  ureka-auth/  ureka-content/  ureka-ops/  ureka-common/
  ureka-chat/  ureka-recommend/  ureka-ingest/  ureka-frontend/
  ureka-local/  ureka-gitops/
```

```bash
mkdir -p kdt-ureka && cd kdt-ureka
gh repo clone kdt-ureka/ureka-docs
gh repo clone kdt-ureka/ureka-auth   # 맡은 저장소를 같은 방식으로
```

GitHub CLI가 없으면 `git clone git@github.com:kdt-ureka/<저장소>.git`(SSH) 또는 HTTPS 주소를 씁니다. Docker 설치가 처음이면 [Docker 시작 가이드](ai-docker-guide.md)를 먼저 봅니다.

### 한눈에 보기

| 저장소 | 언어·도구 | 컨테이너 포트 | 로컬 호스트 포트 | 이미지 |
|---|---|---|---|---|
| `ureka-auth` | Kotlin 1.9.25 · Spring Boot 3.5.16 · Java 21 · Gradle Wrapper | 8080 | 8081 | ECR `ureka/auth` |
| `ureka-chat` | Python 3.12 · FastAPI | 8080 | 8082 | ECR `ureka/chat` |
| `ureka-content` | Kotlin · Spring (JPA + QueryDSL) · Java 21 | 8080 | 8083 | ECR `ureka/content` |
| `ureka-ops` | Kotlin · Spring · Java 21 | 8080 | 8084 | ECR `ureka/ops` |
| `ureka-recommend` | Python 3.12 · FastAPI (기본 mock, 실제 모드 있음) | 8000 | 8000 | ECR `ureka/recommend` |
| `ureka-ingest` | Python 3.12 (1회 실행 worker, 포트 없음) | — | — | ECR `ureka/ingest` |
| `ureka-frontend` | React 18 · TypeScript · Vite · Node 24 · pnpm 10.28.0 | 8080 (nginx) | 개발 5173 / Docker 3000 | ECR `ureka/frontend` |
| `ureka-common` | Kotlin 공통 라이브러리 (GitHub Packages 발행 예정) | — | — | 없음 |
| `ureka-local` | Docker Compose · `run.sh` · `flow.py` | — | 위 포트 + 인프라 | 없음 |
| `ureka-gitops` | Terraform · Helm · Argo CD (**PUBLIC**) | — | — | 없음 |
| `ureka-docs` | Markdown | — | — | 없음 |

- 서버형 서비스는 모두 `/healthz`(프로세스 생존), `/readyz`(준비 상태)를 엽니다. `/readyz`의 의미(앱 상태만인지, DB 연결까지인지)는 서비스마다 README에 적혀 있습니다.
- `/internal/...` 경로는 서비스 간 호출 전용입니다. 외부 Ingress에 노출하지 않습니다.
- 여러 서비스를 한 컴퓨터에서 띄울 때 위 호스트 포트를 씁니다. 포트가 겹치면 `127.0.0.1:<호스트>:<컨테이너>`의 호스트 쪽만 바꿉니다.

## 2. 저장소별 개발 환경과 실행

모든 명령은 **해당 저장소 폴더 안에서** 실행합니다. Docker로 확인할 때는 로컬에 Java·Python·Node를 설치하지 않아도 됩니다.

### 2.1 Kotlin/Spring — auth · content · ops

공통: Java 21(Temurin), 저장소에 포함된 Gradle Wrapper(`./gradlew`, Windows는 `gradlew.bat`)를 씁니다. Gradle을 따로 설치하지 않습니다. IDE에서는 Gradle JVM 또는 `JAVA_HOME`을 JDK 21로 맞춥니다.

**Docker**

```bash
docker build -t ureka-auth:local .
docker run --rm --env-file .env -p 127.0.0.1:8081:8080 ureka-auth:local
curl -fsS http://localhost:8081/healthz
curl -fsS http://localhost:8081/readyz
```

- content는 `ureka-content:local`·`8083`, ops는 `ureka-ops:local`·`8084`로 바꿉니다. ops는 아직 환경 변수가 필요 없어 `--env-file` 없이 실행합니다.
- auth·content 이미지는 **테스트 없이** `bootJar`만 빌드합니다(테스트에 PostgreSQL·Redis가 필요해서). ops 이미지는 빌드 중 `test bootJar`를 함께 돌립니다.
- auth·content를 단독으로 띄우면 DB·Redis가 없어 `/readyz`가 503입니다. 함께 띄우려면 [2.4 ureka-local](#24-ureka-local--전체-로컬-통합-실행)을 씁니다.

**JDK 21로 직접 실행** (auth·content)

```bash
cp .env.example .env              # 값을 채운다. .env는 커밋하지 않는다
./gradlew bootJar
set -a; source .env; set +a
SERVER_PORT=8081 java -jar build/libs/app.jar   # content는 8083
```

ops는 `./gradlew bootRun --args='--server.port=8084'`로 띄웁니다.

**테스트용 DB** (auth·content)

테스트는 `127.0.0.1:54329`의 PostgreSQL(사용자 `postgres`, 비밀번호 없음, DB `ureka_auth_test`·`ureka_content_test`·`ureka_chat_test`, pgvector 필요)과 `127.0.0.1:63799`의 Redis를 씁니다. 저장소의 스크립트가 Docker 없이 띄웁니다.

```bash
scripts/test-env.sh start     # stop, status도 있음
./gradlew test
```

- macOS는 Homebrew로 `postgresql@18`·`pgvector`·`redis`가, Linux는 apt의 PostgreSQL·pgvector·redis-server가 있어야 합니다. 없으면 스크립트가 설치 명령을 알려 주고 멈춥니다.
- CI는 같은 포트에 service container(PostgreSQL·Redis)를 띄우고 `./gradlew --no-daemon test bootJar`를 돌립니다. ops는 DB 없이 `test bootJar`만 돌립니다.

**API 문서**: auth·content는 `API_DOCS_ENABLED=true`일 때 `/scalar`(기준 화면), `/swagger-ui/index.html`, `/v3/api-docs`를 엽니다. 운영은 `false`입니다.

**공통 코드**: 지금은 `com.ureka.common` 패키지(오류 형식·토큰 검증·내부 토큰 필터·요청 ID)가 각 Spring 서비스에 같은 내용으로 복사돼 있습니다. [ureka-common](#25-ureka-common--kotlin-공통-라이브러리)으로 옮기기 전까지 한 곳을 고치면 다른 서비스도 같이 맞춥니다.

### 2.2 Python 3.12 — chat · recommend · ingest

공통: 팀 버전은 **Python 3.12**입니다(`.python-version`은 안내 파일이며 Python을 설치해 주지 않습니다). 의존성은 해시 고정 파일로만 설치합니다. 검사는 Ruff(lint·format)와 pytest입니다. 코드 서식 기준은 [python coding convention](../conventions/python%20coding%20convention.md)을 따릅니다.

**가상 환경**

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install --require-hashes -r requirements-dev.txt
python -m pip install --no-deps -e .
```

이어서 저장소별로 실행합니다.

| 저장소 | 실행 | 비고 |
|---|---|---|
| chat | `python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8082` | `/readyz`는 PostgreSQL 연결(`DATABASE_URL`)과 `RECOMMEND_COMPLETION_RESERVE_SECONDS` 설정을 확인하며, 둘 중 하나라도 없으면 503입니다. 기본 인증 방식(`AUTH_CONTRACT_MODE=jwt`)에서는 인증 API가 토큰을 검증할 때 `JWT_PUBLIC_KEY` 또는 `JWT_PUBLIC_KEY_FILE`을 씁니다. 전체 실행 설정은 ureka-chat `README.md`의 "인증과 환경 변수"에 있습니다 |
| recommend | `python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000` | `MOCK_MODE=true`(기본)면 Gemini 키·DB 없이 정해진 JSON 응답을 돌려줍니다. 다만 `INTERNAL_SERVICE_TOKEN`을 설정하지 않으면 추천 요청이 모두 401입니다. 실제 모드(`MOCK_MODE=false`)는 `SEARCH_ENABLED`(기본 꺼짐)를 켜야 검색까지 이어지고, 꺼져 있으면 추천 요청과 `/readyz`가 503입니다. 설정은 ureka-recommend `README.md`의 "명시적 제한"에 있습니다 |
| ingest | `cp .env.example .env` 후 `python -m ingest check-config` | 서버가 아니라 1회 실행 작업. 명령은 `check-config`(설정 확인), `load-initial`(staging CSV 적재. `--with-embeddings`를 붙이면 임베딩까지 생성), `finalize-ott --run-id <번호>`(완료된 OTT 스냅샷을 현재 상태에 반영) |

**검사** (세 저장소 같음. CI도 같은 명령을 `pip check`와 함께 돌립니다)

```bash
python -m ruff check .
python -m ruff format --check .
python -m pytest -q
```

**Docker**

```bash
docker build -t ureka-chat:local .
docker run --rm --name ureka-chat-check -p 127.0.0.1:8082:8080 ureka-chat:local

docker build -t ureka-recommend:local .
docker run --rm --name ureka-recommend-check -p 127.0.0.1:8000:8000 ureka-recommend:local

docker build -t ureka-ingest:local .
docker run --rm --env-file .env ureka-ingest:local check-config
```

- 빌드 중 `ruff check`·`ruff format --check`·`pytest`를 돌리고, 하나라도 실패하면 빌드가 멈춥니다.
- 런타임 이미지에는 실행 의존성과 앱 코드만 들어가고 비root(uid 10001)로 실행합니다. `.env`·키는 이미지에 넣지 않습니다.
- recommend mock 응답 확인: 엔드포인트는 `POST /internal/v1/recommendations`(INT-REC-001)이고, 요청은 recommend-rag-v1 형식이며 `X-Request-Id`와 내부 토큰이 필요합니다. 응답 종류는 문장에 `[mock:zero]` 같은 표시어를 넣어 고릅니다. 실행 명령과 표시어 목록은 ureka-recommend `README.md`의 "로컬 실행과 검사", "mock 모드 시험용 표시어"를 따릅니다.

**의존성을 바꿀 때**

`pyproject.toml`이 선언의 기준이고, `requirements.txt`·`requirements-dev.txt`에 버전과 해시를 기록합니다. 의존성을 바꾸면 두 파일을 다시 생성해 함께 커밋합니다. 해시는 손으로 고치지 않습니다. 이미지와 같은 Linux·Python 3.12에서 생성하는 도구 컨테이너가 기본입니다.

```bash
docker build -f Dockerfile.tools -t ureka-chat-tools:local .   # 저장소 이름에 맞게
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/workspace" ureka-chat-tools:local
```

가상 환경에서 만들 때는 `python -m pip install "pip-tools==7.6.2"` 후 `scripts/lock-dependencies.sh`와 같은 명령을 씁니다(recommend·ingest). 생성 후 diff를 확인하고 Docker 빌드를 다시 돌립니다.

**데이터 파일(ingest)**: 원본 CSV·벡터(`.npy`)는 어느 저장소에도 커밋하지 않습니다. 저장소 밖 경로를 `DATA_DIR`로 지정합니다. ingest는 DDL을 실행하지 않고, 적재 전용 계정으로 content_db의 공용 스키마만 씁니다([architecture](../architecture/README.md#2026-11-06에-추가된-저장소의-역할)).

### 2.3 Frontend — ureka-frontend

Node.js 24(`.nvmrc`)와 pnpm(`package.json`의 `packageManager: pnpm@10.28.0`)을 씁니다. `corepack enable`로 맞추는 것을 권장합니다. npm·yarn으로 설치하지 않고, 의존성을 바꾸면 `package.json`과 `pnpm-lock.yaml`을 함께 커밋합니다. 코드 기준은 [react coding convention](../conventions/react%20coding%20convention.md)을 따릅니다.

```bash
cp .env.example .env
pnpm install --frozen-lockfile
pnpm dev                      # http://localhost:5173
```

- 개발 서버는 가짜 데이터를 쓰지 않습니다. `VITE_API_BASE_URL`을 비워 두면 **Vite 프록시**(`src/app/api/devProxy.ts`)가 `/api/auth/*`→8081, `/api/chat/*`→8082, `/api/content/*`→8083, `/api/admin/*`→8084로 보냅니다. 백엔드는 [2.4 ureka-local](#24-ureka-local--전체-로컬-통합-실행)로 띄웁니다.
- 가짜 API(MSW)는 Storybook(`pnpm storybook`, http://localhost:6006)·`pnpm test`·`pnpm e2e` 안에서만 씁니다. 운영 빌드에는 들어가지 않습니다.

**검사**

```bash
pnpm lint
pnpm typecheck
pnpm test
pnpm build
pnpm check:bundle     # 운영 빌드에 가짜 API·시연 화면이 없는지
pnpm e2e              # Playwright (처음은 pnpm exec playwright install chromium)
```

CI는 `pnpm install --frozen-lockfile`·`pnpm run lint`·`pnpm run build`를 돌리고, Docker 빌드에서 `lint`·`build`·`check:bundle`을 다시 돌립니다. `test`·`e2e`는 CI에 없으니 PR 전에 직접 돌리고 결과를 적습니다.

**Docker**

```bash
docker build -t ureka-frontend:local .
docker run --rm -p 127.0.0.1:3000:8080 ureka-frontend:local
curl -fsS http://localhost:3000/healthz
```

nginx가 `/api/{auth,chat,content,admin}/`을 `AUTH_UPSTREAM`·`CHAT_UPSTREAM`·`CONTENT_UPSTREAM`·`OPS_UPSTREAM`(기본값은 compose 서비스 이름)으로 넘깁니다. 단독으로 띄우면 API 호출은 502입니다. `VITE_` 값은 빌드에 박히므로 바꾸면 이미지를 다시 빌드합니다.

### 2.4 ureka-local — 전체 로컬 통합 실행

여러 서비스를 함께 띄워 기능·E2E를 확인하는 개발자용 세트입니다. **배포 설정이 아닙니다.** 배포 구조는 `ureka-gitops` + kind로 검증합니다. 형제 폴더의 각 저장소를 그 자리에서 빌드하므로 확인하려는 브랜치를 각 폴더에 체크아웃해 둡니다.

```bash
cd ureka-local/docker
./setup.sh                                    # 처음 한 번: .env와 JWT 키 생성
docker compose up -d --build                  # 이미지 빌드와 전체 실행
docker compose ps                             # 전부 healthy인지 확인
docker compose --profile seed run --rm seed   # 작품 임시 데이터 (처음 한 번)
docker compose --profile tools run --rm flow  # flow.py: 가입부터 로그아웃까지 API 흐름 확인
docker compose logs -f ureka-content          # 로그
docker compose down                           # 종료 (DB 유지)
docker compose down -v                        # 초기화 (DB 삭제)
```

- 접속: 프론트 http://localhost:3000, 메일(Mailpit) http://localhost:18025. 인프라는 PostgreSQL 15432, Redis 16379, SMTP 11025로 `127.0.0.1`에만 엽니다.
- `docker/.env`, `docker/keys/`는 `setup.sh`가 만드는 비밀값입니다. 커밋하지 않습니다.
- 로컬은 DB 1개·앱 계정 1개를 함께 씁니다. 서비스 간 데이터 접근 차단이나 계정별 권한 분리는 여기서 검증되지 않습니다.
- 순수 로컬(`./run.sh start`, 맥의 PostgreSQL·Redis·Mailpit 사용)도 있습니다. 서비스 포트가 같으므로 도커와 동시에 띄우지 않습니다.
- compose는 auth·chat·content·ops·recommend·frontend를 함께 띄웁니다. `flow`는 채팅 대화 단계와 탈퇴 전파 단계를 아직 건너뜁니다(건너뛴 이유를 실행 끝에 보여 줌). 처음 띄우는 방법은 이 폴더의 "로컬 도커 실행" 문서에 단계별로 있습니다.
- 아직 main에 없는 브랜치를 확인하려면 그 브랜치를 다른 폴더에 clone하고 `AUTH_DIR`·`CHAT_DIR` 등 `*_DIR` 변수로 가리킵니다.
- 호스트 포트가 겹치면 `docker/.env`에 `AUTH_PORT=18081`처럼 `*_PORT`로 바꿉니다.
- **적재 작업(ureka-ingest)**: 항상 켜 두는 서비스가 아니라 `docker compose --profile ingest run --rm ingest`로 한 번 실행합니다. 기본 명령은 `check-config`(설정 확인)이고, 적재는 `docker compose --profile ingest run --rm ingest load-initial`처럼 명령을 뒤에 붙여 실행합니다. 명령 설명은 [2.2절 표](#22-python-312--chat--recommend--ingest)에 있습니다. 원본 데이터는 저장소 밖 폴더(기본 `kdt-ureka/ureka-ingest-data`, `.env`의 `INGEST_DATA_DIR`)를 읽기 전용으로 붙이고, 앱 계정과 다른 적재 전용 계정을 씁니다.
- 실제 데이터로 ingest를 시험하기 전에 `INGEST_DATA_DIR`로 지정한 데이터 폴더 안에 빈 `output` 폴더를 만듭니다. 이 폴더가 없으면 읽기 전용 `/data` 아래에 `/data/output` 볼륨을 마운트하지 못해 컨테이너가 시작되지 않을 수 있습니다.

### 2.5 ureka-common — Kotlin 공통 라이브러리

auth·content·ops가 함께 쓸 JWT 검증·공통 오류 응답·`X-Request-Id` 라이브러리입니다. 실행 애플리케이션이 아니라 JAR로 **GitHub Packages**에 발행합니다. 업무 로직은 넣지 않습니다. Python 서비스(chat·recommend)는 쓰지 않고, JWT 검증 규칙은 ureka-docs 계약 문서로 맞춥니다(작성 예정).

**현재 상태(11/08)**: 저장소 설정만 있고 코드·빌드 파일이 없습니다. 첫 작업은 각 Spring 서비스에 복사된 `com.ureka.common`을 옮기는 것입니다. 발행 설정과 서비스에서 받는 방법(저장소 주소·인증)이 정해지면 이 절에 추가합니다.

## 3. 작업 흐름과 작성 규칙

[git conventions](../conventions/git%20conventions.md)을 따릅니다. 처음이라면 아래 순서로 읽습니다.

| 알고 싶은 것 | git conventions |
|---|---|
| 전체 흐름 (Notion 티켓·GitHub 이슈 → 최신 main → 브랜치 → PR → 리뷰 → Squash) | 3절 끝 "작업 흐름" |
| 브랜치 이름 `<타입>/<이슈번호>-<짧은-영문-설명>`, 이슈 생략 예외 | 3절 |
| 이슈 제목 `[타입] 작업 내용`과 본문 양식 | 3절 "이슈 제목과 본문" |
| `Closes #n` / `Refs #n`, 다른 저장소 이슈 연결 | 3절 "커밋·PR에서 이슈 연결" |
| 커밋·PR 제목 `<타입>: <한글 설명>` | 4·5절 |
| PR 본문 양식 (변경 내용·검증·영향·관련 이슈) | 6절 |
| 승인·병합 (Squash만, 작성자 병합, 문서 전용 PR 승인 면제와 예외) | 7절 |
| dev/prod 배포 승인 표 | 2절 "dev/prod 배포 원칙" |
| 작업 시작 전 확인 | 10절 |

자주 쓰는 명령:

```bash
git status                       # 미커밋 변경이 없는지 먼저 확인
git switch main
git pull --ff-only origin main
git switch -c feat/<이슈번호>-<설명>
```

- Squash 병합 뒤에는 그 브랜치를 다시 쓰지 않고 최신 main에서 새 브랜치를 만듭니다. Squash한 브랜치는 `git branch -d`가 거부할 수 있으니, PR이 병합됐고 이후 커밋이 없는지 확인한 뒤 `git branch -D <브랜치>`로 지웁니다.
- 실행하지 않은 검사를 통과로 적지 않습니다. 위 2장의 검사 명령 중 실제로 돌린 것만 PR 본문 "검증"에 적습니다.
- 서비스 저장소는 무료 플랜이라 main 보호를 켤 수 없습니다. main 직접 push 금지와 승인은 **사람이 지키는 규칙**입니다. `.github/workflows/` 변경 PR은 CN 승인을 받습니다(게시 권한과 연결되기 때문, [4장](#4-환경-변수연동배포-원칙)).

## 4. 환경 변수·연동·배포 원칙

### 비밀값

- 실제 `.env`, API 키, 비밀번호, 토큰, 개인키, 계정 ID는 **커밋하지 않습니다.** 변수 이름과 안전한 예시만 `.env.example`에 둡니다.
- 실수로 올렸다면 커밋을 지우는 것보다 **키를 먼저 폐기·재발급**하고 팀에 알립니다. 이력에 남은 값은 지워도 이미 노출된 것으로 봅니다.
- 프론트의 `VITE_` 변수는 브라우저 번들에 들어가는 공개 값입니다. 비밀값을 넣지 않습니다.
- 서비스 간 `/internal` 호출은 `INTERNAL_SERVICE_TOKEN`, 사용자 인증은 auth가 RS256으로 서명한 JWT를 각 서비스가 공개키로 검증합니다. 개인키(`JWT_PRIVATE_KEY`)는 auth에만 둡니다.

### 연동

- API URL·요청/응답·오류 코드·인증 방식은 [api/](../api/), DB 구조와 소유는 [db/](../db/) ERD v1.1이 기준입니다. 계약을 바꾸려면 먼저 ureka-docs에 PR을 올립니다(승인 1명 이상, 영향받는 서비스·과정 담당자 리뷰).
- DB 테이블은 소유 서비스의 Flyway가 만듭니다. 공용 DB 구조를 임의로 바꾸지 않습니다.
- 프론트 mock·Storybook 응답은 최종 API 계약이 아닙니다.

### 이미지 게시 (CI → ECR)

2026-11-08부터 auth·chat·content·ops·recommend·frontend·ingest 7개 저장소가 같은 방식으로 이미지를 게시합니다.

| 이벤트 | CI가 하는 일 |
|---|---|
| PR · 수동 실행 | 테스트·검사 job + Docker 이미지 빌드 job(**push 안 함**) |
| main push (PR 병합) | 테스트·검사 통과 후 `publish` job이 이미지를 빌드해 ECR에 게시 |

- **인증은 GitHub OIDC 단기 자격만** 씁니다. 장기 Access Key를 저장소 Secrets에 두지 않습니다. `id-token: write` 권한은 `publish` job에만 있고, AWS 게시 Role은 그 저장소의 `main` ref에서만 받을 수 있으며 해당 서비스 ECR 저장소에 push하는 권한만 있습니다.
- 게시 설정은 저장소 Actions **Variables**(`AWS_REGION`, `ECR_REPOSITORY_URL`, `AWS_ECR_PUBLISH_ROLE_ARN`)에 있습니다. 비밀값이 아니지만 계정 정보가 들어 있으니 문서·PR·이슈에 값을 옮겨 적지 않습니다. 값이 없으면 게시 job은 건너뛰지 않고 실패합니다.
- 이미지 태그는 **`sha-<전체 커밋 SHA>`** 입니다. ECR 저장소는 태그 변경 불가라 같은 태그를 덮어쓸 수 없습니다. `latest`는 쓰지 않습니다.
- **배포 기준은 태그가 아니라 digest**입니다. 게시 job은 ECR에 실제 저장된 digest를 조회해 실행 화면의 Step Summary와 `image-ref` artifact(`image-ref.json`: 저장소·태그·digest·커밋·실행 주소, 90일 보관)에 남깁니다. GitOps에서 digest를 바꿀 때는 그 digest가 해당 커밋의 CI 실행에서 나온 것인지 확인합니다.
- **이미지 스캔(Trivy, C6)**: `image` job이 빌드한 이미지를 Trivy로 스캔하고, 고친 버전이 있는 CRITICAL 취약점이 있으면 실패합니다. `publish` job은 이 판정을 통과한 이미지만 ECR에 게시합니다. 그 밖의 등급과 고친 버전이 없는 취약점은 보고만 합니다. 예외는 저장소의 `.github/trivyignore.yaml`에 항목마다 사유와 만료일(30일 이내)을 적어 둡니다. ECR 기본 스캔 결과는 참고용이며 게시를 막지 않습니다.

### 배포

- **main 병합 ≠ prod 배포.** main 병합은 이미지 게시까지입니다. 어느 환경에 어떤 digest를 올릴지는 `ureka-gitops`의 환경별 설정으로 정합니다. `develop`·`dev`·`prod` 브랜치는 만들지 않습니다.
- dev 반영, prod 승격(dev에서 검증한 **같은 digest**), 공통 chart·정책 변경의 작성·승인·적용은 [git conventions 2절 배포 승인 표](../conventions/git%20conventions.md#devprod-배포-원칙)를 따릅니다. prod 승격 PR에는 digest, 이전 정상 릴리스(복귀 대상), dev 확인 결과를 적습니다.
- 클러스터에서 `kubectl edit` 등으로 직접 고치지 않습니다. 변경은 Git으로만 합니다. 롤백도 `ureka-gitops`에서 이전 digest로 되돌리는 PR입니다.
- **현재 상태(11/08)**: Argo CD 연결과 환경별 동기화는 구성 전입니다. dev 자동 배포는 kind(로컬)에서 먼저 증명하고 EKS는 통합 확인·시연 기간에만 켭니다([architecture](../architecture/README.md#이후-결정으로-바뀐-것)).

## 5. ureka-gitops 규칙

`ureka-gitops`는 서비스 코드가 아니라 **인프라(Terraform)와 어느 환경에 무엇을 배포할지(Helm·Argo CD)** 정하는 저장소입니다. 서비스 저장소와 같은 흐름(이슈 → 브랜치 → PR → Squash)에 아래를 더합니다.

### PUBLIC 저장소

누구나 읽을 수 있습니다. 설계 문서는 ureka-docs에 두고 여기에는 두지 않습니다.

- 계정 ID, 이메일, 실제 Role ARN·ECR 주소, state 버킷 이름은 코드·커밋·PR·이슈·로그 붙여넣기 어디에도 쓰지 않습니다. 필요하면 `<ACCOUNT_ID>`처럼 가립니다. `terraform plan` 출력에도 계정 ID가 나오니 가린 뒤 공유합니다.
- Secret scanning·Push protection이 켜져 있습니다.

### main 보호

main은 GitHub 보호 규칙이 켜져 있습니다: PR 필수, **승인 1명**, 새 커밋이 오면 승인 무효, 대화 해결 필수, force push·삭제 금지. 이 저장소의 PR은 문서만 바꿔도 승인이 필요합니다.

### 커밋 금지 파일

`.gitignore`와 CI `Security` 워크플로(`scripts/check-forbidden-files.sh`, Gitleaks)가 막습니다. 예시 파일(`*.example`)만 커밋합니다.

| 종류 | 파일 |
|---|---|
| Terraform 값 | `*.tfvars`, `*.tfvars.json` (`terraform.tfvars.example`만 허용) |
| state | `*.tfstate`, `*.tfstate.*`, `.terraform/` |
| plan | `*.tfplan`, `tfplan*`, `plan.json`, `plan.out` 등 |
| 원격 state 설정 | `backend.hcl` (`backend.hcl.example`만 허용) |
| 클러스터 접속 | `kubeconfig*`, `*.kubeconfig`, `.kube/` |
| 환경 변수 | `.env`, `.env.*` (`.env.example`만 허용) |
| 계정 ID | 12자리 숫자, 계정 ID가 든 ARN·ECR 호스트 (테스트용 예시 값만 예외) |

### Terraform 적용

- PR CI는 AWS 자격 없이 `fmt`·`validate`·`terraform test`(mock provider)만 합니다. **plan·apply는 CI에서 하지 않습니다.**
- 사람은 IAM Identity Center(SSO) 프로필로만 실행합니다. 장기 Access Key를 만들지 않습니다.
- **apply는 보안 검토와 CN 팀장 승인을 받은 뒤에만** 합니다. 순서: plan 결과(계정 ID 가림)를 PR에 공유 → 보안 검토(IAM·OIDC 변경은 필수) + CN 팀장 승인 → 승인받은 그 plan 파일로 apply → 결과 기록. 단계별 명령은 `ureka-gitops/infra/README.md`의 "실행 순서"를 따릅니다.
- AWS 콘솔에서 Terraform이 관리하는 자원을 직접 고치지 않습니다.

---

이 문서는 ureka-docs에서 관리합니다. 저장소 실행 방법이나 CI·배포 방식이 바뀌면 해당 저장소 README와 이 문서를 함께 고칩니다.
