# JWT·actor 계약 v1.0

상태: **초안** (PR 검토 중) · 작성 2026-11-09 · 발급 서비스: `ureka-auth`

토큰을 받는 서비스가 **auth 코드를 열지 않고** 검사하고 해석할 수 있도록 정한다. 받는 쪽은 Kotlin 서비스(ureka-common), Python 서비스(chat·recommend), 이후 도입할 수 있는 프록시까지 포함한다.

이 문서는 목표 상태다. 현재 auth 구현과 다른 점은 맨 끝 [현재 구현과의 차이](#12-현재-구현과의-차이)에 적었다.

## 1. 토큰 종류

| 종류 | 대상 | 형식 | 수명 | 전달 |
|---|---|---|---|---|
| access | 회원 | JWT | 15분 | `Authorization: Bearer <토큰>` |
| guest | 비회원 | JWT | 7일. 갱신 없음 | `Authorization: Bearer <토큰>` |
| refresh | 회원 | **JWT 아님.** 무작위 문자열 | 미사용 7일, 최대 30일 | HttpOnly 쿠키 `refreshToken`, 경로 `/api/auth/v1` |

refresh는 auth만 읽는다. 다른 서비스는 refresh를 받지도 검사하지도 않는다.

## 2. 형식과 서명

- 서명 알고리즘은 **RS256만** 허용한다. 헤더의 `alg`가 RS256이 아니면 거부한다(`none`, `HS256` 포함).
- auth가 개인키로 서명하고, 받는 쪽은 공개키로 확인한다. 개인키는 auth 밖으로 나가지 않는다.
- 헤더: `{"alg": "RS256"}`. JWKS를 도입하면 키 식별자 `kid`를 더한다([6절](#6-공개키-배포)).

## 3. 클레임

| 클레임 | 뜻 | 타입 | 회원(access) | 비회원(guest) | 받는 쪽 처리 |
|---|---|---|---|---|---|
| `iss` | 발급자 | string | `"ureka-auth"` | `"ureka-auth"` | 다르면 401 `AUTH_UNAUTHORIZED` |
| `sub` | 누구에 대한 토큰인가 | UUID string | `user_id` (`auth.accounts.user_id`) | `actor_id` | content가 회원 `user_id`로 쓴다 |
| `actor_id` | 회원·비회원 공통 소유자 ID | UUID string | `actor_id` (`auth.actors.actor_id`) | `actor_id` (`sub`와 같은 값) | chat이 쓴다. 없으면 [아래](#actor_id가-없는-토큰) |
| `typ` | 토큰 종류 | string | `"access"` | `"guest"` | 둘 다 아니면 401. 회원 전용 기능은 `"access"`만 |
| `fid` | 로그인 계열 ID. 로그인 한 번에 하나, 재발급해도 유지 | UUID string | 있음 | 없음 | Redis `auth:family:{fid}`가 없으면 401, 확인할 수 없으면 503 |
| `iat` | 발급 시각 | number (초) | 발급 시각 | 발급 시각 | 참고용 |
| `exp` | 만료 시각 | number (초) | `iat` + 15분 | `iat` + 7일 | 지났으면 401 `AUTH_TOKEN_EXPIRED` |

모든 클레임은 auth가 발급할 때 채운다. 받는 쪽은 읽기만 한다. 필수 여부: `fid`는 회원만, 나머지는 회원·비회원 모두 필수.

- `iss`, `sub`, `iat`, `exp`는 JWT 표준(RFC 7519) 클레임이다.
- `actor_id`, `typ`, `fid`는 이 프로젝트가 정한 클레임이다. 페이로드의 `typ`는 JWT 헤더의 `typ`와 다른 값이다.
- **회원의 `actor_id`와 `user_id`는 다른 값이다.** ERD v1.1이 `auth.actors`에 `UNIQUE(user_id)`를 두어 계정 ID와 주체 ID를 분리했다.

**회원 예시**

```json
{
  "iss": "ureka-auth",
  "sub": "8f14e45f-0000-7000-8000-000000000001",
  "actor_id": "c7b1e290-0000-7000-8000-000000000002",
  "typ": "access",
  "fid": "a3c2b1d0-0000-7000-8000-000000000003",
  "iat": 1762650000,
  "exp": 1762650900
}
```

**비회원 예시**

```json
{
  "iss": "ureka-auth",
  "sub": "01932b7c-0000-7000-8000-000000000004",
  "actor_id": "01932b7c-0000-7000-8000-000000000004",
  "typ": "guest",
  "iat": 1762650000,
  "exp": 1763254800
}
```

### `fid` (로그인 계열 ID)

로그인 한 번을 가리키는 UUID다. auth가 로그인·회원가입 때 새로 만들고(UUID v7), 그 로그인에서 이어지는 모든 access 토큰에 같은 값이 들어간다.

```
로그인          access ①  fid = 019a6b3c-...
15분 뒤 재발급   access ②  fid = 019a6b3c-...   (같은 값)
15분 뒤 재발급   access ③  fid = 019a6b3c-...   (같은 값)
로그아웃         Redis의 auth:family:019a6b3c-... 삭제 → ①②③ 모두 즉시 무효
```

- auth는 로그인할 때 Redis에 `auth:family:{fid}` 키를 만든다. 키가 있으면 그 로그인이 살아 있다는 뜻이다.
- 로그아웃하거나 refresh 재사용(탈취 의심)이 감지되면 auth가 키를 지운다. 탈퇴하면 그 회원의 모든 계열을 지운다.
- 기기마다 따로 로그인하면 `fid`가 따로 생긴다. 한 기기에서 로그아웃해도 다른 기기는 유지된다.
- 비회원 토큰에는 `fid`가 없다. 로그인이 없어서다.

### 어느 서비스가 무엇을 쓰나

| 서비스 | 쓰는 클레임 | 쓰는 곳 |
|---|---|---|
| content | `sub` (회원만) | `catalog.recent_searches.user_id` |
| chat | `actor_id` | `chat.conversations.actor_id`, `chat.daily_message_usage.actor_id`, `chat.idempotency_keys.actor_id` 등 |

## 4. 받는 쪽 검증 순서

1·2·3·4는 모든 서비스가 반드시 한다.

1. **서명**: `alg`가 RS256이고 공개키로 서명이 맞는가 → 아니면 401 `AUTH_UNAUTHORIZED`
2. **발급자**: `iss == "ureka-auth"` → 아니면 401 `AUTH_UNAUTHORIZED`
3. **만료**: 현재 시각 < `exp` → 아니면 401 `AUTH_TOKEN_EXPIRED`
4. **종류**: `typ`가 `"access"` 또는 `"guest"` → 아니면 401 `AUTH_UNAUTHORIZED`
5. **회원 전용 기능**: `typ == "access"` → 아니면 401 `AUTH_UNAUTHORIZED`
6. **회원 계열 확인**: `typ == "access"`이면 auth Redis에 `auth:family:{fid}` 키가 있는가 → 없으면 401 `AUTH_UNAUTHORIZED`

6은 로그아웃·탈퇴한 회원의 access 토큰을 **만료 전에 즉시** 막는다. Redis를 확인할 수 없으면 통과시키지도 401을 내지도 않고 503 `COMMON_SERVICE_UNAVAILABLE`로 응답한다(폐기 여부를 모르는 채로 판단하지 않는다). 현재 Kotlin 서비스(auth, content)가 ureka-common으로 수행한다. Python 서비스와 프록시 적용 방식은 [미결정](#11-미결정)이다.

### `actor_id`가 없는 토큰

`actor_id`는 v1.0에 새로 더한 클레임이다. 배포 직후 한동안 이 클레임이 없는 토큰이 들어온다.

- **비회원**: `sub`가 곧 actor_id다. `actor_id`가 없으면 `sub`를 쓴다.
- **회원**: `sub`(user_id)로 actor_id를 알 수 없다. actor_id가 필요한 서비스는 401 `AUTH_UNAUTHORIZED`로 거부한다. 클라이언트는 refresh로 새 토큰을 받으며, 새 토큰에는 `actor_id`가 있다. actor_id가 필요 없는 서비스(content 등)는 거부하지 않는다.

### Python 예시 (PyJWT)

```python
import jwt

claims = jwt.decode(
    token, PUBLIC_KEY_PEM,
    algorithms=["RS256"],            # 1. RS256만
    issuer="ureka-auth",             # 2. iss
    options={"require": ["iss", "sub", "exp", "iat"]},  # 3. exp 포함
)
if claims.get("typ") not in ("access", "guest"):        # 4. 종류
    raise Unauthorized()
actor_id = claims.get("actor_id") or (claims["sub"] if claims["typ"] == "guest" else None)
if actor_id is None:
    raise Unauthorized()   # actor_id 없는 회원 토큰
```

## 5. 실패 응답

공통 오류 형식을 따른다.

| 상황 | HTTP | `error.code` |
|---|---|---|
| 토큰 없음, 형식·서명·발급자·종류 오류, 계열 무효 | 401 | `AUTH_UNAUTHORIZED` |
| 만료 | 401 | `AUTH_TOKEN_EXPIRED` |
| 회원 계열 확인 불가 (Redis 장애) | 503 | `COMMON_SERVICE_UNAVAILABLE` |

## 6. 공개키 배포

| 단계 | 방법 |
|---|---|
| 현재 | 환경 변수 `JWT_PUBLIC_KEY` (PEM, X.509 SubjectPublicKeyInfo) |
| 다음 | auth가 `GET /.well-known/jwks.json`으로 공개키를 JWKS 형식으로 제공. 헤더에 `kid`를 더해 키 교체 중 옛 키와 새 키를 함께 제공 |

환경(dev, prod)마다 키가 다르다. 다른 환경의 토큰은 서명 검사에서 거부된다.

## 7. actor

이용 주체(actor)는 회원·비회원을 가리지 않는 소유자 ID다. 채팅이 대화·한도·멱등키를 이 ID로 묶으므로 비회원도 계정 없이 자기 데이터를 가질 수 있다. 저장 위치는 `auth.actors`(ERD v1.1).

### 생성 시점

| 언제 | 무엇 | 관련 API |
|---|---|---|
| 회원가입 | `kind='MEMBER'` actor 생성 | API-AUTH-006 |
| 비회원 토큰 발급 | `kind='GUEST'` actor 생성. 발급한 토큰 원문의 SHA-256을 `guest_token_hash`에, 만료를 `expires_at`에 저장 | API-AUTH-001 |
| 로그인·토큰 재발급 | 회원 actor가 없으면 생성 (v1.1 이전 계정 대비) | API-AUTH-007, API-AUTH-002 |

- 회원 actor는 계정당 하나이며 만료가 없다. 로그인할 때마다 같은 `actor_id`가 나온다.
- 비회원이 이미 받은 guest 토큰을 다시 보내면 새 actor를 만들지 않고 같은 토큰을 돌려준다.
- 토큰 원문은 저장하지 않는다.

## 8. 탈퇴 정리 (INT-USER-001)

회원 탈퇴 시, 그리고 비회원 actor가 만료될 때 auth가 chat·content·ops에 사용자 데이터 정리를 요청한다. 비회원은 계정이 없어 탈퇴하지 않는다. **비회원 만료 정리를 언제·어떤 방식으로 보낼지는 [미결정](#11-미결정)이다.**

```
PUT /internal/v1/subject-cleanups/{cleanupRequestId}
Content-Type: application/json
X-Request-Id: {값}
X-Internal-Token: {토큰}
```

```json
{ "subjectKind": "MEMBER", "subjectId": "<user_id>",  "actorId": "<actor_id>" }
{ "subjectKind": "GUEST",  "subjectId": "<actor_id>", "actorId": "<actor_id>" }
```

| 필드 | 뜻 |
|---|---|
| `subjectKind` | `MEMBER` 또는 `GUEST` |
| `subjectId` | 회원은 `user_id`, 비회원은 `actor_id` |
| `actorId` | 항상 `actor_id`. 회원도 보낸다 |

- user_id로 묶는 데이터(content 최근 검색어 등)는 `subjectId`를, actor_id로 묶는 데이터(chat 대화 등)는 `actorId`를 쓴다.
- 같은 `cleanupRequestId`로 다시 보내도 한 번만 처리한다. 받는 쪽은 `*.subject_cleanup_receipts`에 기록한다.
- 성공은 204. 재시도는 auth가 한다.

## 9. 토큰 없이 열리는 auth 경로

```
POST /api/auth/v1/email-verifications
POST /api/auth/v1/email-verifications/{id}/confirmation
POST /api/auth/v1/users
POST /api/auth/v1/login
POST /api/auth/v1/token/refresh
POST /api/auth/v1/logout
POST /api/auth/v1/guest-tokens
GET  /api/auth/v1/terms
GET  /api/auth/v1/terms/changes
GET  /api/auth/v1/account-availability
```

`/api/auth/v1/logout`은 만료된 access 토큰도 받는다(로그아웃 대상 계열을 찾기 위해 서명만 확인한다).

## 10. 바꿀 때 규칙

| 변경 | 영향 | 절차 |
|---|---|---|
| 클레임 추가 | 기존 받는 쪽 안 깨짐 | 이 문서 PR, 공지 |
| 클레임 이름 변경·삭제, 값 형식 변경 | 깨짐 | 이 문서 PR. 받는 쪽이 옛 형식도 **guest 수명(7일) 이상** 함께 받은 뒤 제거 |
| 서명 키 교체 | 옛 키로 서명한 토큰이 거부됨 | JWKS 도입 후 `kid`로 옛 키·새 키를 함께 제공 |

## 11. 미결정

- **회원 계열 확인(4절 6번)을 Python 서비스와 프록시에서 어떻게 할지.** 서명만 보는 방식(프록시 포함)은 Redis를 확인하지 않아서, 로그아웃 후에도 access 토큰이 만료(최대 15분)까지 통과한다. 선택지: 앱에서 Redis 확인 유지 / auth에 확인 요청 / 최대 15분 허용.
- **JWKS 엔드포인트 도입 시점.**
- **비회원 만료 정리.** 만료된 GUEST actor의 데이터 정리(INT-USER-001, `subjectKind: GUEST`)를 언제·누가 보낼지. 원래 명세는 "비회원은 actor_id를 보낸다"고만 정했다.

## 12. 현재 구현과의 차이

auth 반영 작업(이 문서 병합 후)으로 맞춘다.

| 항목 | 현재 | 이 계약 |
|---|---|---|
| `actor_id` 클레임 | 없음 | 회원·비회원 모두 |
| 가입 시 actor | 만들지 않음 | MEMBER actor 생성 |
| 비회원 발급 시 actor | 만들지 않음 (토큰 안의 UUID만) | GUEST actor 생성, 토큰 해시 저장 |
| 탈퇴 정리 호출 | `DELETE /internal/v1/actors/{actorId}` | `PUT /internal/v1/subject-cleanups/{cleanupRequestId}` |
