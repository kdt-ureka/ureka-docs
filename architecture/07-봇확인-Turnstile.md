# 봇 확인 (Cloudflare Turnstile): 기능과 적용 범위

## 요약

**봇 확인은 API 가드다.** 사이트 전체를 막지 않는다. 비용이 드는 입구를 봇이 공격하는 걸 막는다.

이 문서에서 **봇 가드**는 봇 확인(`requirePassed()`)이 서 있는 API 자리를 말한다. 가드가 선 API는 Cloudflare가 "사람"이라고 확인해 준 요청만 통과시킨다.

- **서버:** 봇 가드가 선 API로 요청이 오면, Cloudflare에 "이 확인 토큰 진짜야?"라고 묻고 201 / 400 / 503으로 나눈다.
- **프론트:** 그 API를 부르기 직전에 Cloudflare 위젯으로 확인 토큰을 받아 요청에 같이 싣는다. 평소에는 화면에 아무것도 안 보이고, Cloudflare가 체크를 요구할 때만 확인 창(체크박스)이 뜬다.
- **스위치:** 기본은 꺼져 있다. 꺼져 있으면 예전과 똑같이 동작한다.

### 적용 범위

| 자리 | 상태 | 왜 |
|---|---|---|
| 비회원 토큰 발급 `POST /api/auth/v1/guest-tokens` | 구현 (스위치 꺼짐으로 배포) | 비회원 토큰을 반복 발급하면 actor가 누적되고 인증 서비스에 부하가 생긴다. 장르 추천과 AI 추천 채팅은 기본적으로 회원 전용이다 ([위협 모델](04-보안-위협모델.md) T1) |
| 인증 메일 발송 `POST /api/auth/v1/email-verifications` | 구현 (스위치 꺼짐으로 배포) | 회원 가입·계정 찾기의 맨 앞 문이다. 회원 대량 생성과 메일 남용(가입 안 된 주소에도 발송)을 같이 막는다 |

### 막는 것과 못 막는 것

| 막는 것 | 못 막는 것 (다른 통제가 맡음) |
|---|---|
| 스크립트로 API를 반복 호출하는 봇 | 사람이 직접 반복하는 것 → WAF 요청 수 제한(ureka-gitops#81) |
| 다른 사이트에서 푼 확인 토큰을 가져와 쓰는 것 | 봇 가드가 없는 API. 예: 데이터 긁어 가기(크롤링) |
| | 이미 만들어진 회원 계정으로 움직이는 봇 |

## 1. 개념: Turnstile은 어떻게 사람을 가려내나

Cloudflare Turnstile은 "로봇이 아닙니다" 체크박스의 Cloudflare판이다. 대부분은 체크도 없이 브라우저 정보만 보고 판단한다.

| 순서 | 누가 | 무엇을 |
|---|---|---|
| ① | 브라우저 | 우리 페이지에 Cloudflare 위젯을 띄운다. **사이트 키**(공개 값)로 "우리 사이트 위젯"임을 알린다 |
| ② | Cloudflare | 브라우저를 보고 사람 같으면 **확인 토큰**을 준다. 봇 같으면 토큰을 안 주거나 추가 확인을 요구한다 |
| ③ | 브라우저 → auth | 확인 토큰을 요청에 실어 보낸다 |
| ④ | auth → Cloudflare | **비밀키**와 확인 토큰을 Cloudflare siteverify에 보내 "진짜야?"라고 묻는다 |
| ⑤ | Cloudflare → auth | `success`, `hostname`(어느 도메인에서 풀었나), `error-codes`를 답한다 |

**위젯만으로는 아무것도 막지 못한다.** 봇은 위젯을 건너뛰고 API를 바로 부르면 되기 때문이다. 그래서 ④ 서버 확인이 핵심이다.

Cloudflare가 auth를 먼저 부르는 일(콜백)은 없다. 항상 auth가 묻고 Cloudflare가 답한다.

```mermaid
flowchart LR
  F[화면: 봇 가드가 선 API를 부르기 직전] --> W[Cloudflare 위젯<br/>평소엔 안 보임, 체크 필요하면 확인 창]
  W -- 취소·위젯 실패 --> X[서버에 요청 안 감<br/>다시 시도 안내]
  W -- 확인 토큰 --> P[API 요청<br/>+ turnstileToken]
  P --> S[auth: requirePassed]
  S -- 스위치 꺼짐 --> OK[원래 처리 계속]
  S -- 켜짐 --> C[Cloudflare siteverify<br/>이 토큰 진짜야?]
  C --> D{decide}
  D -- 통과 + 우리 도메인 --> OK
  D -- 가짜·만료·다른 도메인 --> R[400 AUTH_BOT_CHECK_FAILED]
  D -- Cloudflare 장애·우리 키 오류 --> U[503 COMMON_SERVICE_UNAVAILABLE]
```

## 2. 토큰 두 개: 헷갈리지 않기

비회원 토큰 발급 자리에는 토큰이 두 개 나온다. 하는 일이 다르다.

| | 확인 토큰 (Turnstile) | 비회원 토큰 (우리 JWT) |
|---|---|---|
| 누가 만드나 | Cloudflare | auth |
| 어디에 담나 | 요청 본문 `{"turnstileToken": "..."}` | 응답 `accessToken` → 이후 `Authorization: Bearer` |
| 수명 | 5분, **1번만** 쓸 수 있음 | 7일 |
| 쓰고 나면 | 버린다. 저장하지 않는다 | 브라우저 세션에 저장하고 계속 쓴다 |
| 비유 | 입장할 때 한 번 보여 주는 **비밀번호** | 입장 후 계속 차는 **팔찌** |

다른 자리에 붙여도 확인 토큰은 똑같다. 그 API가 원래 주던 응답이 팔찌 자리에 온다.

```mermaid
sequenceDiagram
  participant B as 브라우저
  participant CF as Cloudflare
  participant A as auth
  B->>CF: 위젯 (사이트 키)
  CF-->>B: 확인 토큰 (5분, 1회용)
  B->>A: POST /guest-tokens { turnstileToken }
  A->>CF: siteverify (비밀키 + 확인 토큰)
  CF-->>A: success, hostname, error-codes
  Note over A: 확인 토큰은 여기서 끝. 저장 안 함
  A-->>B: 201 { accessToken } (비회원 토큰)
  B->>A: 이후 요청은 Authorization: Bearer 비회원 토큰
```

### 공격자가 바꿀 수 있는 것과 없는 것

| 공격자가 할 수 있는 것 | 결과 |
|---|---|
| 확인 토큰 없이 보냄 | 400. Cloudflare에 묻지도 않음 |
| 확인 토큰을 지어내거나 고침 | Cloudflare가 "모르는 토큰" → 400 |
| 한 번 쓴 확인 토큰을 다시 보냄 | Cloudflare가 "이미 씀" → 400 |
| 자기 사이트에서 푼 확인 토큰을 가져옴 | `hostname`이 우리 도메인이 아님 → 400 |
| Cloudflare 답을 바꿔치기 | 불가능. 답은 auth와 Cloudflare 사이에서만 오가고 브라우저를 거치지 않는다 |

비밀키는 auth만 안다. 그래서 진짜 확인 토큰인지 판단하는 건 브라우저가 아니라 auth다.

## 3. 에러 처리

어느 자리에 붙이든 판단은 같다.

### 3-1. 서버가 판단하는 순서 (`TurnstileVerifier`)

```
requirePassed(확인 토큰)
 ├─ 스위치 꺼짐 → 그냥 통과 (원래 처리 계속)
 ├─ 토큰 없음 또는 2048자 초과 → 400 (Cloudflare에 안 물음)
 └─ siteverify(토큰) → decide(답)
      ├─ 답을 못 받음 (3초 초과·끊김·500·읽을 수 없는 응답) → 503
      ├─ 답이 이상함 → 503
      │    · success=true인데 hostname이 없음
      │    · success=false인데 error-codes도 없음 (예: 빈 응답 `{}`)
      ├─ success + hostname이 허용 목록 안 → 통과
      ├─ error-codes가 우리 잘못 (비밀키 없음·틀림, Cloudflare internal-error) → 503
      └─ 나머지 (가짜·만료·재사용·다른 도메인이 적힌 정상 응답) → 400
```

### 3-2. 상황별 정리

| 상황 | 서버 응답 | 프론트 동작 |
|---|---|---|
| 통과 + 우리 도메인 | 원래 응답 (비회원 발급은 201) | 계속 |
| 토큰 없음 / 2048자 초과 | 400 `AUTH_BOT_CHECK_FAILED` | 프론트는 항상 실어 보내므로 봇만 해당 |
| 가짜·만료·재사용 | 400 `AUTH_BOT_CHECK_FAILED` | 새 확인 토큰으로 **1번만** 다시 → 또 실패면 "다시 시도" 안내 |
| 다른 도메인에서 푼 토큰 (hostname에 다른 도메인이 적힌 정상 응답) | 400 `AUTH_BOT_CHECK_FAILED` | 위와 같음 |
| Cloudflare 무응답(3초)·500·끊김·읽을 수 없는 응답 | 503 `COMMON_SERVICE_UNAVAILABLE` | "다시 시도" 안내, 자동 재시도 안 함 |
| Cloudflare 답이 이상함 (`{}`, success인데 hostname 없음) | 503 `COMMON_SERVICE_UNAVAILABLE` | 위와 같음. 사용자 잘못이 아니므로 400으로 탓하지 않는다 |
| 우리 비밀키 오류 / Cloudflare internal-error | 503 `COMMON_SERVICE_UNAVAILABLE` | 위와 같음 |
| 사용자가 확인 창 취소 | 요청 안 감 | "다시 시도" 안내 |
| 위젯 로딩 실패 (광고 차단 등) | 요청 안 감 | "다시 시도" 안내 |
| 서버 스위치 꺼짐 (`TURNSTILE_ENABLED=false`) | 원래 응답. 확인만 생략 | 사이트 키가 있으면 위젯은 그대로 돌고 토큰도 보낸다. 서버가 무시한다 |
| 프론트에 사이트 키 없음 | (토큰 없이 옴) | 위젯 안 띄움 |

비회원 토큰 발급 자리에서는 **이미 비회원 토큰이 있으면** 확인 없이 그대로 돌려준다(200).

### 3-3. 정한 것

| 질문 | 결정 | 이유 |
|---|---|---|
| Cloudflare가 죽으면? | **막는다** (fail-closed, 503) | 확인 못 한 요청을 통과시키면 그 시간 동안 봇이 마음대로 들어온다 |
| hostname은 누가 보나? | **우리가** 허용 목록과 비교 | Cloudflare는 어느 도메인에서 풀었는지 알려만 준다 |
| 우리 키가 틀리면? | 503 | 사용자 잘못이 아니므로 "확인 실패(400)"로 탓하지 않는다 |
| Cloudflare 답이 이상하면? | 503 | 빈 응답이나 hostname 없는 성공은 사용자가 고칠 수 없다. 다른 도메인이 **적혀 온** 경우만 400 |
| 400이면 프론트는? | 1번만 다시 | 확인 토큰은 5분짜리라 정상 사용자도 가끔 만료된다. 무한 반복은 막는다 |
| 503이면 프론트는? | 자동 재시도 안 함 | Cloudflare 장애 중에 요청을 늘리지 않는다 |
| 확인 창은 언제 뜨나? | Cloudflare가 체크를 요구할 때만 | 대부분의 사용자는 아무것도 보지 않고 지나간다. 수상할 때만 체크박스를 본다 |

## 4. 스위치

| 어디 | 이름 | 기본값 | 뜻 |
|---|---|---|---|
| auth | `TURNSTILE_ENABLED` | `false` | 켜기/끄기 |
| auth | `TURNSTILE_SECRET_KEY` | 빈 값 | 비밀키. 운영 값은 Secrets Manager에서 주입 |
| auth | `TURNSTILE_ALLOWED_HOSTNAMES` | `ureka.magonjal.com` | 이 도메인에서 푼 토큰만 받는다 |
| frontend (빌드 때) | `VITE_TURNSTILE_SITE_KEY` | 빈 값 | 사이트 키(공개 값). 비우면 확인 창을 안 띄운다 |

- 스위치는 하나다. 문을 여러 자리에 세워도 같이 켜지고 같이 꺼진다.
- **스위치는 기능을 켠 뒤에도 계속 둔다.** 배포를 위한 임시 스위치가 아니라 비상 스위치다.
  - 켠 직후 우리 설정 실수로 전부 막힐 때, 코드 배포 없이 환경 변수 하나로 끈다.
  - 운영 중 Cloudflare 장애일 때는 바로 끄지 않는다. 언제 끄는지는 [8. 잘못되면](#8-잘못되면)을 따른다.
  - 로컬·CI·다른 팀원 환경에는 Cloudflare 키가 없다. 꺼진 기본값 덕분에 그대로 돌아간다.
- 켰는데 비밀키나 허용 도메인이 비어 있으면 auth가 **시작하지 않는다.** 실수를 배포 때 바로 알아채려는 것이다.
- 프론트 값은 **빌드할 때** 들어간다. CI 이미지 빌드 인자에 운영 사이트 키를 넣어 두었다.
- 비밀키는 코드·Git·로그에 남기지 않는다. 로그에는 오류 종류(클래스 이름)만 남긴다.

### Cloudflare 시험용 키 (공개 값, 비밀 아님)

| 종류 | 값 | 결과 |
|---|---|---|
| 비밀키 | `1x0000000000000000000000000000000AA` | 항상 통과. 토큰은 아무거나, hostname은 `example.com` |
| 비밀키 | `2x0000000000000000000000000000000AA` | 항상 실패 |
| 비밀키 | `3x0000000000000000000000000000000AA` | 이미 쓴 토큰 |
| 사이트 키 | `1x00000000000000000000AA` | 위젯 항상 통과 |
| 더미 토큰 | `XXXX.DUMMY.TOKEN.XXXX` | 시험용 비밀키와 같이 쓴다 |

운영에 시험용 비밀키가 잘못 들어가도 hostname이 `example.com`이라 허용 목록에 걸려 400이 난다.

## 5. 코드 구조

### 5-1. 어디서나 쓰는 부분 (자리와 상관없음)

| 층 | 파일 | 하는 일 |
|---|---|---|
| auth | `token/TurnstileVerifier.kt` `requirePassed()` | 봇 가드 본체. 꺼짐이면 통과, 토큰 없음·너무 길면 400, 아니면 Cloudflare에 묻고 `decide()` |
| auth | `siteverify()` | Cloudflare 호출. 실패하면 `null` |
| auth | `decide()` | **정책 4줄.** null → 503, 통과+도메인 → 통과, 우리 잘못 → 503, 나머지 → 400 |
| auth | `config/AuthProperties.kt`, `application.yml` | `turnstile` 설정 묶음과 환경 변수 연결 |
| auth | `common/ErrorCode.kt` | `AUTH_BOT_CHECK_FAILED(400)` |
| 프론트 기능 | `app/api/botCheck.ts` `requestBotCheckToken()` | 위젯을 돌려 확인 토큰을 돌려준다. 사이트 키가 없으면 `null` |
| 프론트 기능 | `app/api/botCheck.ts` `withBotCheck()` | 확인 토큰을 받아 요청을 보내고, 400이면 새 토큰으로 1번만 다시. 새 자리는 이걸로 감싸면 된다 |
| 프론트 기능 | `app/api/ApiError.ts`, `queryClient.ts` | 봇 확인 오류는 "다시 시도" 종류. 화면 자동 재시도에서 뺀다 |
| 프론트 연결 | `app/BotCheckHost.tsx` | Cloudflare 스크립트 로드. 위젯을 보이지 않게(`interaction-only`) 먼저 돌리고, 체크가 필요하다는 신호(`before-interactive-callback`)가 오면 확인 창 안에서 다시 돌린다 |
| 프론트 모양 | `components/organisms/BotCheckDialog/` | 체크가 필요할 때만 뜨는 확인 창 모양. 판단은 하지 않는다. Storybook에 있음 |

### 5-2. 자리마다 붙이는 부분

| 자리 | auth | 프론트 |
|---|---|---|
| 비회원 토큰 발급 | `TokenController.guest()`에서 기존 토큰이 없을 때만 `requirePassed()` 한 줄 | `session.ts` `ensureGuestToken()`이 `requestBotCheckToken()`을 부르고, 400이면 1번만 다시 |
| 인증 메일 발송 | `EmailVerificationController.issue()`에서 메일을 보내기 전에 `requirePassed()` 한 줄 | `features/auth/api.ts` `sendEmailCode()`를 `withBotCheck()`로 감쌈 (가입·계정 찾기 둘 다) |

새 자리에 붙일 때 바꾸는 건 **이 표에 한 줄 추가**다. 판단 로직과 확인 창은 다시 만들지 않는다.

1. ureka-docs: 그 API의 요청 본문에 `turnstileToken`, 400 `AUTH_BOT_CHECK_FAILED` 줄 추가 (계약 변경이라 먼저)
2. auth: 그 컨트롤러에서 원래 처리 전에 `requirePassed()` 한 줄 + 테스트
3. frontend: 그 API 호출을 `withBotCheck()`로 감싸기 + 테스트

## 6. 확인 방법

테스트 DB·Redis가 필요하다: ureka-auth에서 `scripts/test-env.sh start`

| 단계 | 명령 | 무엇을 보나 | 기대 |
|---|---|---|---|
| ① 컴파일 | `./gradlew compileKotlin` | 코드가 번역되나 | `BUILD SUCCESSFUL` |
| ② 봇 확인 테스트 | `./gradlew test --tests '*GuestTurnstileApiTest' --rerun` | 가짜 Cloudflare(WireMock) 답마다 201/400/503이 맞나, 메일 발송 가드 | 21개 통과 |
| ③ 전체 테스트 | `./gradlew test --rerun` | 예전 기능이 안 깨졌나 | 전부 통과 (PR CI에서도 돈다) |
| ④ 진짜 Cloudflare | `TURNSTILE_LIVE_TEST=true ./gradlew test --tests '*TurnstileLiveTest' --rerun` | 진짜 Cloudflare 답을 제대로 읽나 (시험용 키) | 4개 통과 |
| ⑤ 프론트 | `pnpm vitest run src/test/bot-check.test.tsx` | 서버에 몇 번, 무엇을 보내나, 확인 창이 언제 뜨나 | 16개 통과 |

- `--rerun`: 코드가 안 바뀌면 Gradle이 지난 결과를 다시 쓴다. 진짜로 다시 돌리려면 붙인다.
- 결과 화면: `build/reports/tests/test/index.html`. 마지막에 돌린 테스트만 보인다(매번 덮어씀).
- ④는 인터넷이 필요해서 환경 변수가 없으면 건너뛴다. CI에서는 돌지 않는다.

### 6-1. 테스트가 확인하는 것

**auth `GuestTurnstileApiTest`** — 가짜 Cloudflare 답을 골라 넣고, 실제 서버에 `POST /guest-tokens`와 `POST /email-verifications`를 보낸다. 판단(`decide()`)은 비회원 발급으로 모두 시험하고, 메일 발송은 가드가 메일보다 먼저 서는지만 본다.

| 가짜 Cloudflare 답 | 기대 |
|---|---|
| success + 우리 도메인 | 201, 비회원 1명 생김 |
| (이미 비회원 토큰 있음) | 200, Cloudflare 호출 0 |
| (토큰 없음 / 2048자 초과) | 400, Cloudflare 호출 0 |
| invalid-input-response / timeout-or-duplicate / success + localhost | 400, 비회원 0명 |
| invalid-input-secret / internal-error / HTTP 500 / 2초 지연 / 연결 끊김 / HTML | 503, 비회원 0명 |
| 빈 응답 `{}` / success인데 hostname 없음 / success인데 hostname 빈 값 | 503, 비회원 0명 |
| (위 실패들) | 로그에 확인 토큰·비밀키 없음 |
| 메일: 통과 + 우리 도메인 | 202, 메일 1통 |
| 메일: 토큰 없음 / Cloudflare 실패 | 400, 메일 0통 |
| 메일: Cloudflare 500 | 503, 메일 0통 |

**auth `TurnstileLiveTest`** — 진짜 Cloudflare에 시험용 비밀키로 묻는다. 자리와 상관없이 `requirePassed()`만 부른다.

| 비밀키 | 허용 도메인 | 기대 |
|---|---|---|
| `1x` 항상 통과 | example.com | 통과 |
| `2x` 항상 실패 | example.com | 400 |
| `3x` 이미 씀 | example.com | 400 |
| `1x` 항상 통과 | ureka.magonjal.com | 400 (도메인 다름) |

**frontend `bot-check.test.tsx`** — 가짜 서버 답 + 가짜 위젯 결과를 넣고, 서버에 보낸 요청을 센다.

| 상황 | 기대 |
|---|---|
| 사이트 키 없음 | 확인 창 없이, 본문 없이 1번 |
| 사이트 키 있음 | 확인 토큰을 본문에 실어 1번 |
| 400 → 201 | 새 확인 토큰으로 딱 1번 더 |
| 400 → 400 | 2번에서 멈추고 "다시 시도" 오류 |
| 503 | 다시 안 보냄 |
| 위젯 오류 / 취소 | 서버에 0번 |
| 봇 확인 오류 | 화면 자동 재시도 안 함 |
| 위젯이 바로 통과 | 확인 창 없이 발급 |
| 위젯이 체크를 요구 | 그때 확인 창이 뜨고, 체크한 토큰으로 발급 |
| 메일 발송: 키 없음 / 키 있음 | 이메일만 / 이메일 + 확인 토큰 |
| 메일 발송: 400 → 400 | 새 토큰으로 1번만 더, 그다음 오류 |
| 메일 발송: 창 취소 | 메일 요청 0번 |
| 코드 검사 | `guest-tokens`를 부르는 곳은 `session.ts` 하나 |

다른 자리에 붙이면 같은 표를 그 API 기준으로 하나 더 만든다.

### 6-2. 아직 안 한 확인

| 확인 | 언제 |
|---|---|
| Scalar(`/scalar`)로 직접 요청 보내 보기 | 다음에 |
| ureka-local Docker로 띄워 브라우저 확인 | 다음에 |
| kind | main 병합 뒤 (CI 이미지가 있어야 함) |
| 봇 확인 전용 Playwright 시나리오 | 필요하면 추가 |

## 7. 배포 순서와 부탁할 것

1. **ureka-docs** 병합 (이 문서 + API 명세서 + 위협 모델)
2. **ureka-auth** 병합. 스위치 꺼진 채로 배포 → 예전과 같은지 확인
3. **ureka-frontend** 병합. 사이트 키가 들어간 이미지 배포 → 대부분 확인 창 없이 지나가고, 서버가 꺼져 있으니 그냥 발급됨
4. 운영 Secret·환경 변수 넣고 **`TURNSTILE_ENABLED=true`**
5. 비회원 발급 API에서 201, 가입 화면에서 인증 메일 202, Turnstile 확인 토큰 없이 해당 API를 호출하면 400인지 확인한다. 비회원의 추천 진입은 로그인 안내로 연결되는지도 확인한다.

### 부탁할 것

| 누구 | 부탁할 것 |
|---|---|
| 송준혁 | 운영 auth에 `TURNSTILE_SECRET_KEY`(Secret), `TURNSTILE_ALLOWED_HOSTNAMES`, `TURNSTILE_ENABLED` 주입. 4번 시점 맞추기 |
| 지혜 | 프론트 PR 리뷰 (`ensureGuestToken`, 인증 메일, 확인 창) |
| PD팀 | 새 확인 창(BotCheckDialog) 공유. 피그마 반영, 사용성 테스트 참고 |

## 8. 잘못되면

끄면 비회원 발급과 인증 메일 발송이 **확인 없이 열린다.** 그래서 언제 끄는지를 두 경우로 나눈다.

### 8-1. 켠 직후: 우리 설정 실수

사이트 키, 허용 도메인, 비밀키 중 하나가 틀린 경우다. 켜자마자 전부 막힌다.

| 증상 | 먼저 볼 곳 | 할 일 |
|---|---|---|
| 봇 가드가 선 API가 전부 400 | 프론트 이미지에 사이트 키가 들어갔나. 허용 도메인이 실제 도메인과 같나 | 끄고(`TURNSTILE_ENABLED=false`) 고친 뒤 다시 켜기 |
| 봇 가드가 선 API가 전부 503 | auth 로그의 siteverify 오류 종류. 비밀키가 맞나 | 끄고 고친 뒤 다시 켜기 |
| auth가 안 뜸 | 켰는데 비밀키·허용 도메인이 비었나 (시작 시 오류 메시지) | 값 채우거나 끄기 |

### 8-2. 운영 중: Cloudflare 장애

우리 설정은 그대로인데 Cloudflare가 답을 못 주는 경우다. 전부 503이 난다.

1. **503 차단을 유지하고** Cloudflare 복구를 기다린다. 끄지 않는다.
2. 꼭 꺼야 하면 **CN이 판단한다.**
3. 끄기 전에 공개 입구 제한 같은 **다른 막기를 먼저 건다.**
4. 끄고, 복구 후 다시 켠다.
5. 언제 끄고 켰는지, 다시 켠 뒤 확인한 결과까지 **기록한다.**

### 8-3. 화면 문제

| 증상 | 먼저 볼 곳 | 할 일 |
|---|---|---|
| 확인 창이 안 닫힘 / 안 뜸 | 브라우저 콘솔, 광고 차단, Cloudflare 스크립트 로드 | 사용자에게 "다시 시도" 안내가 나오는지 확인 |

끄면 서버는 확인 없이 처리하고, 프론트가 확인 토큰을 보내도 서버가 무시한다. 프론트를 다시 배포할 필요는 없다.

## 9. 용어

| 용어 | 뜻 |
|---|---|
| Turnstile | Cloudflare의 사람 확인 서비스 |
| 위젯 | 페이지에 뜨는 Cloudflare 확인 칸 |
| 사이트 키 | 위젯용 공개 값 |
| 비밀키 | siteverify에 쓰는 서버 전용 값 |
| 확인 토큰 | 위젯이 주는 1회용 값 (`turnstileToken`) |
| siteverify | auth가 확인 토큰을 검사하는 Cloudflare API |
| fail-closed | 확인을 못 하면 막는 방식 |
| 봇 가드 | `requirePassed()`를 부르는 자리. 봇 확인이 작동하는 API |
