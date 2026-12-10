# JWT·actor 계약 v1.0

상태: **초안** (PR 검토 중) · 작성 2026-11-09 · 발급 서비스: `ureka-auth`

토큰을 받는 서비스가 **auth 코드를 열지 않고** 검사하고 해석할 수 있도록 정한다. 받는 쪽은 사용자 JWT를 받는 서비스, 즉 Kotlin 서비스(auth·content·ops, ureka-common), Python 서비스 chat, 이후 도입할 수 있는 프록시다. recommend는 사용자 JWT를 받지 않는 내부 서비스로 `X-Internal-Token`으로 인증하므로 이 문서의 검증 대상이 아니다([1절](#1-토큰-종류)).

이 문서는 목표 상태다. 현재 auth 구현과 다른 점은 맨 끝 [현재 구현과의 차이](#12-현재-구현과의-차이)에 적었다.

## 1. 토큰 종류

| 종류 | 대상 | 형식 | 수명 | 전달 |
|---|---|---|---|---|
| access | 회원 | JWT | 15분 | `Authorization: Bearer <토큰>` |
| guest | 비회원 | JWT | 7일. 갱신 없음 | `Authorization: Bearer <토큰>` |
| refresh | 회원 | **JWT 아님.** 무작위 문자열 | 미사용 7일, 최대 30일 | HttpOnly 쿠키 `refreshToken`, 경로 `/api/auth/v1` |

refresh는 auth만 읽는다. 다른 서비스는 refresh를 받지도 검사하지도 않는다.

**관리자 전용 토큰은 없다.** 관리자는 관리자 전용 계정으로 관리자 로그인(API-AUTH-016)을 하고, 회원과 같은 모양의 access 토큰을 받는다. 역할은 `roles` 클레임으로 싣고, 관리자 토큰에만 `username`이 더 들어간다([3절](#3-클레임), [관리자 권한](#관리자-권한)). 관리자 로그인·계정은 2026-12-10에 정했고 구현 전이다.

사용자 JWT를 받는 서비스는 auth, chat, content, ops다. **recommend는 사용자 JWT를 받지 않는다.** chat이 부르는 내부 서비스이며 기존 내부 인증(`X-Internal-Token`)을 쓴다. 내부 토큰을 없앨지는 NetworkPolicy 검증 조건을 따른다.

### 내부 호출 인증 (`X-Internal-Token`, 참고)

서비스끼리 `/internal/...`을 부를 때는 사용자 JWT가 아니라 공유 토큰을 쓴다. **이 문서가 새로 정하는 규칙이 아니라 기존 규칙의 요약이다.** 원문은 [API 명세서](ureka_API명세서_v1.0.md) 공통 규칙(인증·내부망), [기술선정문서](../architecture/기술선정문서_v1.0.md), [미결정사항](../requirements/ureka_미결정사항_v1.0.md)이다.

| 항목 | 규칙 |
|---|---|
| 적용 경로 | `/internal/**`. 사용자 JWT는 보지 않는다 |
| 헤더 | `X-Internal-Token: <토큰>` |
| 값 | 모든 서비스가 같은 값 하나를 공유한다. 환경 변수 `INTERNAL_SERVICE_TOKEN` |
| 받는 쪽 검사 | 설정된 값과 헤더 값이 같은가(상수 시간 비교). 헤더 없음, 불일치, **받는 쪽에 값이 설정되지 않음** → 401 `AUTH_UNAUTHORIZED` |
| 보내는 쪽 | auth → chat·content·ops (탈퇴 정리 INT-USER-001), chat → recommend (INT-REC-*), chat → content (INT-CONTENT-002·003) |
| 외부 노출 | `/internal`은 Ingress로 열지 않는다. 외부 경로는 `/api/{서비스}/v1/...`만 |
| 최종 기준 | 서비스 간 HTTP의 최종 기준은 ClusterIP와 NetworkPolicy다. EKS 차단 테스트 전까지 토큰을 함께 검사하고, 확인 후 코드에서 제거한다 |

공유 토큰 하나라서 받는 쪽은 "우리 서비스 중 하나"까지만 알고 **어느 서비스인지는 모른다.** 그래서 "INT-USER-001은 auth만 부를 수 있다" 같은 호출자별 제한은 이 방식으로 걸 수 없다.

## 2. 형식과 서명

- 서명 알고리즘은 **RS256만** 허용한다. 헤더의 `alg`가 RS256이 아니면 거부한다(`none`, `HS256` 포함).
- auth가 개인키로 서명하고, 받는 쪽은 공개키로 확인한다. 개인키는 auth 밖으로 나가지 않는다.
- 헤더: `{"alg": "RS256"}`. JWKS를 도입하면 키 식별자 `kid`를 더한다([6절](#6-공개키-배포)).

## 3. 클레임

| 클레임 | 뜻 | 타입 | 회원(access) | 비회원(guest) | 받는 쪽 처리 |
|---|---|---|---|---|---|
| `iss` | 발급자 | string | `"ureka-auth"` | `"ureka-auth"` | 다르면 401 `AUTH_UNAUTHORIZED` |
| `sub` | 누구에 대한 토큰인가 | UUID string | `user_id` (`auth.accounts.user_id`) | `actor_id` | content가 회원 `user_id`로 쓴다 |
| `actor_id` | 회원·비회원 공통 소유자 ID | UUID string | `actor_id` (`auth.actors.actor_id`) | `actor_id` (`sub`와 같은 값) | chat이 쓴다 |
| `typ` | 토큰 종류 | string | `"access"` | `"guest"` | 둘 다 아니면 401. 회원 전용 기능은 `"access"`만 |
| `fid` | 로그인 계열 ID. 로그인 한 번에 하나, 재발급해도 유지 | UUID string | 있음 | 없음 | auth만 Redis `auth:family:{fid}`로 계열을 확인한다([4절](#4-받는-쪽-검증-순서) 6번). 다른 서비스는 확인하지 않는다 |
| `roles` | 회원의 역할 목록 | string 배열 | `auth.user_roles`의 값. `"USER"`, `"ADMIN"`, `"SUPER_ADMIN"` | 없음 | 관리자 API를 받는 서비스(ops)가 `"ADMIN"` 포함 여부를 본다([관리자 권한](#관리자-권한)). `"SUPER_ADMIN"`은 auth만 본다. 다른 서비스는 보지 않는다 |
| `username` | 관리자 아이디 | string | 관리자 계정의 토큰에만 있다. 회원 토큰에는 없다 | 없음 | ops가 변경 이력·알림 확인의 "누가"로 저장한다. 다른 서비스는 보지 않는다 |
| `iat` | 발급 시각 | number (초) | 발급 시각 | 발급 시각 | 참고용 |
| `exp` | 만료 시각 | number (초) | `iat` + 15분 | `iat` + 7일 | 지났으면 401 `AUTH_TOKEN_EXPIRED` |

모든 클레임은 auth가 발급할 때 채운다. 받는 쪽은 읽기만 한다. 필수 여부: `fid`·`roles`는 회원만, `username`은 관리자 계정만, 나머지는 회원·비회원 모두 필수.

**`aud`(audience)는 발급하지 않고, 받는 쪽도 요구하지 않는다.** 모든 서비스가 같은 발급자(`ureka-auth`)의 공통 access 토큰을 받는 구조라서 토큰을 서비스별로 나누지 않는다. 받는 쪽은 서명·발급자·만료·종류와 기능별 권한만 검사한다.

- `iss`, `sub`, `iat`, `exp`는 JWT 표준(RFC 7519) 클레임이다.
- `actor_id`, `typ`, `fid`, `roles`는 이 프로젝트가 정한 클레임이다. 페이로드의 `typ`는 JWT 헤더의 `typ`와 다른 값이다.
- **회원의 `actor_id`와 `user_id`는 다른 값이다.** ERD v1.1이 `auth.actors`에 `UNIQUE(user_id)`를 두어 계정 ID와 주체 ID를 분리했다.

**회원 예시**

```json
{
  "iss": "ureka-auth",
  "sub": "8f14e45f-0000-7000-8000-000000000001",
  "actor_id": "c7b1e290-0000-7000-8000-000000000002",
  "typ": "access",
  "fid": "a3c2b1d0-0000-7000-8000-000000000003",
  "roles": ["USER"],
  "iat": 1762650000,
  "exp": 1762650900
}
```

**관리자 예시**

```json
{
  "iss": "ureka-auth",
  "sub": "8f14e45f-0000-7000-8000-000000000011",
  "actor_id": "c7b1e290-0000-7000-8000-000000000012",
  "typ": "access",
  "fid": "a3c2b1d0-0000-7000-8000-000000000013",
  "roles": ["ADMIN"],
  "username": "opsadmin01",
  "iat": 1762650000,
  "exp": 1762650900
}
```

- 관리자 계정의 `roles`는 `["ADMIN"]`, 슈퍼관리자는 `["ADMIN", "SUPER_ADMIN"]`이다. `"USER"`는 없다.
- 나머지 클레임은 회원과 같다. `actor_id`도 있다. 관리자 계정을 만들 때 `auth.actors`에 한 줄을 같이 만든다. 받는 쪽의 검증 순서를 바꾸지 않기 위해서다.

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
로그아웃         Redis의 auth:family:019a6b3c-... 삭제
                 → auth:       ①②③ 즉시 거부
                 → auth 외:    복사된 ①②③은 각자 만료(발급 후 15분)까지 통과
```

- auth는 로그인할 때 Redis에 `auth:family:{fid}` 키를 만든다. 키가 있으면 그 로그인이 살아 있다는 뜻이다.
- 이 키는 auth 전용이다. auth만 확인하며, 다른 서비스에서는 `fid`가 계열 확인에 쓰이지 않는다([로그아웃 후 access 토큰](#로그아웃-후-access-토큰)).
- 로그아웃하거나 refresh 재사용(탈취 의심)이 감지되면 auth가 키를 지운다. 탈퇴하면 그 회원의 모든 계열을 지운다.
- 기기마다 따로 로그인하면 `fid`가 따로 생긴다. 한 기기에서 로그아웃해도 다른 기기는 유지된다.
- 비회원 토큰에는 `fid`가 없다. 로그인이 없어서다.

### 어느 서비스가 무엇을 쓰나

| 서비스 | 쓰는 클레임 | 쓰는 곳 |
|---|---|---|
| content | `sub` (회원만) | `catalog.recent_searches.user_id` |
| chat | `actor_id` | `chat.conversations.actor_id`, `chat.daily_message_usage.actor_id`, `chat.idempotency_keys.actor_id` 등 |
| ops | `roles`, `sub`, `username` | `roles`로 관리자 여부를 확인하고, `sub`(user_id)를 `ops.idempotency_keys.admin_user_id`, `ops.incident_timeline.author_user_id`, `ops.alerts.reviewer_user_id`에 쓴다. `username`은 `ops.incident_timeline.author_ref`, `ops.alerts.reviewer_ref`에 쓴다. `username`이 없는 토큰이면 `sub`를 대신 쓴다 |

## 4. 받는 쪽 검증 순서

1~5는 사용자 JWT를 받는 모든 서비스가 한다. 6은 auth만 한다.

1. **서명**: `alg`가 RS256이고 공개키로 서명이 맞는가 → 아니면 401 `AUTH_UNAUTHORIZED`
2. **발급자**: `iss == "ureka-auth"` → 아니면 401 `AUTH_UNAUTHORIZED`
3. **만료**: 현재 시각 < `exp` → 아니면 401 `AUTH_TOKEN_EXPIRED`
4. **종류**: `typ`가 `"access"` 또는 `"guest"` → 아니면 401 `AUTH_UNAUTHORIZED`
5. **기능별 권한**
   - 회원 전용 기능: `typ == "access"` → 유효한 guest 토큰이면 403 `AUTH_FORBIDDEN`
   - 관리자 전용 기능: `typ == "access"`이고 `roles`에 `"ADMIN"`이 있는가 → 아니면 403 `AUTH_FORBIDDEN`([관리자 권한](#관리자-권한))
6. **회원 계열 확인 (auth만)**: `typ == "access"`이면 auth Redis에 `auth:family:{fid}` 키가 있는가 → 없으면 401 `AUTH_UNAUTHORIZED`. Redis를 확인할 수 없으면 503 `COMMON_SERVICE_UNAVAILABLE`

`iss`·`sub`·`actor_id`·`typ`·`iat`·`exp` 중 하나라도 없거나 타입이 [3절](#3-클레임)과 다르면 401 `AUTH_UNAUTHORIZED`다.

5에서 401이 아니라 403인 이유: guest 토큰은 위조가 아니라 유효한 토큰이다. 누구인지는 확인됐고 권한만 없다. 401을 받으면 클라이언트가 guest 토큰을 무효로 보고 버린 뒤 새로 받는데(새 actor), 그러면 그 비회원의 데이터가 끊긴다.

### 관리자 권한

관리자 API(`/api/admin/v1/...`, [API 명세서](ureka_API명세서_v1.0.md)에서 인증이 "관리자"인 것)는 ops가 받는다.

- auth는 access 토큰을 발급·재발급할 때마다 `auth.user_roles`를 읽어 `roles`를 채운다. 역할이 없으면 빈 배열 `[]`이다.
- 받는 쪽은 `roles` 배열에 `"ADMIN"`이 있는지만 본다. `roles`가 없거나 배열이 아니면 빈 배열로 보고, 권한이 없는 쪽으로 처리한다.
- 유효한 토큰인데 `"ADMIN"`이 없으면(일반 회원, guest) 401이 아니라 403 `AUTH_FORBIDDEN`이다. 누구인지는 확인됐고 권한만 없다.
- 받는 쪽은 auth DB를 조회하지 않는다. 토큰의 `roles`만 믿는다.
- **역할을 주거나 빼도 이미 발급된 access 토큰은 바뀌지 않는다.** 변경은 다음 재발급부터 반영되므로 최대 15분 늦다. 회수된 관리자의 토큰이 만료까지 관리자 API를 통과할 수 있다는 위험을 받아들인다([로그아웃 후 access 토큰](#로그아웃-후-access-토큰)과 같은 성격).
- 슈퍼관리자 전용 기능(관리자 계정 목록·만들기·끄기·지우기, API-AUTH-019~022)은 auth가 받는다. `roles`에 `"SUPER_ADMIN"`이 없으면 403 `AUTH_FORBIDDEN`이다. 슈퍼관리자의 `roles`에는 `"ADMIN"`도 함께 있어서 ops는 지금처럼 `"ADMIN"`만 보면 된다.
- 관리자 계정을 끄면(API-AUTH-021) 그 계정의 리프레시 토큰을 모두 없앤다. 이미 발급된 access 토큰은 만료(최대 15분)까지 통과할 수 있다.
- 관리자 계정은 슈퍼관리자가 만든다([API 명세서](ureka_API명세서_v1.0.md) "관리자 화면" 절). 첫 슈퍼관리자는 DB에 직접 넣는다. `/api/admin`의 IP 제한은 이 문서 범위가 아니다([미결정사항](../requirements/ureka_미결정사항_v1.0.md)).

### 로그아웃 후 access 토큰

auth 외 서비스는 6을 하지 않는다. auth의 Redis는 auth 전용 저장소이고, 다른 서비스가 직접 읽으면 서비스 간 저장소 공유가 되어 NetworkPolicy·시크릿 경계가 깨진다.

그 결과:

- 정상 사용자는 로그아웃 즉시 쓸 수 없다. 클라이언트가 access 토큰을 버리고, refresh는 auth가 즉시 무효화한다.
- **로그아웃 전에 복사된 access 토큰은 만료(최대 15분)까지 auth 외 서비스를 통과할 수 있다.** 이 위험을 받아들인다.
- auth는 6을 계속 하므로 계정 정보 조회·수정·탈퇴는 로그아웃 즉시 막힌다.
- 탈퇴 정리(INT-USER-001)는 한 번만 보낸다([8절](#8-탈퇴-정리-int-user-001)). **탈퇴 전에 복사된 access 토큰으로 정리 이후 만료 전(최대 15분)에 쓴 데이터는 auth 외 서비스에 남을 수 있다.** 이 위험도 받아들인다.

노출을 줄여야 하면 [11절](#11-미결정)의 보완 경로를 따른다.

### Python 예시 (PyJWT)

```python
import jwt

claims = jwt.decode(
    token, PUBLIC_KEY_PEM,
    algorithms=["RS256"],            # 1. RS256만
    issuer="ureka-auth",             # 2. iss
    options={"require": ["iss", "sub", "actor_id", "typ", "exp", "iat"]},  # 3. exp 포함
)
if claims["typ"] not in ("access", "guest"):            # 4. 종류
    raise Unauthorized()
actor_id = claims["actor_id"]
```

## 5. 실패 응답

공통 오류 형식을 따른다.

| 상황 | HTTP | `error.code` |
|---|---|---|
| 토큰 없음, 형식·서명·발급자·종류 오류, 필수 클레임 누락 | 401 | `AUTH_UNAUTHORIZED` |
| 만료 | 401 | `AUTH_TOKEN_EXPIRED` |
| 유효한 guest 토큰으로 회원 전용 기능 접근 | 403 | `AUTH_FORBIDDEN` |
| 유효한 토큰이지만 `roles`에 `"ADMIN"` 없이 관리자 전용 기능 접근 | 403 | `AUTH_FORBIDDEN` |
| (auth만) 로그인 계열 무효 | 401 | `AUTH_UNAUTHORIZED` |
| (auth만) 로그인 계열 확인 불가 (Redis 장애) | 503 | `COMMON_SERVICE_UNAVAILABLE` |

## 6. 공개키 배포

| 단계 | 방법 |
|---|---|
| 현재 | 환경 변수 `JWT_PUBLIC_KEY` (PEM, X.509 SubjectPublicKeyInfo) |
| 다음 | auth가 `GET /.well-known/jwks.json`으로 공개키를 JWKS 형식으로 제공. 헤더에 `kid`를 더해 키 교체 중 옛 키와 새 키를 함께 제공 |

환경(dev, prod)마다 키가 다르다. 다른 환경의 토큰은 서명 검사에서 거부된다.

## 7. actor

이용 주체(actor)는 회원·비회원을 가리지 않는 소유자 ID다. chat은 대화·한도·멱등키를 이 ID로 묶는다. 신규 장르 추천과 AI 추천 채팅은 회원 토큰(`typ=access`)을 요구한다. guest actor는 비회원 기능의 소유권과 기존 데이터 정리에 사용한다. 저장 위치는 `auth.actors`(ERD v1.1).

### 생성 시점

| 언제 | 무엇 | 관련 API |
|---|---|---|
| 회원가입 | `kind='MEMBER'` actor 생성 | API-AUTH-006 |
| 비회원 토큰 발급 | `kind='GUEST'` actor 생성. 발급한 토큰 원문의 SHA-256을 `guest_token_hash`에, 만료를 `expires_at`에 저장 | API-AUTH-001 |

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
- `cleanupRequestId`는 auth 탈퇴 원장의 `auth.withdrawal_requests.request_id`다. 탈퇴 한 건에 하나이고, 세 서비스에 같은 값을 보낸다.
- auth는 탈퇴 한 건당 정리를 한 번만 요청한다. 실패하면 **같은 `cleanupRequestId`로** 재시도한다.
- 받는 쪽은 `*.subject_cleanup_receipts`에 주체당 한 행(`subject_kind`, `subject_id`)을 기록한다. 같은 `cleanupRequestId`가 다시 오면 삭제를 반복하지 않고 204를 돌려준다.
- 204는 로컬 삭제를 커밋한 뒤(기록의 `status = COMPLETED`)에만 돌려준다. auth는 대상 서비스의 204를 모두 받은 뒤 계정을 지운다.
- 정리가 끝난 뒤 복사된 access 토큰으로 들어오는 쓰기를 막는 것은 이 계약이 요구하지 않는다([4절](#로그아웃-후-access-토큰)). ERD의 정리 기록(`subject_cleanup_receipts`)으로 자기 서비스의 쓰기를 막을지는 각 서비스가 정한다.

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

- **로그아웃 후 access 즉시 차단의 보완 경로.** 지금은 하지 않는다([4절](#로그아웃-후-access-토큰)). 필요해지면 (1) access 수명을 줄이거나 (2) auth 확인 API(introspection)를 둔다. (2)를 택하면 요청·응답, 토큰 무효와 확인 서비스 장애의 구분, 적용 서비스 범위를 이 문서에 정하고, 장애 시에는 통과시키지 않고 503 `COMMON_SERVICE_UNAVAILABLE`로 처리한다. (2)는 요청마다 auth를 호출하므로 auth 장애가 받는 서비스 장애로 번진다는 점을 함께 검토한다.
- **JWKS 엔드포인트 도입 시점.**
- **비회원 토큰 발급 제한.** `/guest-tokens`는 토큰 없이 열려 있고 호출마다 `auth.actors`에 행이 생긴다. 반복 호출로 행이 쌓이지 않도록 IP 기준 발급 제한(429 `RATE_LIMITED`)을 후속으로 둔다. Ingress·WAF 쪽 제한은 CN이 검토한다.
- **비회원 만료 정리.** 만료된 GUEST actor의 데이터 정리(INT-USER-001, `subjectKind: GUEST`)를 언제·누가 보낼지. 원래 명세는 "비회원은 actor_id를 보낸다"고만 정했다. auth 탈퇴 원장(`auth.withdrawal_requests`)은 `user_id` 기준이라 비회원 정리의 `cleanupRequestId`와 재시도 상태를 둘 곳도 함께 정해야 한다.
- **비회원 데이터의 회원 이관.** 비회원이 로그인하거나 가입했을 때 비회원 actor의 데이터를 회원 actor로 옮길지는 구현 미정이다. ERD v1.1(`auth.actors`)은 "병합하지 않는다"고 적었으므로, 옮기기로 정하면 ERD도 함께 고친다.
- **Alertmanager의 내부 호출 인증.** API-OPS-005(`POST /internal/v1/alerts`)는 명세서에 `X-Internal-Token` 헤더가 없다. `/internal/**`은 모두 토큰을 검사한다는 [1절](#내부-호출-인증-x-internal-token-참고) 규칙을 따를지, 예외로 둘지.
- **JWKS 도입 전 서명 키 교체.** 지금은 키를 바꾸면 발급된 토큰이 모두 거부된다. guest 토큰(7일)은 새 actor를 받게 되어 비회원 데이터가 끊긴다. 키 유출 시 절차를 정한다.
- **만료 검사의 시계 오차 허용.** 서비스 간 시계 차이를 몇 초까지 허용할지. 정하기 전에는 허용하지 않는다(0초).

## 12. 현재 구현과의 차이

auth 반영 작업(이 문서 병합 후)으로 맞춘다.

| 항목 | 현재 | 이 계약 |
|---|---|---|
| `actor_id` 클레임 | 없음 | 회원·비회원 모두 |
| `roles` 클레임 | 없음 | 회원 토큰에 `auth.user_roles` 값을 싣는다 |
| 관리자 로그인 (API-AUTH-016) | 없음 | 관리자 전용 계정만 통과. `roles`에 `ADMIN`·`SUPER_ADMIN`, 관리자 토큰에 `username` |
| 일반 로그인의 관리자 계정 | 구분 없음 | 관리자 계정은 401 `AUTH_INVALID_CREDENTIALS` |
| 가입 시 actor | 만들지 않음 | MEMBER actor 생성 |
| 비회원 발급 시 actor | 만들지 않음 (토큰 안의 UUID만) | GUEST actor 생성, 토큰 해시 저장 |
| 탈퇴 정리 호출 | `DELETE /internal/v1/actors/{actorId}` | `PUT /internal/v1/subject-cleanups/{cleanupRequestId}` |
| 비회원이 회원 전용 기능 (auth·content) | 401 `AUTH_UNAUTHORIZED` | 403 `AUTH_FORBIDDEN` |
| content의 로그인 계열 확인 | auth Redis를 직접 읽음 (ureka-common `TokenRevocationChecker`) | 하지 않음. content의 auth Redis 연결 제거 |

chat은 chat#12에서 맞춘다(chat 담당).

| 항목 | chat#12 현재 | 이 계약 |
|---|---|---|
| `sub` | actor_id | 회원은 user_id, 비회원은 actor_id. actor_id는 `actor_id` 클레임으로 읽는다 |
| 클레임 이름 | `actorId`·`kind`·`userId` (camelCase) | `actor_id`·`typ` (3절) |
| `aud` | `ureka-chat` 필수 | 발급하지 않고 요구하지 않는다 |
| `iss` | `ureka-local` | `ureka-auth` |
| 탈퇴 정리 본문 | `Cleanup` 모델이 `extra="forbid"`라 `actorId`가 오면 400 `COMMON_INVALID_INPUT` | `actorId`를 받는다 |
