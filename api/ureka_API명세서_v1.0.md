# Ureka API 명세서 v1.0

> 팀 Drive의 Google Sheets를 Markdown 표로 변환했다(2026-11-06). **이제 이 저장소만 고친다**(PR, 승인 1명). Drive와 시트는 쓰지 않는다.


## readme

| 항목 | 설명 | 예시 |
|---|---|---|
| 문서 목적 | 프론트와 백엔드가 주고받는 주소, 요청, 응답을 합의한 기준 문서다. | 로그인 요청을 보내면 토큰과 사용자 정보를 받는다. |
| 기준 문서 | 기능과 정책은 ureka_요구사항정의서_v1.0, DB는 [통합 ERD v1.1](../db/erd-v1.1/00_먼저읽기.md), 입력값은 Validation기준문서_v1.0을 따른다. |  |
| 읽는 순서 | readme → 공통 규칙 → 서비스 탭 → 미결정 사항 |  |
| 서비스 탭 | auth, chat, content, admin은 외부 API이고 internal은 서비스끼리 호출하는 API다. | /api/chat/v1/personas |
| API ID | API-서비스-번호 형식이며 요구사항 ID와 다른 체계다. | API-AUTH-007 |
| 행 구조 | 상태 코드마다 한 줄을 쓴다. API 기본 정보는 첫 줄에만 쓴다. | 200, 401이 각각 한 줄 |
| 메서드 | GET 조회, POST 생성·처리, PUT 설정, PATCH 일부 수정, DELETE 삭제 |  |
| Path 파라미터 | URL 안의 값이다. | {contentId} |
| Query 파라미터 | ? 뒤에 붙는 조건이다. | ?limit=20&cursor=abc |
| 요청 헤더 | 인증, 데이터 형식, 멱등 키 같은 부가 정보다. | Authorization: Bearer {token} |
| 요청 본문 | 생성하거나 수정할 JSON 데이터다. 필드 뒤 ?는 선택값이다. | { "name?": "string" } |
| 상태 코드 | 요청 처리 결과의 큰 분류다. | 200, 401, 429 |
| 에러 코드 | 같은 상태 코드 안의 구체적인 원인이다. | AUTH_TOKEN_EXPIRED |
| 응답 헤더 | 쿠키 같은 헤더 값이다. | Set-Cookie: refreshToken=...; HttpOnly |
| 상태 값 | 초안은 검토 전, 확정은 합의 완료, 보류는 결정 대기, 예약은 후속 구현이다. |  |
| 구현 문서 | 구현 후 서비스별 Scalar 문서와 이 시트를 비교한다. | /scalar |
| 주의 | 공통 오류는 서비스 탭에 반복하지 않는다. 공통 규칙 시트의 공통 오류를 따른다. |  |

## 공통 규칙

| 구분 | 항목 | 규칙 | 예시 |  |  |
|---|---|---|---|---|---|
| 기본 | 외부 URL | /api/{서비스}/v{번호}/{자원} 형식을 쓴다. 서비스는 auth, chat, content, admin이다. | /api/chat/v1/personas |  |  |
| 기본 | 내부 URL | /internal/v1/{자원} 형식을 쓴다. 인그레스에 등록하지 않는다. | /internal/v1/recommendations |  |  |
| 기본 | 버전 | 하위 호환이 깨질 때만 올린다. | v1 → v2 |  |  |
| 기본 | 데이터 형식 | 요청과 응답 본문은 JSON(UTF-8)이다. 채팅 전송은 SSE를 쓴다. |  |  |  |
| 기본 | 시간 | ISO 8601, +09:00 | 2026-11-04T21:45:00+09:00 |  |  |
| 이름 | 경로 | 소문자 kebab-case, 복수형 자원 | /watch-clicks |  |  |
| 이름 | JSON·파라미터 | camelCase | createdAt |  |  |
| 이름 | 고정값·오류 코드 | UPPER_SNAKE, 오류 코드는 서비스_이유 | CHAT_DAILY_LIMIT_EXCEEDED |  |  |
| 인증 | 없음 | 토큰을 보지 않는다. | 로그인 |  |  |
| 인증 | 회원 | 회원 토큰이 필수다. 유효한 비회원 토큰으로 접근하면 403 `AUTH_FORBIDDEN`을 반환한다. API-CHAT-008·014에는 `CHAT_LOGIN_REQUIRED`를 적용한다. | 프로필 수정·추천 |  |  |
| 인증 | 선택 | 회원 또는 비회원 토큰이 필요하다. | 보러 가기 기록 |  |  |
| 인증 | 관리자 | 관리자 로그인(API-AUTH-016)으로 받은 토큰의 roles에 ADMIN이 있어야 한다. ([JWT_actor_계약_v1.0.md](JWT_actor_계약_v1.0.md) 4절) | 상황판 |  |  |
| 인증 | 슈퍼관리자 | 토큰의 roles에 SUPER_ADMIN이 있어야 한다. 없으면 403 `AUTH_FORBIDDEN`. 슈퍼관리자의 roles에는 ADMIN도 함께 있다. | 관리자 계정 만들기 |  |  |
| 인증 | 내부망 | 서비스 간 HTTP의 최종 기준은 ClusterIP와 NetworkPolicy다. EKS 차단 테스트 전까지 코드는 X-Internal-Token을 함께 검사한다. 추천 검색은 전용 DB 역할로 rag.search_contents_v1을 호출한다. | /internal |  |  |
| 토큰 | 액세스 토큰 | 수명 15분. Authorization 헤더로 보낸다. | Bearer {token} |  |  |
| 토큰 | 리프레시 토큰 | 유휴 7일, 절대 30일. HttpOnly, SameSite=Lax 쿠키다. |  |  |  |
| 토큰 | 비회원 토큰 | 수명 7일. 브라우저 세션 저장소에 둔다. |  |  |  |
| 응답 | 성공 | data와 meta를 준다. 204와 SSE는 제외한다. | { "data": {}, "meta": { "requestId": "req_001" } } |  |  |
| 응답 | 실패 | error와 meta를 준다. | { "error": { "code": "COMMON_NOT_FOUND", "message": "찾을 수 없습니다", "details": [] }, "meta": { "requestId": "req_001" } } |  |  |
| 응답 | null과 목록 | 값이 없으면 null, 빈 목록은 [] 로 보낸다. |  |  |  |
| 목록 | 커서 | limit 기본 20, 범위 1~100. 응답은 { items, nextCursor }다. | ?limit=20&cursor=abc |  |  |
| 운영 | 요청 추적 | X-Request-Id를 받거나 만들고 내부 호출에 전달한다. meta.requestId와 같은 값이다. |  |  |  |
| 운영 | 재시도 | 각 서비스는 자신이 호출한 외부 AI만 재시도한다. 실패 시 호출별 기본 최대3회·설정상 절대최대4회(최초·SDK 시도 포함), 성공 즉시 종료. 전체 15초 안에서 수행하며 chat은 recommend HTTP 전체를 재시도하지 않는다. |  |  |  |
| 운영 | 멱등성 | 부수 효과가 큰 요청은 Idempotency-Key를 받고 24시간 보존한다. |  |  |  |
| 운영 | CORS | dev와 prod는 같은 도메인을 쓰고 로컬은 Vite 프록시를 쓴다. 서비스별 CORS는 두지 않는다. |  |  |  |
| 공통 오류 | 상태 코드 | 에러 코드 | 상황 | 응답 본문 | 프론트 처리 |
|  | 400.0 | COMMON_INVALID_INPUT | 입력값 오류 | { "error": { "code": "COMMON_INVALID_INPUT", "message": "입력값을 확인해 주세요", "details": [{ "field": "email", "reason": "이메일 형식이 아닙니다" }] }, "meta": { "requestId": "req_001" } } | details의 입력칸 아래에 안내 |
|  | 400.0 | COMMON_INVALID_CURSOR | 잘못된 커서 | { "error": { "code": "COMMON_INVALID_CURSOR", "message": "잘못된 커서입니다", "details": [] }, "meta": { "requestId": "req_001" } } | 첫 페이지부터 다시 조회 |
|  | 401.0 | AUTH_UNAUTHORIZED | 토큰 없음 | { "error": { "code": "AUTH_UNAUTHORIZED", "message": "로그인이 필요합니다", "details": [] }, "meta": { "requestId": "req_001" } } | 로그인 화면으로 이동 |
|  | 401.0 | AUTH_TOKEN_EXPIRED | 액세스 토큰 만료 | { "error": { "code": "AUTH_TOKEN_EXPIRED", "message": "토큰이 만료되었습니다", "details": [] }, "meta": { "requestId": "req_001" } } | 재발급 후 원래 요청 재시도 |
|  | 401.0 | AUTH_REFRESH_TOKEN_EXPIRED / AUTH_REFRESH_TOKEN_INVALID | 재발급 실패 | { "error": { "code": "AUTH_REFRESH_TOKEN_INVALID", "message": "다시 로그인해 주세요", "details": [] }, "meta": { "requestId": "req_001" } } | 토큰 삭제 후 로그인 안내 |
|  | 403.0 | AUTH_FORBIDDEN | 권한 없음 | { "error": { "code": "AUTH_FORBIDDEN", "message": "권한이 없습니다", "details": [] }, "meta": { "requestId": "req_001" } } | 권한 없음 안내 |
|  | 404.0 | COMMON_NOT_FOUND | 자원 없음 또는 타인 소유 | { "error": { "code": "COMMON_NOT_FOUND", "message": "찾을 수 없습니다", "details": [] }, "meta": { "requestId": "req_001" } } | 없음 안내 |
|  | 429.0 | RATE_LIMITED | 요청 과다 | { "error": { "code": "RATE_LIMITED", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "req_001" } } | Retry-After 후 재시도 안내 |
|  | 500.0 | INTERNAL_ERROR | 서버 오류 | { "error": { "code": "INTERNAL_ERROR", "message": "일시적인 오류가 발생했습니다", "details": [] }, "meta": { "requestId": "req_001" } } | 재시도 안내 |
|  | 502/503/504 | AI_UPSTREAM_ERROR / AI_UNAVAILABLE / AI_TIMEOUT | 추천 서비스 실패, 장애, 시간 초과 | { "error": { "code": "AI_TIMEOUT", "message": "AI 응답이 지연되고 있습니다", "details": [] }, "meta": { "requestId": "req_001" } } | AI 기능 실패 안내와 재시도 |
|  | 503.0 | COMMON_SERVICE_UNAVAILABLE | 내부 의존 서비스 장애 | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "일시적으로 사용할 수 없습니다", "details": [] }, "meta": { "requestId": "req_001" } } | 재시도 안내 |
|  | 405.0 | COMMON_METHOD_NOT_ALLOWED | 지원하지 않는 메서드 | { "error": { "code": "COMMON_METHOD_NOT_ALLOWED", "message": "지원하지 않는 요청입니다.", "details": [] }, "meta": { "requestId": "req_001" } } | 요청 경로 확인 |
|  | 409.0 | COMMON_IDEMPOTENCY_CONFLICT | 같은 키에 다른 본문 | { "error": { "code": "COMMON_IDEMPOTENCY_CONFLICT", "message": "같은 요청 키에 다른 내용이 전달되었습니다.", "details": [] }, "meta": { "requestId": "req_001" } } | 새 키로 다시 요청 |
| 이름 | API와 DB 매핑 | API와 DB 이름 대응은 [통합 ERD v1.1의 API와 DB 이름 표](../db/erd-v1.1/01_ERD_최종설계.md#api와-db-이름)를 따른다. |  |  |  |
| 응답 | 오류 메시지 | 프론트는 error.code로 분기한다. message 문구는 표시용이며 공통 코드의 문구를 따른다. |  |  |  |
| 데이터 | 추천 작품 item | { content, reason, watchProviders, externalRating } 형식이다. content는 작품 요약이고 watchProviders에는 링크가 없다. | { "content": {}, "reason": "string", "watchProviders": [], "externalRating": null } |  |  |
| 데이터 | conditions, finalOverrides | genreIds, situationIds, moodIds, minRuntimeMinutes, maxRuntimeMinutes, excludeWatched를 쓴다. 키가 없으면 유지하고 빈 배열은 선택 해제다. | { "moodIds": [], "maxRuntimeMinutes": 30 } |  |  |

## auth

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-AUTH-001 | v1 | 비회원 토큰 발급 | POST | /api/auth/v1/guest-tokens | 없음 |  |  | Content-Type: application/json | { "turnstileToken": "string" } | 201.0 | 발급 성공 |  | { "data": { "accessToken": "string", "expiresAt": "string" }, "meta": { "requestId": "string" } } | AUTH-001 | SCR-HOME-001 | 초안 | 브라우저 세션 저장. turnstileToken은 봇 확인이 켜져 있을 때 필수(Cloudflare Turnstile 위젯이 준 1회용 값, 최대 2048자). 꺼져 있으면 본문 없이 보내도 된다. [봇 확인](../architecture/07-봇확인-Turnstile.md) | auth.actors |
| API-AUTH-001 | v1 |  |  |  |  |  |  | Authorization: Bearer {기존 비회원 토큰} |  | 200.0 | 유효한 비회원 토큰 재사용 |  | { "data": { "accessToken": "string", "expiresAt": "string" }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-001 | v1 |  |  |  |  |  |  |  |  | 400.0 | 봇 확인 실패 (토큰 없음·가짜·만료·다른 도메인) |  | { "error": { "code": "AUTH_BOT_CHECK_FAILED", "message": "사람 확인을 다시 진행해 주세요.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 프론트: 새 확인 토큰으로 원래 요청 1회 재시도, 다시 실패하면 재시도 안내. 확인 서비스 장애는 503 COMMON_SERVICE_UNAVAILABLE(자동 재시도 안 함) |  |
| API-AUTH-002 | v1 | 토큰 재발급 | POST | /api/auth/v1/token/refresh | 쿠키 |  |  | Cookie: refreshToken={토큰} |  | 200.0 | 재발급 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax | { "data": { "accessToken": "string", "expiresAt": "string" }, "meta": { "requestId": "string" } } | AUTH-002 | 공통 | 초안 | 실패는 공통 오류 | Redis 리프레시 토큰, auth.accounts, auth.actors |
| API-AUTH-002 | v1 |  |  |  |  |  |  |  |  | 409.0 | 유예 시간 안의 동시 재발급 |  | { "error": { "code": "AUTH_REFRESH_IN_PROGRESS", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-003 | v1 | 아이디·닉네임·이메일 확인 | GET | /api/auth/v1/account-availability | 없음 |  | field: USERNAME \| NICKNAME \| EMAIL<br>value: string |  |  | 200.0 | 확인 성공 |  | { "data": { "field": "USERNAME", "available": true }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 | EMAIL은 이메일 가입(provider=LOCAL) 계정의 이메일과 겹치는지 본다(`accounts_local_email_uk`와 같은 기준). 가입 화면에서 "사용 가능한 이메일입니다." 안내에 쓴다. 최종 중복 판단은 가입 요청(API-AUTH-006)의 409가 기준이다 | auth.accounts |
| API-AUTH-004 | v1 | 인증 코드 발송 | POST | /api/auth/v1/email-verifications | 없음 |  |  | Content-Type: application/json | { "email": "string", "turnstileToken": "string" } | 202.0 | 발송 접수 |  | { "data": { "verificationId": "string", "expiresAt": "string" }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 | 재발송 간격 60초(같은 주소). 같은 IP는 1분 10회·하루 100회, 서비스 전체는 하루 1000통까지(값은 auth 설정으로 바꿀 수 있다). turnstileToken은 봇 확인이 켜져 있을 때 필수(비회원 토큰 발급과 같은 규칙). [봇 확인](../architecture/07-봇확인-Turnstile.md) | auth.email_verifications |
| API-AUTH-004 | v1 |  |  |  |  |  |  |  |  | 400.0 | 봇 확인 실패 (토큰 없음·가짜·만료·다른 도메인) |  | { "error": { "code": "AUTH_BOT_CHECK_FAILED", "message": "사람 확인을 다시 진행해 주세요.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 메일을 보내지 않는다. 프론트: 새 확인 토큰으로 1회 재시도, 다시 실패하면 재시도 안내 |  |
| API-AUTH-004 | v1 |  |  |  |  |  |  |  |  | 429.0 | 요청 과다 (같은 주소 60초 안 재요청, 같은 IP 한도 초과) |  | { "error": { "code": "RATE_LIMITED", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 메일을 보내지 않는다. 어느 제한에 걸렸는지는 응답으로 구분하지 않는다. 프론트: 잠시 후 재시도 안내 |  |
| API-AUTH-004 | v1 |  |  |  |  |  |  |  |  | 503.0 | 하루 전체 발송 상한 도달, 메일 서버·Redis 장애 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 메일을 보내지 않는다. 횟수를 셀 수 없으면(Redis 장애) 제한 없이 보내지 않고 멈춘다. 상한 도달은 auth 지표와 경고 로그로 남긴다 |  |
| API-AUTH-005 | v1 | 인증 코드 확인 | POST | /api/auth/v1/email-verifications/{verificationId}/confirmation | 없음 | verificationId: string |  | Content-Type: application/json | { "code": "string" } | 200.0 | 인증 성공 |  | { "data": { "emailVerificationToken": "string", "expiresAt": "string" }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 |  | auth.email_verifications |
| API-AUTH-005 | v1 |  |  |  |  |  |  |  |  | 400.0 | 코드 불일치 또는 만료 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "인증 코드를 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-006 | v1 | 회원가입 | POST | /api/auth/v1/users | 없음 |  |  | Content-Type: application/json | { "username": "string", "nickname": "string", "password": "string", "email": "string", "emailVerificationToken": "string", "agreements": [{ "termId": "string", "agreed": true }] } | 201.0 | 가입 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" }, "accessToken": "string", "expiresAt": "string", "nextPath": "/" }, "meta": { "requestId": "string" } } | AUTH-002, AUTH-003 | SCR-AUTH-001 | 초안 |  | auth.accounts, auth.actors, auth.user_roles, auth.user_consents, auth.email_verifications, Redis 리프레시 토큰 |
| API-AUTH-006 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일 인증 미완료 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "이메일 인증이 필요합니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-006 | v1 |  |  |  |  |  |  |  |  | 409.0 | 아이디·이메일·닉네임 중복 |  | { "error": { "code": "AUTH_DUPLICATED_VALUE", "message": "이미 사용 중입니다", "details": [{ "field": "username", "reason": "이미 사용 중입니다" }] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-006 | v1 |  |  |  |  |  |  |  |  | 409.0 | 약관 버전 변경 |  | { "error": { "code": "AUTH_TERM_VERSION_CHANGED", "message": "약관을 다시 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-007 | v1 | 로그인 | POST | /api/auth/v1/login | 없음 |  |  | Content-Type: application/json | { "loginId": "string", "password": "string" } | 200.0 | 로그인 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" }, "accessToken": "string", "expiresAt": "string", "nextPath": "/" }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 | 이전 화면이 있으면 프론트가 우선 복귀. 관리자 계정은 401 `AUTH_INVALID_CREDENTIALS`로 거절한다(관리자는 API-AUTH-016) | auth.accounts, auth.actors, Redis 리프레시 토큰 |
| API-AUTH-007 | v1 |  |  |  |  |  |  |  |  | 401.0 | 아이디·이메일 또는 비밀번호 불일치 |  | { "error": { "code": "AUTH_INVALID_CREDENTIALS", "message": "로그인 정보를 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-008 | v1 | 로그아웃 | POST | /api/auth/v1/logout | 쿠키 |  |  | Cookie?: refreshToken={토큰}<br>Authorization?: Bearer {토큰} |  | 204.0 | 로그아웃 성공 | Set-Cookie: refreshToken=; Max-Age=0 |  | MYPAGE-006 | SCR-MYPAGE-001 | 초안 | 현재 브라우저만 해제 | Redis 리프레시 토큰 |
| API-AUTH-008 | v1 |  |  |  |  |  |  |  |  | 401.0 | 둘 다 없음 또는 알 수 없는 토큰 | Set-Cookie: refreshToken=; Max-Age=0 | { "error": { "code": "AUTH_UNAUTHORIZED", "message": "로그인이 필요합니다.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-009 | v1 | 회원 탈퇴 | DELETE | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "email": "string", "password": "string" } | 202.0 | 탈퇴 접수 성공 | Set-Cookie: refreshToken=; Max-Age=0 | { "data": { "withdrawal": { "status": "PROCESSING" } }, "meta": { "requestId": "string" } } | MYPAGE-007 | SCR-MYPAGE-001 | 초안 | 로그인한 계정의 이메일과 비밀번호가 모두 맞아야 접수한다. 하나라도 다르면 400이고 계정과 로그인은 그대로다<br>소셜 계정은 비밀번호가 없어 본문 값을 확인하지 않고 로그인 토큰만으로 접수한다<br>계정을 잠그고 서비스별 정리는 비동기로 재시도한다 | auth.accounts, auth.withdrawal_requests, auth.withdrawal_targets, Redis 리프레시 토큰, INT-USER-001 |
| API-AUTH-009 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일·비밀번호가 없거나 다름 |  | { "error": { "code": "COMMON_INVALID_INPUT", "message": "입력값을 확인해 주세요.", "details": [{ "field": "email \| password", "reason": "REQUIRED \| MISMATCH" }] }, "meta": { "requestId": "string" } } |  |  |  | 틀린 칸을 모두 준다 |  |
| API-AUTH-009 | v1 |  |  |  |  |  |  |  |  | 503.0 | 탈퇴 접수 실패 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-010 | v1 | 약관 조회 | GET | /api/auth/v1/terms | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "termId": "string", "code": "string", "title": "string", "required": true, "version": "string", "contentUrl": null, "body": "string" }] }, "meta": { "requestId": "string" } } | AUTH-003, MYPAGE-001 | SCR-AUTH-003 | 초안 |  | auth.term_versions |
| API-AUTH-011 | v1 | 약관 변경 조회 | GET | /api/auth/v1/terms/changes | 없음 |  | after?: string |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "termId": "string", "title": "string", "version": "string", "changedAt": "string" }] }, "meta": { "requestId": "string" } } | AUTH-003 | SCR-AUTH-003 | 초안 | 안내만 제공 | auth.term_versions |
| API-AUTH-012 | v1 | 프로필 조회 | GET | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" } }, "meta": { "requestId": "string" } } | MYPAGE-001 | SCR-MYPAGE-001 | 초안 | 소셜 계정은 `username`이 null이고 `email`도 null일 수 있다 | auth.accounts |
| API-AUTH-013 | v1 | 프로필 수정 | PATCH | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "nickname": "string" } | 200.0 | 수정 성공 |  | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" } }, "meta": { "requestId": "string" } } | MYPAGE-001 | SCR-MYPAGE-001 | 초안 | 소셜 계정은 `username`이 null이고 `email`도 null일 수 있다 | auth.accounts |
| API-AUTH-013 | v1 |  |  |  |  |  |  |  |  | 409.0 | 닉네임 중복 |  | { "error": { "code": "USER_NICKNAME_DUPLICATED", "message": "이미 사용 중인 닉네임입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-014 | v1 | 아이디 찾기 | POST | /api/auth/v1/username-lookups | 없음 |  |  | Content-Type: application/json | { "email": "string", "emailVerificationToken": "string" } | 200.0 | 조회 성공 |  | { "data": { "username": "string" }, "meta": { "requestId": "string" } } | AUTH-005 | SCR-AUTH-001 | 초안 | 일반 계정만 찾는다. 소셜 계정만 있는 이메일은 404다. 먼저 API-AUTH-004·005로 이메일 인증을 마친다. 증명 토큰을 소비하지 않아 같은 토큰으로 API-AUTH-015를 이어서 부를 수 있다 | auth.accounts, auth.email_verifications |
| API-AUTH-014 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일 인증 안 됨 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "이메일 인증을 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-014 | v1 |  |  |  |  |  |  |  |  | 404.0 | 가입한 계정 없음 |  | { "error": { "code": "COMMON_NOT_FOUND", "message": "요청한 대상을 찾을 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 | 비밀번호 재설정 | POST | /api/auth/v1/password-resets | 없음 |  |  | Content-Type: application/json | { "email": "string", "emailVerificationToken": "string", "newPassword": "string" } | 204.0 | 재설정 성공 |  |  | AUTH-005 | SCR-AUTH-001 | 초안 | 일반 계정만 된다. 소셜 계정만 있는 이메일은 404다. 먼저 API-AUTH-004·005로 이메일 인증을 마친다. 증명 토큰을 소비하고 그 계정의 로그인을 모두 끊는다. 새 비밀번호 규칙은 가입과 같다 | auth.accounts, auth.email_verifications |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일 인증 안 됨 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "이메일 인증을 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 404.0 | 가입한 계정 없음 |  | { "error": { "code": "COMMON_NOT_FOUND", "message": "요청한 대상을 찾을 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 503.0 | 재설정 실패 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-016 | v1 | 관리자 로그인 | POST | /api/auth/v1/admin/login | 없음 |  |  | Content-Type: application/json | { "username": "string", "password": "string" } | 200.0 | 로그인 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax | { "data": { "admin": { "accountId": "string", "username": "string", "name": "string", "role": "ADMIN" }, "accessToken": "string", "expiresAt": "string", "passwordChangeRequired": false }, "meta": { "requestId": "string" } } | ADMIN-004 | SCR-ADMIN-002 | 초안 | 관리자 계정만 통과한다. 같은 브라우저의 회원 로그인은 풀린다. `passwordChangeRequired`가 true면 화면은 비밀번호 변경으로 보낸다 | auth.accounts, auth.user_roles, auth.actors, Redis 리프레시 토큰 |
| API-AUTH-016 | v1 |  |  |  |  |  |  |  |  | 401.0 | 비밀번호 불일치, 일반 회원 계정, 꺼진 계정 |  | { "error": { "code": "AUTH_INVALID_CREDENTIALS", "message": "로그인 정보를 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 세 경우 모두 같은 응답 |  |
| API-AUTH-017 | v1 | 내 관리자 정보 | GET | /api/auth/v1/admin/me | 관리자 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "admin": { "accountId": "string", "username": "string", "name": "string", "role": "ADMIN" }, "passwordChangeRequired": false }, "meta": { "requestId": "string" } } | ADMIN-004 | SCR-ADMIN-002 | 초안 | `role`은 `ADMIN` 또는 `SUPER_ADMIN` | auth.accounts, auth.user_roles |
| API-AUTH-017 | v1 |  |  |  |  |  |  |  |  | 403.0 | 관리자 계정이 아님 |  | { "error": { "code": "AUTH_FORBIDDEN", "message": "권한이 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-018 | v1 | 관리자 비밀번호 바꾸기 | POST | /api/auth/v1/admin/password | 관리자 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "newPassword": "string" } | 204.0 | 변경 성공 |  |  | ADMIN-004 | SCR-ADMIN-002 | 초안 | 영문·숫자·특수문자 중 2가지 이상, 10자 이상. 바꾼 뒤 다시 로그인하지 않고 쓰던 세션으로 계속 이용한다 | auth.accounts |
| API-AUTH-018 | v1 |  |  |  |  |  |  |  |  | 400.0 | 비밀번호 규칙에 맞지 않음 |  | { "error": { "code": "COMMON_INVALID_INPUT", "message": "입력값을 확인해 주세요", "details": [{ "field": "newPassword", "reason": "string" }] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-019 | v1 | 관리자 계정 목록 | GET | /api/auth/v1/admin/accounts | 슈퍼관리자 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "accountId": "string", "username": "string", "name": "string", "role": "ADMIN", "status": "ACTIVE", "createdAt": "string", "lastLoginAt": null }] }, "meta": { "requestId": "string" } } | ADMIN-005 | SCR-ADMIN-003 | 초안 | `status`는 `ACTIVE` 또는 `DISABLED` | auth.accounts, auth.user_roles |
| API-AUTH-019 | v1 |  |  |  |  |  |  |  |  | 403.0 | 슈퍼관리자가 아님 |  | { "error": { "code": "AUTH_FORBIDDEN", "message": "권한이 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | API-AUTH-020~022도 같다 |  |
| API-AUTH-020 | v1 | 관리자 계정 만들기 | POST | /api/auth/v1/admin/accounts | 슈퍼관리자 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "username": "string", "name": "string", "temporaryPassword?": "string" } | 201.0 | 생성 성공 |  | { "data": { "account": { "accountId": "string", "username": "string", "name": "string", "role": "ADMIN", "status": "ACTIVE", "createdAt": "string", "lastLoginAt": null }, "temporaryPassword": "string" }, "meta": { "requestId": "string" } } | ADMIN-005 | SCR-ADMIN-003 | 초안 | `temporaryPassword`를 비우면 서버가 만든다. 임시 비밀번호는 이 응답에서만 한 번 준다. 새 계정의 역할은 `ADMIN` | auth.accounts, auth.user_roles, auth.actors, auth.permission_change_events |
| API-AUTH-020 | v1 |  |  |  |  |  |  |  |  | 409.0 | 아이디 중복 (회원 아이디와도 겹칠 수 없다) |  | { "error": { "code": "AUTH_DUPLICATED_VALUE", "message": "이미 사용 중인 값입니다.", "details": [{ "field": "username", "reason": "DUPLICATE" }] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-021 | v1 | 관리자 계정 끄기·켜기 | PATCH | /api/auth/v1/admin/accounts/{accountId} | 슈퍼관리자 | accountId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "status": "DISABLED" } | 200.0 | 변경 성공 |  | { "data": { "account": { "accountId": "string", "username": "string", "name": "string", "role": "ADMIN", "status": "DISABLED", "createdAt": "string", "lastLoginAt": null } }, "meta": { "requestId": "string" } } | ADMIN-005 | SCR-ADMIN-003 | 초안 | `status`는 `DISABLED` 또는 `ACTIVE`. 끄면 그 계정의 리프레시 토큰을 모두 없앤다 | auth.accounts, Redis 리프레시 토큰 |
| API-AUTH-021 | v1 |  |  |  |  |  |  |  |  | 409.0 | 본인 계정이거나 마지막 슈퍼관리자 |  | { "error": { "code": "AUTH_ADMIN_ACCOUNT_PROTECTED", "message": "이 계정은 바꿀 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | API-AUTH-022도 같다 |  |
| API-AUTH-022 | v1 | 관리자 계정 지우기 | DELETE | /api/auth/v1/admin/accounts/{accountId} | 슈퍼관리자 | accountId: string |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | ADMIN-005 | SCR-ADMIN-003 | 초안 | 실제로 지운다. 그 계정이 남긴 장애 기록의 작성자 표시는 남는다. 없는 계정은 404 `COMMON_NOT_FOUND` | auth.accounts, auth.user_roles, auth.actors, auth.permission_change_events, Redis 리프레시 토큰 |
| API-AUTH-023 | v1 | 회원 목록 | GET | /api/auth/v1/admin/users | 관리자 |  | query?: string<br>status?: string<br>limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "userId": "string", "username": null, "nickname": "string", "emailMasked": "ab***@example.com", "provider": "LOCAL", "status": "ACTIVE", "createdAt": "string" }], "nextCursor": null, "counts": { "total": 0 } }, "meta": { "requestId": "string" } } | ADMIN-006 | SCR-ADMIN-004 | 초안 | 보기만 한다. 일반 회원만 나온다. `query`는 아이디·닉네임 일부. `counts.total`은 전체 회원 수이고 검색·상태 조건과 상관없다. 이메일은 앞 두 글자만 준다. `provider`는 `LOCAL`·`GOOGLE`·`NAVER`다. 소셜 계정은 `username`이 null이고, `emailMasked`와 가입을 끝내지 않은 계정의 `nickname`도 null일 수 있다 | auth.accounts |
| API-AUTH-024 | v1 | 소셜 로그인 시작 | GET | /api/auth/v1/sso/{provider}/authorize | 없음 | provider: google \| naver |  |  |  | 302.0 | 구글·네이버 로그인 화면으로 이동 | Location: {제공자 로그인 화면}<br>Set-Cookie: ssoState={값}; HttpOnly; SameSite=Lax; Max-Age=600 |  | AUTH-004 | SCR-AUTH-001 | 초안 | fetch가 아니라 페이지 이동으로 연다. 응답 본문은 없다 | Redis 로그인 시도(10분) |
| API-AUTH-024 | v1 |  |  |  |  |  |  |  |  | 302.0 | 그 제공자가 꺼져 있거나 키가 없음 | Location: {프론트}/sso/callback?result=ERROR&provider={provider}&error=SSO_PROVIDER_UNAVAILABLE |  |  |  |  |  |  |
| API-AUTH-024 | v1 |  |  |  |  |  |  |  |  | 404.0 | google·naver가 아닌 제공자 |  | { "error": { "code": "COMMON_NOT_FOUND", "message": "요청한 대상을 찾을 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | API-AUTH-025도 같다 |  |
| API-AUTH-025 | v1 | 소셜 로그인 결과 받기 | GET | /api/auth/v1/sso/{provider}/callback | 쿠키 | provider: google \| naver | code?: string<br>state?: string<br>error?: string | Cookie: ssoState={값} |  | 302.0 | 이미 가입한 회원 — 로그인 성공 | Location: {프론트}/sso/callback?result=LOGIN&provider={provider}<br>Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax |  | AUTH-004 | SCR-AUTH-001 | 초안 | 구글·네이버가 브라우저를 돌려보내는 주소다. 프론트가 직접 부르지 않는다. 토큰은 주소에 싣지 않는다. 프론트는 API-AUTH-002로 액세스 토큰을 받는다 | auth.accounts, auth.actors, Redis 로그인 시도, Redis 리프레시 토큰 |
| API-AUTH-025 | v1 |  |  |  |  |  |  |  |  | 302.0 | 처음 왔거나 가입을 끝내지 않음 | Location: {프론트}/sso/callback?result=SIGNUP_REQUIRED&provider={provider}<br>Set-Cookie: ssoSignup={값}; HttpOnly; SameSite=Lax; Max-Age=1800 |  |  |  |  | 계정을 PENDING_SIGNUP으로 만들어 둔다. 7일 안에 가입을 끝내지 않으면 지운다. 프론트는 닉네임과 약관을 받아 API-AUTH-026을 부른다 | auth.accounts, Redis 가입 대기(30분) |
| API-AUTH-025 | v1 |  |  |  |  |  |  |  |  | 302.0 | 실패 | Location: {프론트}/sso/callback?result=ERROR&provider={provider}&error={코드} |  |  |  |  | 코드는 아래 [소셜 로그인 오류](#소셜-로그인-오류) 표를 따른다 |  |
| API-AUTH-026 | v1 | 소셜 가입 완료 | POST | /api/auth/v1/sso/signup | 쿠키 |  |  | Cookie: ssoSignup={값}<br>Content-Type: application/json | { "nickname": "string", "agreements": [{ "termId": "string", "agreed": true }] } | 201.0 | 가입 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax<br>Set-Cookie: ssoSignup=; Max-Age=0 | { "data": { "user": { "userId": "string", "username": null, "nickname": "string", "email": null }, "accessToken": "string", "expiresAt": "string", "nextPath": "/" }, "meta": { "requestId": "string" } } | AUTH-003, AUTH-004 | SCR-AUTH-001 | 초안 | `username`은 항상 null이다. `email`은 구글·네이버가 준 값이고 없으면 null이다 | auth.accounts, auth.actors, auth.user_roles, auth.user_consents, Redis 가입 대기, Redis 리프레시 토큰 |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 400.0 | 닉네임 형식 오류, 필수 약관 미동의 |  | { "error": { "code": "COMMON_INVALID_INPUT", "message": "입력값을 확인해 주세요.", "details": [{ "field": "nickname", "reason": "string" }] }, "meta": { "requestId": "string" } } |  |  |  | `field`는 `nickname` 또는 `agreements`. 고쳐서 다시 보낼 수 있다 |  |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 401.0 | 가입 쿠키 없음, 30분 초과, 이미 가입을 끝냄 |  | { "error": { "code": "AUTH_UNAUTHORIZED", "message": "로그인이 필요합니다.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 소셜 로그인부터 다시 한다 |  |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 409.0 | 닉네임 중복 |  | { "error": { "code": "AUTH_DUPLICATED_VALUE", "message": "이미 사용 중인 값입니다.", "details": [{ "field": "nickname", "reason": "DUPLICATE" }] }, "meta": { "requestId": "string" } } |  |  |  | 고쳐서 다시 보낼 수 있다 |  |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 409.0 | 약관 버전 변경 |  | { "error": { "code": "AUTH_TERM_VERSION_CHANGED", "message": "약관을 다시 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 약관을 다시 조회해 동의를 받는다 |  |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 429.0 | 같은 IP에서 1분 30번, 하루 500번 넘게 보냄 |  | { "error": { "code": "RATE_LIMITED", "message": "잠시 후 다시 시도해 주세요.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-026 | v1 |  |  |  |  |  |  |  |  | 503.0 | 저장소 장애, 그 제공자를 끔 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |

### 소셜 로그인 오류

API-AUTH-024·025는 브라우저가 직접 이동하는 주소라 실패를 JSON으로 주지 않는다. 프론트의 `/sso/callback` 주소 뒤 `error`에 코드를 붙여 돌려보낸다.

| error | 상황 | 프론트 |
|---|---|---|
| `SSO_ACCESS_DENIED` | 사용자가 구글·네이버 화면에서 취소 | 안내 없이 로그인 화면으로 |
| `SSO_INVALID_STATE` | 시작한 브라우저가 아님, 10분 초과, 같은 주소를 다시 엶 | 다시 시도 안내 |
| `SSO_PROVIDER_ERROR` | 구글·네이버 응답 실패, 5초 초과 | 다시 시도 안내 |
| `SSO_PROVIDER_UNAVAILABLE` | 그 제공자가 꺼져 있거나 키가 없음 | 지금은 쓸 수 없다고 안내 |
| `SSO_ACCOUNT_UNAVAILABLE` | 탈퇴 처리 중인 계정 | 로그인할 수 없다고 안내 |
| `SSO_TEMPORARILY_UNAVAILABLE` | 우리 서버의 저장소 장애 | 잠시 후 다시 시도 안내 |
| `SSO_RATE_LIMITED` | 같은 IP에서 로그인 시작을 1분 30번, 하루 500번 넘게 함 | 다시 시도 안내 |

## chat

2026-11-24 A안 결정. 장르 추천과 AI 추천 메시지 전송은 회원 전용이며, 화면은 비회원에게 로그인 진입을 안내한다. 오류 응답은 아래 [chat 유료 호출 보호](#chat-유료-호출-보호)를 따른다.

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-CHAT-001 | v1 | 활동 통계 | GET | /api/chat/v1/users/me/activity | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "watchedCount": 0 }, "meta": { "requestId": "string" } } | MYPAGE-004 | SCR-MYPAGE-001 | 초안 |  | chat.watch_click_summaries |
| API-CHAT-002 | v1 | 취향 조회 | GET | /api/chat/v1/users/me/preferences | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [], "countryCodes": [] } }, "meta": { "requestId": "string" } } | MYPAGE-002, MYPAGE-003 | SCR-MYPAGE-001 | 초안 | `countryCodes`는 저장된 선호 국가(없으면 `[]`). `eraIds`는 저장된 값을 그대로 돌려준다 (2026-12-08, #157) | chat.personas.definition, chat.user_ott_providers |
| API-CHAT-003 | v1 | 이용 OTT 변경 | PATCH | /api/chat/v1/users/me/preferences | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "ottProviderIds": [] } | 200.0 | 변경 성공 |  | { "data": { "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [] } }, "meta": { "requestId": "string" } } | MYPAGE-002 | SCR-MYPAGE-001 | 초안 |  | chat.user_ott_providers |
| API-CHAT-004 | v1 | 페르소나 목록 | GET | /api/chat/v1/personas | 선택 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "systemPersonas": [{ "personaId": "string", "type": "SYSTEM", "name": "string", "description": "string", "preferences": null }], "customPersona": null }, "meta": { "requestId": "string" } } | HOME-001, PERSONA-001, PERSONA-002 | SCR-PERSONA-001 | 초안 |  | chat.personas |
| API-CHAT-005 | v1 | 커스텀 생성 | POST | /api/chat/v1/personas | 회원 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "genreIds": [], "ottProviderIds?": [], "eraIds?": [], "countryCodes?": [] } | 201.0 | 생성 성공 |  | { "data": { "persona": { "personaId": "string", "type": "CUSTOM", "name": "string", "description": "string", "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [], "countryCodes": [] } } }, "meta": { "requestId": "string" } } | REC_SETUP-001, REC_SETUP-002, REC_SETUP-005, REC_SETUP-006, PERSONA-002, PERSONA-004, PERSONA-006 | SCR-REC_SETUP-006 | 초안 | 장르 배열 필수, [] 허용. 장르·OTT·시대·국가가 모두 비면 AI 호출 없이 기본 정보로 CUSTOM을 생성한다. 하나라도 선택하면 기존 AI 생성을 사용한다. `countryCodes`: 선호 국가. 생략하면 `[]`. 규칙은 아래 "선호 국가(`countryCodes`)" 절 (2026-12-08, #157) | chat.personas, chat.user_ott_providers, chat.idempotency_keys |
| API-CHAT-005 | v1 |  |  |  |  |  |  |  |  | 409.0 | 이미 커스텀 페르소나 있음 |  | { "error": { "code": "PERSONA_CUSTOM_EXISTS", "message": "이미 커스텀 페르소나가 있습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | AI 실패는 공통 오류 |  |
| API-CHAT-006 | v1 | 커스텀 수정 | PATCH | /api/chat/v1/personas/{personaId} | 회원 | personaId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "name?": "string", "preferences?": { "genreIds": [], "ottProviderIds": [], "eraIds?": [], "countryCodes?": [] } } | 200.0 | 수정 성공 |  | { "data": { "persona": { "personaId": "string", "type": "CUSTOM", "name": "string", "description": "string", "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [], "countryCodes": [] } } }, "meta": { "requestId": "string" } } | REC_SETUP-007, PERSONA-004, PERSONA-005, MYPAGE-003 | SCR-PERSONA-002 | 초안 | 대화 유지. 취향 수정 시 장르 배열은 필수이며 []로 비울 수 있다. 이름·프로필은 자동 재생성하지 않는다. `countryCodes`를 생략하면 저장된 값을 유지하고, `[]`면 비운다 (2026-12-08, #157). 규칙은 아래 "선호 국가(`countryCodes`)" 절 | chat.personas, chat.user_ott_providers |
| API-CHAT-007 | v1 | 대화 삭제 | DELETE | /api/chat/v1/conversations/{conversationId} | 회원 | conversationId: UUID |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | CHAT-001, PERSONA-005 | SCR-CHAT-001 | 초안 | 페르소나 유지 | chat.conversations, chat.messages, chat.chat_requests, chat.idempotency_keys |
| API-CHAT-007 | v1 |  |  |  |  |  |  |  |  | 409.0 | 처리 중 요청 있음 |  | { "error": { "code": "CHAT_REQUEST_IN_PROGRESS", "message": "답변 생성 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-008 | v1 | 장르 기반 추천 | POST | /api/chat/v1/recommendations | 회원 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "personaId": "string", "genreIds": [], "previousRecommendationId?": "string", "conditions?": {}, "finalOverrides?": {} } | 201.0 | 추천 성공, 0~3편 |  | { "data": { "recommendation": { "recommendationId": "string", "personaId": "string", "items": [], "shortage": false, "aiGenerated": true, "createdAt": "string" } }, "meta": { "requestId": "string" } } | PERSONA-003, PERSONA-007, REC-001, REC-005 | SCR-PERSONA-003 | 초안 | 시스템 추천은 유효 장르 3개 이상을 검증한 뒤 접수한다. 접수 시 차감하며 실패해도 반환하지 않는다 | chat.recommendation_runs, chat.recommendation_items, chat.daily_message_usage, chat.idempotency_keys |
| API-CHAT-008 | v1 |  |  |  |  |  |  |  |  | 429.0 | 장르 추천 한도 초과 |  | { "error": { "code": "CHAT_DAILY_LIMIT_EXCEEDED", "message": "오늘 추천 횟수를 모두 사용했습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 회원 일일 10회. 채팅 한도와 별도 |  |
| API-CHAT-009 | v1 | 관심 없음 | PUT | /api/chat/v1/users/me/ignored-contents/{contentId} | 회원 | contentId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 등록 성공 |  | { "data": { "contentId": "string", "ignored": true }, "meta": { "requestId": "string" } } | REC-007 | SCR-REC-002 | 초안 | 3개월 유지. 회원의 저장이 성공한 뒤 INT-CONTENT-004로 content에 알린다. 알림이 실패해도 200이다(구현 전 계약, [클릭 취향 계약](회원별_클릭_취향_계약.md)) | chat.ignored_contents |
| API-CHAT-010 | v1 | 보러 가기 기록 | POST | /api/chat/v1/contents/{contentId}/watch-clicks | 선택 | contentId: string |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "ottProviderId": "string", "recommendationRunId": "uuid (선택)" } | 201.0 | 기록 성공 |  | { "data": { "contentId": "string", "ottProviderId": "string", "targetUrl": "string", "watched": true }, "meta": { "requestId": "string" } } | PERSONA-007, REC-009, CONTENT-001 | SCR-CONTENT-001 | 초안 | 링크 없음은 404. 출처 필드는 [별점 선행 계약](회원별_작품_별점_계약.md) 참조. 회원의 기록이 성공한 뒤 INT-CONTENT-004로 content에 알리고, 알림이 실패해도 201이다(구현 전 계약, [클릭 취향 계약](회원별_클릭_취향_계약.md)) | chat.watch_click_summaries, chat.idempotency_keys, INT-CONTENT-003 |
| API-CHAT-011 | v1 | 대화 목록 | GET | /api/chat/v1/conversations | 선택 |  | limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "conversationId": "string", "personaId": "string", "personaType": "CUSTOM", "title": "주말 영화", "lastMessageAt": null, "updatedAt": "string" }], "nextCursor": null, "conversationCount": 1, "conversationLimit": 10 }, "meta": { "requestId": "string" } } | CHAT-001 | SCR-CHAT-001 | 초안 |  | chat.conversations, chat.personas |
| API-CHAT-012 | v1 | 대화 상세 조회 | GET | /api/chat/v1/conversations/{conversationId} | 회원 | conversationId: UUID |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "conversation": { "conversationId": "string", "personaId": "string", "personaType": "CUSTOM", "title": "주말 영화", "lastMessageAt": null, "updatedAt": "string" }, "agentAlternatives?": [{ "index": 0, "type": "GENRE", "name": "string" }] }, "meta": { "requestId": "string" } } | CHAT-001, CHAT-002, CHAT-003 | SCR-CHAT-001 | 초안 | 없거나 타인 소유이면 404. agentAlternatives는 Agent 대화에 후보가 있을 때만 있다([다른 관심사 버튼](체류시간_agent_계약_초안.md#다른-관심사-버튼-2026-12-15-204-구현-전-계약)) | chat.conversations, chat.personas |
| API-CHAT-013 | v1 | 메시지 조회 | GET | /api/chat/v1/conversations/{conversationId}/messages | 선택 | conversationId: string | limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "messageId": "string", "role": "USER", "text": "string", "status": "COMPLETED", "recommendation": null, "createdAt": "string" }], "nextCursor": null }, "meta": { "requestId": "string" } } | CHAT-001, CHAT-002, CHAT-003 | SCR-CHAT-001 | 초안 |  | chat.messages, chat.recommendation_runs, chat.recommendation_items |
| API-CHAT-014 | v1 | 메시지 전송 | POST | /api/chat/v1/conversations/chat-requests | 회원 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Accept: text/event-stream<br>Content-Type: application/json | { "conversationId": null, "text": "string", "conditions?": {}, "finalOverrides?": {}, "agentAlternativeIndex?": 0 } | 200.0 | SSE 시작 | Content-Type: text/event-stream | 이벤트: accepted, delta, result, done, error | CHAT-002, CHAT-003, PERSONA-007, REC-001, REC-002, REC-003, REC-004, REC-005, REC-006, SEARCH-005 | SCR-CHAT-001 | 초안 | conversationId는 필수 UUID 또는 null. [대화 계약](회원별_채팅_대화_계약.md). agentAlternativeIndex는 Agent 대화의 다른 관심사 버튼에서만 보낸다([상세 계약](체류시간_agent_계약_초안.md#다른-관심사-버튼-2026-12-15-204-구현-전-계약)) | chat.participants, chat.chat_requests, chat.conversations, chat.messages, chat.recommendation_runs, chat.recommendation_items, chat.daily_message_usage, chat.idempotency_keys |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 200.0 | 같은 키·본문의 접수된 요청 재생 (PROCESSING·COMPLETED·FAILED) |  | { "data": { "chatRequest": { "chatRequestId": "string", "conversationId": "string", "status": "PROCESSING" } }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 409.0 | 대상 대화에 다른 키의 처리 중 요청 있음 |  | { "error": { "code": "CHAT_REQUEST_IN_PROGRESS", "message": "답변을 생성 중입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 409.0 | 같은 키에 다른 본문 |  | { "error": { "code": "COMMON_IDEMPOTENCY_CONFLICT", "message": "요청 내용이 다릅니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 400.0 | 저장된 다른 관심사 후보에 없는 agentAlternativeIndex |  | { "error": { "code": "COMMON_INVALID_INPUT", "message": "입력값을 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  | 초안 | 차감하지 않는다 |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 429.0 | 채팅 한도 초과 |  | { "error": { "code": "CHAT_DAILY_LIMIT_EXCEEDED", "message": "오늘 질문 횟수를 모두 사용했습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 회원 일일 30회. 접수 시 차감하며 실패해도 반환하지 않는다 |  |
| API-CHAT-015 | v1 | 전송 상태 복구 | GET | /api/chat/v1/chat-requests/{chatRequestId} | 선택 | chatRequestId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "chatRequest": { "chatRequestId": "string", "conversationId": "string", "status": "PROCESSING", "quotaCharged": true, "userMessageId": "string", "assistantMessage": null, "error": null, "createdAt": "string" } }, "meta": { "requestId": "string" } } | CHAT-002, CHAT-003, REC-004 | SCR-CHAT-001 | 초안 |  | chat.chat_requests |
| API-CHAT-016 | v1 | 일일 한도 조회 | GET | /api/chat/v1/message-quota | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "chatQuota": { "limit": 30, "used": 0, "remaining": 30, "resetsAt": "string" }, "genreRecommendationQuota": { "limit": 10, "used": 0, "remaining": 10, "resetsAt": "string" } }, "meta": { "requestId": "string" } } | AUTH-001, PERSONA-003, CHAT-002, CHAT-003, REC-004 | SCR-CHAT-001 | 초안 |  | chat.daily_message_usage |
| API-CHAT-017 | v1 | 대화 제목 변경 | PATCH | /api/chat/v1/conversations/{conversationId} | 회원 | conversationId: UUID | | Authorization: Bearer {토큰} | { "title": "주말 영화" } | 200 | 변경 성공 | | API-CHAT-012와 같은 data.conversation | CHAT-001 | SCR-CHAT-001 | 구현 전 계약 | 활동 정렬 유지 | chat.conversations |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | accepted | 접수 완료, 처음 1회 |  | { "requestId": "string", "chatRequestId": "string", "conversationId": "string", "userMessageId": "string", "quota": { "limit": 30, "used": 1, "remaining": 29, "resetsAt": "string" }, "quotaCharged": true } |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | delta | 답변 문장 전달, 0회 이상 |  | { "chatRequestId": "string", "text": "string" } |  |  | 초안 | 첫 구현은 완성 문장 1회 가능 |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | result | 검증된 추천 결과, 0~1회 |  | { "chatRequestId": "string", "recommendation": { "recommendationId": "string", "personaId": "string", "items": [], "shortage": false, "aiGenerated": true, "createdAt": "string" } } |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | done | 성공 완료, 성공 시 1회 |  | { "chatRequestId": "string", "assistantMessageId": "string", "quotaCharged": true } |  |  | 초안 | error와 함께 오지 않음 |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | error | 접수 후 실패, 실패 시 1회 |  | { "chatRequestId": "string", "code": "AI_TIMEOUT", "message": "string", "quotaCharged": true } |  |  | 초안 | 접수 후 실패는 이벤트로 보냄 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | id | 이벤트 ID |  | {chatRequestId}:{sequence} |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | ping | 연결 유지 주석 |  | : ping |  |  | 초안 | 15초마다 전송 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | 복구 | accepted 후 연결 끊김 |  | API-CHAT-015로 상태 조회 |  |  | 초안 | accepted 전이면 같은 키·본문으로 재전송. JSON 재생의 원래 두 ID로 대화·상태 복구 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | 배포 | 프록시 설정 |  | ALB timeout 60초 기준, 응답 버퍼링 금지, Cache-Control: no-store |  |  | 초안 |  |  |

### 체류시간 Agent 공개 API (프런트 확인 전 제안)

| ID | 메서드·경로 | 설명 |
|---|---|---|
| API-CHAT-018 | `POST /api/chat/v1/agent/judgments` | 회원의 방문 기록을 받아 개입 여부를 판단하고, 추천이면 제안 ID와 화면용 키워드를 반환한다. |
| API-CHAT-019 | `POST /api/chat/v1/agent/offers/{offerId}/chat-requests` | 회원의 제안을 한 번만 접수하고 대화 ID와 요청 ID를 반환한다. |
| API-CHAT-015 | `GET /api/chat/v1/chat-requests/{chatRequestId}` | Agent 첫 추천의 진행 상태와 결과를 기존 응답 형식으로 조회한다. 해당 요청의 `userMessageId`만 `null`이다. |

요청 필드, 중복 처리와 오류 응답은 [브라우저 공개 API 제안](체류시간_agent_계약_초안.md#브라우저-공개-api-프런트-확인-전-제안)을 따른다.

#### API-CHAT-015 · Agent 첫 추천 완료 응답 (HTTP 200)

`userMessageId`는 `null`이다. 프런트는 `data.chatRequest.assistantMessage.recommendation.items`를 결과 모달에 표시한다. 이 예시는 1편이 완료된 경우다.

```json
{
  "data": {
    "chatRequest": {
      "chatRequestId": "00000000-0000-4000-8000-000000000003",
      "conversationId": "00000000-0000-4000-8000-000000000001",
      "status": "COMPLETED",
      "quotaCharged": true,
      "userMessageId": null,
      "assistantMessage": {
        "messageId": "00000000-0000-4000-8000-000000000004",
        "role": "ASSISTANT",
        "status": "COMPLETED",
        "text": "조건에 맞는 작품을 골랐어요.",
        "createdAt": "2026-12-11T10:00:04+09:00",
        "recommendation": {
          "recommendationId": "00000000-0000-4000-8000-000000000005",
          "personaId": "00000000-0000-4000-8000-000000000002",
          "items": [
            {
              "content": {
                "contentId": "00000000-0000-4000-8000-000000000006",
                "title": "새벽의 무전",
                "releaseYear": 2021
              },
              "reason": "두 형사가 무전으로 사건을 풀어가는 스릴러예요.",
              "watchProviders": [],
              "externalRating": null
            }
          ],
          "shortage": true,
          "aiGenerated": true,
          "createdAt": "2026-12-11T10:00:04+09:00"
        }
      },
      "error": null,
      "createdAt": "2026-12-11T10:00:00+09:00"
    }
  },
  "meta": { "requestId": "agent-completed-example" }
}
```

### 선호 국가(`countryCodes`) (2026-12-08, #157)

API-CHAT-002·005·006의 `preferences`에 선호 국가 `countryCodes`를 더한다. 온보딩 3단계가 시대에서 국가로 바뀌었기 때문이다 (REC_SETUP-003).

| 항목 | 규칙 |
|---|---|
| 값 | ISO 3166-1 대문자 2자. API-CONTENT-001 `countries`에 있는 코드만 받는다. 선택지에 없는 코드는 400 `COMMON_INVALID_INPUT`. chat은 비어 있지 않은 `countryCodes`를 받았을 때만 카탈로그의 국가 목록으로 검증한다. 국가를 고르지 않은 요청은 `countries`가 없는 구버전 content에서도 그대로 동작하게 하기 위해서다 (박준우 님, PR #159) |
| 개수와 중복 | 0~100개. 중복은 400. 선택지가 8개이므로 실제로 저장되는 것은 최대 8개다. 100은 선택지가 늘어날 때를 위한 형식 상한이다 (recommend도 0~100개로 형식만 본다) |
| 생성 (API-CHAT-005) | 선택 필드. 생략하면 `[]`로 저장한다 |
| 수정 (API-CHAT-006) | `preferences` 안에서 `countryCodes`를 생략하면 저장된 값을 유지하고, `[]`면 비운다. `preferences` 없이 이름만 바꾸는 요청은 지금처럼 취향을 바꾸지 않는다 |
| 조회 (API-CHAT-002) | 저장된 값을 돌려준다. 없으면 `[]` |
| 추천 요청 | chat은 저장된 값을 그대로 recommend에 넘긴다 (공통 스키마 `preferences.countryCodes`) |
| 제외 국가 | **사용자 취향으로 저장하지 않는다.** 사용자는 채팅에서 "일본 영화 빼고"처럼 말한다. 그 말은 해석의 `countriesNone`에 담겨 같은 대화에서 사용자가 풀 때까지 다음 질문에도 이어진다(공통 스키마 3절, #160). 해석은 recommend가 맡는다 (recommend #90) |

- `eraIds`: 새 화면은 보내지 않는다. chat은 전환 기간 동안 구버전 화면이 보내는 값을 계속 받는다. 저장된 값은 지우지 않고, recommend에도 계속 넘긴다(검색 함수 v2로 되돌아갈 때 쓴다).
- 배포 순서 (환경마다): ① recommend가 `preferences.countryCodes`를 받도록 배포하고, content가 API-CONTENT-001에서 `countries` 8개국을 돌려주도록 배포한다. 그 환경에서 둘 다 확인한다 → ② chat이 저장·조회·전송을 켠다 → ③ frontend가 `countryCodes`를 보내고 `eraIds`를 보내지 않는다. recommend는 모르는 필드를 거절하므로 chat이 먼저 보내면 추천이 모두 실패하고, content가 `countries`를 돌려주지 않으면 chat이 국가를 검증할 수 없다 (박준우 님, PR #159).

## content

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-CONTENT-001 | v1 | 입력 선택지 | GET | /api/content/v1/catalogs | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "contentTypes": [{ "contentTypeId": "string", "name": "string", "available": true }], "genres": [{ "id": "string", "label": "string", "contentTypeId": "string" }], "otts": [{ "ottProviderId": "string", "label": "string" }], "eras": [{ "id": "string", "label": "string" }], "countries": [{ "code": "string", "label": "string" }], "situations": [{ "id": "string", "label": "string" }], "moods": [{ "id": "string", "label": "string" }] }, "meta": { "requestId": "string" } } | REC_SETUP-001, REC_SETUP-002, REC_SETUP-003, REC_SETUP-005, PERSONA-003, REC-002, REC-003 | SCR-REC_SETUP-002 | 초안 | available=false면 준비 중. `countries`는 선호 국가 선택지 8개를 화면 순서대로 돌려준다: KR 한국, US 미국, JP 일본, CN 중국, GB 영국, FR 프랑스, CA 캐나다, HK 홍콩 (2026-12-08, #157). `eras`는 구버전 화면을 위해 전환 기간에 계속 돌려준다. `contentTypeId`는 `preference_options(kind='CONTENT_TYPE').option_id` UUID이며 채팅 서비스도 ID 검증에 이 API를 호출한다 | catalog.preference_options, catalog.ott_providers |
| API-CONTENT-002 | v1 | 작품 상세 | GET | /api/content/v1/contents/{contentId} | 없음 | contentId: string |  |  |  | 200.0 | 조회 성공 |  | { "data": { "content": { "contentId": "string", "title": "string", "originalTitle": null, "releaseYear": 2026, "contentTypeId": "string", "genreIds": [], "runtimeMinutes": 120, "description": "string", "posterUrl": "string", "backdropUrl": null, "certification": "12", "directors": [{ "personId": "string", "name": "string" }], "cast": [{ "personId": "string", "name": "string", "characterName": null, "profileUrl": null, "isMajorCast": true }], "watchProviders": [{ "ottProviderId": "string", "code": "string", "name": "string", "available": true }], "tagline": null, "genreNames": ["드라마"], "countryCodes": ["KR"], "voteAverage": 8.5, "voteCount": 1200, "numberOfSeasons": null, "numberOfEpisodes": null, "creators": [{ "personId": "string", "name": "string" }], "video": { "site": "YouTube", "key": "string", "name": "string", "type": "Trailer", "url": "https://..." }, "situations": ["string"] } }, "meta": { "requestId": "string" } } | CONTENT-001, CONTENT-003, CONTENT-005, REC-009 | SCR-CONTENT-001 | 초안 | TV는 runtimeMinutes가 null일 수 있다. `video`는 대표 영상 1개이고 없으면 null이다(`type`은 Trailer·Teaser·Clip). `genreNames`는 `catalog.genres`의 TMDB 장르 전체를 한국어 이름으로 주며, 화면 선택지에 있는 장르만 담는 `genreIds`보다 넓다. `countryCodes`는 ISO 3166-1 코드다. `voteAverage`(10점 만점)·`voteCount`는 수집한 외부 평점이고 투표가 0건이면 둘 다 null이다. `numberOfSeasons`·`numberOfEpisodes`·`creators`는 TV에만 값이 있다. `certification`은 영화는 `movie_details`, TV는 `tv_series_details`에서 읽는다. `cast`는 크레딧 순서다. `contentTypeId`는 `contents.content_type` 코드가 아니라 `(kind='CONTENT_TYPE', code=contents.content_type)` 선택지의 `option_id` UUID다. `situations`는 그 작품을 보기 좋은 상황을 적은 문장 배열이다(ureka-docs#133, kdt-ureka/ureka-content#73으로 2026-12-10 구현 병합). `rag.content_search_documents.situations`의 값을 고치지 않고 저장된 순서대로 모두 준다(작품당 1~3개). 배열 안의 NULL 원소는 건너뛰고 나머지 순서는 그대로 둔다. 문서가 여러 판이면 생성이 끝난(`generation_status='completed'`) 문서 가운데 `document_version`이 가장 큰 판의 값을 준다. 값이 없거나 생성이 끝난 문서가 없으면 빈 배열이고 `null`은 주지 않는다. 추천 검색용으로 AI가 미리 만든 문장이며 사람이 하나씩 검수한 값은 아니다. 화면에 몇 개를, 어느 것을 보여 줄지는 화면이 정한다 | catalog.contents, catalog.preference_options, catalog.movie_details, catalog.tv_series_details, catalog.content_genres, catalog.preference_option_genres, catalog.content_credits, catalog.people, catalog.content_ott_availability, catalog.ott_providers, catalog.genres, catalog.content_countries, rag.content_search_documents |
| API-CONTENT-003 | v1 | 통합 검색 | GET | /api/content/v1/search | 없음 |  | q: string<br>type?: all \| content \| actor \| director<br>limit?: number<br>cursor?: string |  |  | 200.0 | 검색 성공 |  | { "data": { "items": [{ "type": "CONTENT", "id": "string", "title": "string" }, { "type": "ACTOR", "id": "string", "name": "string" }], "nextCursor": null }, "meta": { "requestId": "string" } } | SEARCH-001, SEARCH-003 | SCR-SEARCH-001 | 초안 | 인기 검색어 집계(ureka-docs#192): 성공한 검색 가운데 `type`이 `all`이고 `cursor`가 없는 요청만 1회로 센다. `type`을 보내지 않으면 `all`로 본다. `type`이 `content`·`actor`·`director`인 요청과 다음 페이지 요청은 세지 않는다. 화면이 제목으로 작품을 찾으려고 부를 때는 `type=content`를 보내고, 사용자가 검색했을 때는 `type=all`을 먼저 부른다 | catalog.contents, catalog.people, catalog.content_credits, catalog.search_daily_counts |
| API-CONTENT-004 | v1 | 최근 검색어 저장 | POST | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "query": "string" } | 200.0 | 저장 성공 |  | { "data": { "items": [{ "recentSearchId": "string", "query": "string", "searchedAt": "string" }] }, "meta": { "requestId": "string" } } | SEARCH-002 | SCR-SEARCH-001 | 초안 | 최대 3개 | catalog.recent_searches |
| API-CONTENT-005 | v1 | 최근 검색어 조회 | GET | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [] }, "meta": { "requestId": "string" } } | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-006 | v1 | 최근 검색어 삭제 | DELETE | /api/content/v1/users/me/recent-searches/{recentSearchId} | 회원 | recentSearchId: string |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-007 | v1 | 최근 검색어 전체 삭제 | DELETE | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-008 | v1 | 인기 검색어 | GET | /api/content/v1/popular-searches | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "rank": 1, "query": "string" }], "updatedAt": "string" }, "meta": { "requestId": "string" } } | SEARCH-003 | SCR-SEARCH-001 | 초안 | 일 단위 집계. 오늘(KST) 횟수가 많은 순서로 최대 10개다. 어떤 검색을 세는지는 API-CONTENT-003의 비고를 따른다(ureka-docs#192) | catalog.search_daily_counts |
| API-CONTENT-009 | v1 | 인물 연관 작품 | GET | /api/content/v1/people/{personId}/contents | 없음 | personId: string | limit?: number<br>cursor?: string |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [], "nextCursor": null }, "meta": { "requestId": "string" } } | SEARCH-001 | SCR-SEARCH-001 | 초안 |  | catalog.content_credits, catalog.contents |
| API-CONTENT-010 | v1 | 인기 작품 TOP 10 | GET | /api/content/v1/top-contents | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "rank": 1, "content": { "contentId": "string", "title": "string", "originalTitle": null, "releaseYear": 2026, "contentTypeId": "string", "genreIds": [], "runtimeMinutes": 120, "description": "string", "posterUrl": null, "certification": null } }] }, "meta": { "requestId": "string" } } | HOME-002 | SCR-HOME-002 | 초안 | 임시 기준이다. `catalog.contents.popularity`가 높은 순으로 최대 10편이고, 같으면 `content_id` 순이다. 검색 제외(`is_searchable=false`, `manual_hidden`, `policy_excluded`) 작품과 성인물(`is_adult=true`)은 넣지 않는다. 작품이 없으면 `items`는 빈 배열이다. 조회는 DB 실행 시간 제한(2초)이 있고, 넘으면 오류 대신 빈 배열로 200을 준다. OTT별 구분은 없다 | catalog.contents, catalog.preference_options, catalog.movie_details, catalog.content_genres, catalog.preference_option_genres |
| API-CONTENT-011 | v1 | 비슷한 작품 | GET | /api/content/v1/contents/{contentId}/similar | 없음 | contentId: string |  |  |  | 200.0 | 조회 성공 | 404 COMMON_NOT_FOUND | { "data": { "items": [{ "contentId": "string", "title": "string", "originalTitle": null, "releaseYear": 2026, "contentTypeId": "string", "genreIds": [], "runtimeMinutes": 120, "description": "string", "posterUrl": null, "certification": null }] }, "meta": { "requestId": "string" } } | CONTENT-006 | SCR-CONTENT-001 | 초안 | 임시 기준이다. 기준 작품과 `catalog.content_genres`의 장르가 많이 겹치는 순으로 최대 6편이고, 같으면 `popularity`가 높은 순, 그다음 `content_id` 순이다. 기준 작품 자신과 검색 제외 작품, 성인물(`is_adult=true`)은 넣지 않는다. 비슷한 작품이 없으면 `items`는 빈 배열이다. 조회는 DB 실행 시간 제한(2초)이 있고, 넘으면 오류 대신 빈 배열로 200을 준다. 없는 작품이면 404다 | catalog.contents, catalog.content_genres, catalog.preference_options, catalog.movie_details, catalog.tv_series_details, catalog.preference_option_genres |
| API-CONTENT-012 | v1 | 내 작품 별점·한줄평 저장·수정 | PUT | /api/content/v1/contents/{contentId}/my-rating | 회원 | contentId: UUID | | Authorization: Bearer {토큰} | { "rating": 4.5, "reviewText": "선택 한줄평" } | 200 | 저장·수정 성공 | | [상세 계약](회원별_작품_별점_계약.md) | EVAL-002 | SCR-EVAL-001 | 구현 전 계약 | 최초 저장은 본인 추천 클릭 확인 | catalog.member_content_ratings |
| API-CONTENT-013 | v1 | 내 평가 목록 | GET | /api/content/v1/users/me/ratings | 회원 | | sort?: string, page?: integer | Authorization: Bearer {토큰} | | 200 | 조회 성공 | | [상세 계약](회원별_작품_별점_계약.md) | EVAL-002 | SCR-EVAL-001 | 구현 전 계약 | 4종 정렬, 5건 단위, 본인 한줄평 포함 | catalog.member_content_ratings |
| API-CONTENT-014 | v1 | 내 평가 가능 작품 | GET | /api/content/v1/users/me/rating-eligible-contents | 회원 | | cursor?: string | Authorization: Bearer {토큰} | | 200 | 조회 성공 | | [상세 계약](회원별_작품_별점_계약.md) | EVAL-002 | SCR-EVAL-001 | 구현 전 계약 | 존재하는 미평가 작품만 표시 | catalog.member_content_ratings |
| API-CONTENT-015 | v1 | 상세 보기 기록 | POST | /api/content/v1/contents/{contentId}/detail-views | 회원 | contentId: UUID | | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "screen": "HOME" } | 204 | 기록 성공 | | | | SCR-CONTENT-001 | 구현 | screen은 상세를 열기 직전의 화면이며 HOME·SEARCH·CONTENT_DETAIL·RECOMMENDATION·DISCOVER·ARTICLE·SHORTS·DIRECT(DISCOVER·ARTICLE·SHORTS는 구현 전). guest는 403. 화면은 실패해도 다시 보내지 않는다. [상세 계약](회원별_클릭_취향_계약.md) | catalog.member_preference_events |

## admin

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-OPS-001 | v1 | 알림 목록 | GET | /api/admin/v1/alerts | 관리자 |  | detectionStatus?: string<br>reviewStatus?: string<br>feature?: string<br>limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "alertId": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "UNREVIEWED", "incidentId": null, "firedAt": "string", "resolvedAt": null, "title": "string", "lastUpdatedAt": "string" }], "nextCursor": null, "counts": { "total": 0, "unreviewed": 0, "inReview": 0, "reviewed": 0, "unknownSignal": 0, "oldestUnreviewedAt": null } }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 | `reviewStatus`는 `UNREVIEWED` `IN_REVIEW` `REVIEWED`. `counts`는 전체 알림 기준이고 거르는 조건과 상관없다 | ops.alerts |
| API-OPS-002 | v1 | 알림 상세 | GET | /api/admin/v1/alerts/{alertId} | 관리자 | alertId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "alert": { "alertId": "string", "fingerprint": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "UNREVIEWED", "reason": null, "incidentId": null, "firedAt": "string", "resolvedAt": null, "title": "string", "environment": "string", "evidenceSummary": "string", "lastUpdatedAt": "string", "reviewer": null } }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 | `reviewer`는 확인한 관리자의 아이디. 아직 아무도 확인하지 않았으면 null | ops.alerts |
| API-OPS-003 | v1 | 알림 확인 처리 | PATCH | /api/admin/v1/alerts/{alertId}/review | 관리자 | alertId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | 확인 시작: { "status": "IN_REVIEW" }<br>확인 완료: { "status": "REVIEWED", "reason": "string" } | 200.0 | 처리 성공 |  | { "data": { "alert": { "alertId": "string", "reviewStatus": "REVIEWED", "reason": "string", "incidentId": null } }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 | `status`는 `IN_REVIEW`(확인 시작, 미확인일 때만, `reason` 선택) 또는 `REVIEWED`(확인 완료, `reason` 필수). 응답의 `reviewStatus`는 보낸 `status`와 같다 | ops.alerts |
| API-OPS-003 | v1 |  |  |  |  |  |  |  |  | 409.0 | 처리할 수 없는 상태 |  | { "error": { "code": "ADMIN_ALERT_REVIEW_INVALID", "message": "처리할 수 없는 상태입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-004 | v1 | 알림·장애 연결 | PUT | /api/admin/v1/alerts/{alertId}/incident | 관리자 | alertId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "incidentId": "string" } | 200.0 | 연결 성공 |  | { "data": { "alert": { "alertId": "string", "incidentId": "string" } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.alerts, ops.incident_timeline |
| API-OPS-004 | v1 |  |  |  |  |  |  |  |  | 409.0 | 이미 연결됨 |  | { "error": { "code": "ADMIN_ALERT_ALREADY_LINKED", "message": "이미 연결된 알림입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-006 | v1 | 장애 목록 | GET | /api/admin/v1/incidents | 관리자 |  | status?: string<br>limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "incidentId": "string", "title": "string", "status": "CHECKING", "occurredAt": "string", "recoveredAt": null, "features": [], "createdAt": "string", "updatedAt": "string", "linkedAlertCount": 0, "linkedAlertsResolved": false }], "nextCursor": null, "counts": { "total": 0, "checking": 0, "responding": 0, "recovered": 0 } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 | `linkedAlertsResolved`는 진행 중인 장애인데 연결 알림이 모두 꺼졌으면 true. `counts`는 전체 장애 기준 | ops.incidents, ops.incident_features, ops.alerts |
| API-OPS-007 | v1 | 장애 등록 | POST | /api/admin/v1/incidents | 관리자 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "title": "string", "features": [], "impact": "string", "occurredAt": "string", "alertIds?": [], "userNotice?": { "message": "string", "active": true, "status?": "ACTIVE" }, "expectedRecoveryAt": null } | 201.0 | 등록 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "CHECKING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [], "noticeStatus": "ACTIVE", "createdAt": "string", "updatedAt": "string", "recoveryNote": null, "alerts": [{ "alertId": "string", "title": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "IN_REVIEW", "firedAt": "string", "resolvedAt": null }], "timeline": [{ "entryId": "string", "type": "NOTE", "author": "string", "text": "string", "createdAt": "string" }] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 | `userNotice.status`는 사용자 안내 현황 `UNKNOWN` `NONE` `ACTIVE` `ENDED`. 안 보내면 `active`로 정한다. `ACTIVE`면 공지 배너가 뜬다(API-OPS-013) | ops.incidents, ops.incident_features, ops.incident_timeline, ops.alerts, ops.idempotency_keys |
| API-OPS-008 | v1 | 장애 상세 | GET | /api/admin/v1/incidents/{incidentId} | 관리자 | incidentId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "CHECKING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [], "noticeStatus": "ACTIVE", "createdAt": "string", "updatedAt": "string", "recoveryNote": null, "alerts": [{ "alertId": "string", "title": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "IN_REVIEW", "firedAt": "string", "resolvedAt": null }], "timeline": [{ "entryId": "string", "type": "NOTE", "author": "string", "text": "string", "createdAt": "string" }] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 | `timeline[].type`은 `NOTE` `STATUS` `EDIT` `LINK`. `author`는 그 일을 한 관리자의 아이디 | ops.incidents, ops.incident_features, ops.incident_timeline, ops.alerts |
| API-OPS-009 | v1 | 장애 수정 | PATCH | /api/admin/v1/incidents/{incidentId} | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | 수정 필드 1개 이상 | 200.0 | 수정 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "RESPONDING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [], "noticeStatus": "ACTIVE", "createdAt": "string", "updatedAt": "string", "recoveryNote": null, "alerts": [{ "alertId": "string", "title": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "IN_REVIEW", "firedAt": "string", "resolvedAt": null }], "timeline": [{ "entryId": "string", "type": "NOTE", "author": "string", "text": "string", "createdAt": "string" }] } }, "meta": { "requestId": "string" } } | ADMIN-002, ADMIN-003 | SCR-ADMIN-001 | 초안 | `userNotice.status`는 API-OPS-007과 같다 | ops.incidents, ops.incident_features, ops.incident_timeline |
| API-OPS-009 | v1 |  |  |  |  |  |  |  |  | 409.0 | 종료된 장애 |  | { "error": { "code": "ADMIN_INCIDENT_CLOSED", "message": "종료된 장애입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-010 | v1 | 대응 상황 변경 | PATCH | /api/admin/v1/incidents/{incidentId}/status | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "status": "string", "note?": "string" } | 200.0 | 변경 성공 |  | { "data": { "incident": { "incidentId": "string", "status": "RESPONDING", "notes": [] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_timeline |
| API-OPS-011 | v1 | 복구 확인 | POST | /api/admin/v1/incidents/{incidentId}/recovery | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "recoveredAt": "string", "note": "string", "noticeStatus?": "ENDED" } | 200.0 | 처리 성공 |  | { "data": { "incident": { "incidentId": "string", "status": "RECOVERED", "recoveredAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-003 | SCR-ADMIN-001 | 초안 | `noticeStatus`는 `UNKNOWN` `NONE` `ENDED`. 안 보내면 안내 중이던 것만 안내 종료로 바뀐다. `ACTIVE`는 400으로 거절한다 | ops.incidents, ops.incident_timeline |
| API-OPS-012 | v1 | 조치 메모 | POST | /api/admin/v1/incidents/{incidentId}/notes | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "text": "string" } | 201.0 | 등록 성공 |  | { "data": { "note": { "noteId": "string", "text": "string", "createdAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incident_timeline |
| API-OPS-013 | v1 | 공개 장애 공지 | GET | /api/admin/v1/public-notice | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "notice": { "message": "string", "updatedAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-003 | 공통 | 초안 | 공지가 없으면 notice null | ops.incidents |
| API-OPS-013 | v1 |  |  |  |  |  |  |  |  |  | 프론트 조회 실패 |  | 프론트가 배너만 숨김 |  |  |  | IP 제한 제외 |  |

### 관리자 화면 (2026-12-10, 구현 전 계약)

피그마 "관리자 콘솔" 화면에 맞춰 정했다. 관리자 기능은 이 범위로 끝낸다. 회원 정지와 작품 관리는 만들지 않는다.

| 묶음 | API | 서비스 | 구현 |
|---|---|---|---|
| 장애 대응 | API-OPS-001~013 | ops | 006·007·008·009·013은 배포돼 있다. 나머지와 아래 "더한 칸"은 구현 전 |
| 관리자 로그인·계정 | API-AUTH-016~022 | auth | 구현 전 |
| 회원 목록 (보기만) | API-AUTH-023 | auth | 구현 전 |

장애 대응 API에 더한 칸(기존 칸은 그대로다):

| API | 더한 칸 |
|---|---|
| API-OPS-001 | `items[].title`, `items[].lastUpdatedAt`, `counts` |
| API-OPS-002 | `title`, `environment`, `evidenceSummary`, `lastUpdatedAt`, `reviewer` |
| API-OPS-003 | 요청 `status`에 `IN_REVIEW` |
| API-OPS-006 | `items[].features`, `createdAt`, `updatedAt`, `linkedAlertCount`, `linkedAlertsResolved`, `counts` |
| API-OPS-007·009 | 요청 `userNotice.status` |
| API-OPS-008 (007·009 응답도 같다) | `noticeStatus`, `createdAt`, `updatedAt`, `recoveryNote`, `alerts[]`, `timeline[]` |
| API-OPS-011 | 요청 `noticeStatus` |

규칙:

| 항목 | 규칙 |
|---|---|
| 관리자 계정 | 회원과 따로인 관리자 전용 계정이다. 아이디·이름·비밀번호만 있다. 이메일·닉네임은 없다. 아이디 규칙은 회원과 같다(영문 소문자·숫자 4~20자) |
| 역할 | `ADMIN`(관리자), `SUPER_ADMIN`(슈퍼관리자). 슈퍼관리자만 관리자 계정을 만들고 끄고 지운다 |
| 첫 슈퍼관리자 | API도 화면도 없다. DB에 직접 한 번 넣는다. 그 뒤 계정은 슈퍼관리자가 화면에서 만든다 |
| 회원과 분리 | 관리자 계정은 일반 로그인(API-AUTH-007)이 안 되고 회원 목록·회원 수에 들어가지 않는다. 회원 계정은 관리자 로그인(API-AUTH-016)이 안 된다. 회원 토큰과 회원 로그인은 바뀌지 않는다 |
| 세션 | 재발급(API-AUTH-002)과 로그아웃(API-AUTH-008)은 회원과 같은 API를 쓴다. 리프레시 쿠키를 같이 써서 한 브라우저에 세션은 하나다. 관리자로 로그인하면 같은 브라우저의 회원 로그인은 풀리고, 반대도 같다 |
| 첫 로그인 | `passwordChangeRequired`가 true면 화면은 반드시 비밀번호 변경 화면으로 보낸다. 서버가 다른 API를 막지는 않는다 |
| 누가 했는지 | 알림의 `reviewer`와 변경 이력의 `author`는 관리자 아이디다. 관리자 토큰의 `username`을 ops가 기록에 같이 저장한다([JWT 계약](JWT_actor_계약_v1.0.md) 3절). 이 규칙 전에 남긴 기록에는 계정 번호가 들어 있다 |
| 알림 확인 상태 | `UNREVIEWED`(미확인) → `IN_REVIEW`(확인 중) → `REVIEWED`(확인 완료). 목록 필터와 응답 모두 이 값을 쓴다 |
| 사용자 안내 현황 | `UNKNOWN`(모름), `NONE`(안내 안 함), `ACTIVE`(안내 중), `ENDED`(안내 종료). `ACTIVE`인 장애의 문구가 사용자 화면 배너로 나간다(ADMIN-003) |
| DB | auth 계정 표에 계정 종류·이름·비밀번호 변경 필요·마지막 로그인 칸과 `DISABLED` 상태, 역할에 `SUPER_ADMIN`이 필요하다. ERD 반영은 auth 구현(auth#35)과 같이 올린다. ops DB는 바뀌지 않는다 |

회원 목록 화면은 피그마에 없다. 아래는 예시이고 확정이 아니다.

![회원 목록 예시](images/admin/admin-members.png)

## internal

| API ID | 버전 | 호출 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| INT-REC-001 | v1 | chat → 추천 | POST | /internal/v1/recommendations | 내부망 | | | X-Request-Id, X-Internal-Token | recommend-rag-v1: requestKind/query/preferences/conditions/finalOverrides/previousInterpretation/previousConditionNoticeCode(선택)/excludedContentIds/watchedContentIds(선택)/clickPreference(선택)/person(선택)/deadlineAt/targetCount | 200 | 추천 상담 결과 | | responseType/recommendations/notice/messageCode/shortage/aiGenerated/interpretation/metadata | REC-001, REC-004, REC-005 | | 확정 | [상세 계약](../architecture/02-chat-AI-오케스트레이션.md). rag-v1 직접 전환, search-v2 병행 없음. 일반 대화AI 없음. | 사용자 기록 DB 없음 |
| INT-REC-002 | v1 | 구 chat → 추천 | POST | /internal/v1/persona-profiles | 내부망 |  |  |  |  |  | 구 계약 |  |  | REC_SETUP-006 |  | 대체됨 | 2026-11-08 이후 신규 호출 금지. 페르소나 생성은 chat 내부 외부 AI 어댑터가 담당. 외부 API-CHAT-005는 유지 | 없음 |
| INT-CONTENT-001 | v1 | 추천 → content_db | DB 함수 | rag.search_contents_v1(p_query_embedding, p_spec) | 전용 DB 역할 |  |  |  | { "p_query_embedding": "vector(1024)", "p_spec": { "contract_version": "rag-search-v1", "mapping_version": "string", "policy_version": "string", "filter_groups": [], "release_date_ranges": [{ "from": "2020-01-01", "to": "2029-12-31" }], "ott_provider_ids": [], "excluded_content_ids": [], "region": "KR", "offer_type": "flatrate", "candidate_limit": 20 } } | 결과 | 검색 성공 |  | { "contract_version": "rag-search-v1", "status": "OK", "items": [{ "content_id": "uuid", "media_type": "movie", "semantic_score": 0.9, "final_score": 0.9 }], "metadata": {} } | REC-001, REC-005 |  | 초안 | HTTP API가 아니다. 상세는 [ERD v1.1 검색 함수 정의서](../db/erd-v1.1/02_검색함수_인터페이스_정의서.md)를 따른다 | rag.content_embeddings, rag.content_search_documents, rag.rerank_policies, catalog.contents, catalog.content_ott_availability |
| INT-CONTENT-002 | v1 | chat → content | GET | /internal/v1/contents | 내부망 |  | contentIds: string[]<br>ottProviderIds?: string[] | X-Request-Id: {값}<br>X-Internal-Token: {토큰} |  | 200.0 | 조회 성공 |  | { "items": [{ "content": {}, "watchProviders": [], "externalRating": null }] } | REC-005 |  | 초안 | 없는 ID는 제외. content는 API-CONTENT-002의 출연진 배역, 프로필, TV 등급을 포함한다 | catalog.contents, catalog.movie_details, catalog.tv_series_details, catalog.content_genres, catalog.content_credits, catalog.people, catalog.content_ott_availability, catalog.ott_providers |
| INT-CONTENT-003 | v1 | chat → content | GET | /internal/v1/contents/{contentId}/watch-links/{ottProviderId} | 내부망 | contentId: string<br>ottProviderId: string |  | X-Request-Id: {값}<br>X-Internal-Token: {토큰} |  | 200.0 | 조회 성공 |  | { "contentId": "string", "ottProviderId": "string", "targetUrl": "string" } | REC-009 |  | 초안 | 링크 없음 404 | catalog.content_ott_availability, catalog.ott_providers |
| INT-CONTENT-004 | v1 | chat → content | POST | /internal/v1/users/{userId}/preference-events | 내부망 | userId: UUID | | X-Request-Id: {값}<br>X-Internal-Token: {토큰}<br>Content-Type: application/json | { "eventId": "string", "contentId": "uuid", "action": "WATCH_CLICK", "screen": "CONTENT_DETAIL", "occurredAt": "string" } | 204 | 기록 성공. 중복 보러 가기·관심 없음 알림 포함 | | | | | 구현 | 보러 가기·관심 없음 저장 성공 뒤 chat이 한 번 보낸다. 관심 없음이 우선하여 기존 보러 가기 줄을 지우고 이후 보러 가기는 저장하지 않는다. 실패해도 chat 요청은 성공. [상세 계약](회원별_클릭_취향_계약.md) | catalog.member_preference_events |
| INT-CONTENT-005 | v1 | chat → content | GET | /internal/v1/users/{userId}/click-preference | 내부망 | userId: UUID | | X-Request-Id: {값}<br>X-Internal-Token: {토큰} | | 200 | 조회 성공 | | { "version": "click-pref-v1", "clicks": [{ "contentId": "uuid", "weight": 3 }], "ignoredContentIds": [], "computedAt": "string" } | | | 구현 | 채팅 추천(API-CHAT-014)에서만 부른다. 제한 시간은 500ms(출발값)와 남은 기한 중 짧은 쪽. 실패·초과·형식 오류면 온보딩 취향만 쓰고, 두 배열이 모두 비면 생략한다. [상세 계약](회원별_클릭_취향_계약.md) | catalog.member_preference_events |
| INT-CONTENT-006 | v1 | agent → content | GET | /internal/v1/people | 내부망 | | personIds: string[] | X-Request-Id: {값}<br>X-Internal-Token: {토큰} | | 200 | 조회 성공 | | { "items": [{ "personId": "string", "name": "string", "keywordEligible": true, "directedMovieCount": 3 }] } | | | 초안 | 체류시간 Agent의 새 서비스(ureka-agent)가 누른 인물의 이름을 얻을 때 부른다. personIds는 1~20개. 없는 ID는 제외. name은 API-CONTENT-002의 인물 이름과 같다. keywordEligible은 영화 감독·출연자 또는 TV 출연자로 한 편 이상 등록된 인물이면 true. directedMovieCount(2026-12-14, #191, 구현 전)는 검색 가능한 영화 연출작 수이며 같은 시리즈는 1편으로 세고, 없으면 0. [상세 계약](체류시간_agent_계약_초안.md) | catalog.people, catalog.content_credits |
| INT-AGENT-001 | v1 | chat → agent | POST | /internal/v1/dwell-judgments | 내부망 | | | X-Request-Id: {값}<br>X-Internal-Token: {토큰}<br>Content-Type: application/json | { "openedContents": [{ "contentId": "uuid", "source": "SEARCH", "personId": null }], "clickedPeople": [{ "personId": "123", "count": 2 }], "searchCount": 0 } | 200 | 판단 완료. 판단을 마치지 못한 경우 포함 | | { "action": "RECOMMEND", "keyword": { "type": "PERSON", "name": "string", "personId": "123" }, "alternatives?": [{ "type": "GENRE", "name": "string" }], "reasonCode": "JUDGED", "metadata": { "promptVersion": "string", "modelVersion": "string", "execution": { "attempts": 1, "latencyMs": 0, "inputTokens": 0, "outputTokens": 0 } } } | | | 구현 | 체류시간 Agent의 개입 여부와 키워드 판단. 유효한 요청인데 판단을 마치지 못하면 200과 action NONE이고 이유는 reasonCode에 담는다. 잘못된 요청은 400, 내부 인증 실패는 401. chat은 최대 5초를 기다린다. [상세 계약](체류시간_agent_계약_초안.md) | 없음 |
| INT-CHAT-001 | v1 | content → chat | GET | /internal/v1/actors/{actorId}/contents/{contentId}/rating-eligibility | 내부망 | actorId: UUID, contentId: UUID | | X-Request-Id, X-Internal-Token | | 200 | 자격 조회 성공 | | { "eligible": true } | EVAL-002 | | 구현 전 계약 | [상세](회원별_작품_별점_계약.md) | chat.recommendation_watch_clicks |
| INT-CHAT-002 | v1 | content → chat | GET | /internal/v1/actors/{actorId}/rating-eligible-contents | 내부망 | actorId: UUID | cursor?: string | X-Request-Id, X-Internal-Token | | 200 | 후보 목록 조회 | | [상세 계약](회원별_작품_별점_계약.md) | EVAL-002 | | 구현 전 계약 | 최대 20건, 클릭 최신순 | chat.recommendation_watch_clicks |
| INT-USER-001 | v1 | auth → chat·content·ops | PUT | /internal/v1/subject-cleanups/{cleanupRequestId} | 내부망 | cleanupRequestId: string |  | Content-Type: application/json<br>X-Request-Id: {값}<br>X-Internal-Token: {토큰} | { "subjectKind": "MEMBER", "subjectId": "string", "actorId": "string" } | 204.0 | 정리 완료 |  |  | MYPAGE-007 |  | 초안 | 같은 ID로 재시도 가능. subjectId는 회원 user_id·비회원 actor_id, actorId는 항상 actor_id ([JWT_actor_계약_v1.0.md](JWT_actor_계약_v1.0.md) 8절) | chat.subject_cleanup_receipts, catalog.subject_cleanup_receipts, ops.subject_cleanup_receipts, 서비스별 사용자 데이터 |
| API-OPS-005 | v1 | Alertmanager → admin | POST | /internal/v1/alerts | 내부망 |  |  | Content-Type: application/json | Alertmanager webhook | 202.0 | 수신 성공 |  | { "received": true } | ADMIN-001 |  | 초안 | 같은 fingerprint는 감지 상태만 갱신하고 확인·장애 연결은 바꾸지 않는다. 기능은 알림의 `feature` 라벨로 정하고, 없으면 서비스 이름으로 고른다(recommend → SYSTEM_REC, content → SEARCH, chat → SYSTEM_CHAT). 기능을 정할 수 없는 알림은 저장하지 않는다 | ops.alerts |

## 미결정 사항

| No | 항목 | 현재 기준 | 영향 API | 결정 필요 내용 | 상태 |
|---|---|---|---|---|---|
| 1.0 | 장르 추천 한도 | 회원 일일 10회 | API-CHAT-008, API-CHAT-016 | 실제 비용과 이용량 확인 | 임시 |
| 2.0 | AI 수집 데이터 | 최종 영화·TV CSV를 적재한다 | API-CONTENT-001, API-CONTENT-002, INT-CONTENT-001 | 없음 | 확정 |
| 3.0 | chat → 추천 시간 제한 | 전체 p95 5초는 측정 목표, 전체 처리 기한 15초. 단계별 값은 남은 기한 내 적용 | INT-REC-001 | 시간 제한 값 | 대기 |
| 4.0 | 추천 스트리밍 | JSON 1회 | INT-REC-001 | 토큰 단위 전송 시점 | 대기 |
| 5.0 | 관리자 계정 발급 | 관리자 전용 계정. 슈퍼관리자가 화면에서 만든다. 첫 슈퍼관리자는 DB에 직접 넣는다 | API-AUTH-016~022, API-OPS-001~013 | 없음 | 확정 (2026-12-10) |
| 6.0 | 관리자 IP 제한 | 미적용 | /api/admin | 적용 여부 | 대기 |
| 7.0 | 내부 토큰 제거 시점 | 최종 기준은 토큰 없음 | internal 탭 전체 | EKS에서 NetworkPolicy 적용과 차단 테스트 후 코드에서 X-Internal-Token 제거 | 작업 순서 확정 |
| 8.0 | 실패 한도 | 접수 시 차감, 실패해도 반환하지 않음 | API-CHAT-008, API-CHAT-014~016 | 없음 | 확정 |
| 9.0 | 장르 추천 한도 | 채팅과 별도 계산, usage_kind 추가 | API-CHAT-008, API-CHAT-016 | 없음 | 확정 |
| 10.0 | 대화·페르소나 삭제 | 사용자는 대화만 삭제, 페르소나 삭제 없음 | API-CHAT-007 | 없음 | 확정 |
| 11.0 | 선택 장르 최소 개수 | 커스텀 생성·취향 수정 0개 이상, 시스템 장르 추천 3개 이상 | API-CHAT-005, API-CHAT-006, API-CHAT-008 | 없음 (시스템 추천은 2026-11-06 후속 결정) | 확정 |
| 12.0 | 시대 선택 | 선택 기능 유지, 공개일 조건으로 추천 검색에 적용 | API-CONTENT-001, API-CHAT-002, API-CHAT-005, API-CHAT-006, INT-CONTENT-001 | 없음 | 확정 |
| 13.0 | OTT 목록 | 화면 8개 유지. 수집 5개는 넷플릭스, 티빙, 왓챠, 웨이브, 디즈니+ | API-CONTENT-001, API-CHAT-003 | 실제 TMDB ID 검증 | 확정 |
| 14.0 | 인기 검색어 | catalog.search_daily_counts로 일별 집계 | API-CONTENT-003, API-CONTENT-008 | 없음 | 확정 |
| 15.0 | Alertmanager 인증 | 토큰 없음, ops.service_credentials 삭제 | API-OPS-005 | 없음 | 확정 |
| 16.0 | 작품 범위 | 영화와 TV 시리즈 적재. 시즌·회차 추천 제외. `media_type`은 movie/tv 구조 유형, `content_type`은 화면 작품 분류로 독립 관리하며 API `contentTypeId`는 해당 CONTENT_TYPE 선택지 UUID | API-CONTENT-001~003, API-CONTENT-009, INT-CONTENT-001 | 콘텐츠 유형별 검색 predicate는 별도 확정 | 확정 |
| 17.0 | 탈퇴 처리 | 계정 잠금 후 서비스별 비동기 재시도, API-AUTH-009는 202 | API-AUTH-009, INT-USER-001 | 없음 | 확정 |
| 18.0 | 성인물 추천 노출 | is_adult=true는 항상 추천 제외, 19세 등급 기본 포함 | INT-REC-001 | content 공개 탐색 정책은 별도 범위, 추천 검색 구현 인계 필요. 공개 탐색 중 API-CONTENT-010·011은 is_adult 제외(2026-11-26), 통합 검색·작품 상세는 미정 | 추천 정책 확정 (2026-11-16 박준우(AI)) |

## 2026-11-16 A안 후속 결정

추천 상담·조건 우선순위·0건/부족/대체 및 제목찾기 미지원은 [현행 오케스트레이션](../architecture/02-chat-AI-오케스트레이션.md)을 따른다. 기존 INT-REC-001 검색 응답은 이전 이미지의 이력이며 새 rag-v1 배포와 병행하지 않는다. 공통 필드 타입/분기 규칙은 [공통 스키마](recommend-rag-v1_공통스키마.md)를 따른다. 일반 대화AI는 제거하고 외부 메시지·카드·SSE 형식과 접수 후 차감은 유지한다.

### chat 유료 호출 보호

- API-CHAT-008·014에 유효한 비회원 토큰으로 요청하면 DB 접근·멱등 재생·접수·차감·외부 호출 전에 HTTP 403 JSON `CHAT_LOGIN_REQUIRED`와 “추천을 이용하려면 로그인해 주세요.”를 반환한다. 채팅 SSE는 시작하지 않는다. 일반 회원 권한 오류에는 `AUTH_FORBIDDEN`을 사용한다.
- 회원 개인 한도는 KST 일일 채팅 30회, 장르 추천 10회다. 회원의 멱등 재전송은 다시 차감하지 않으며 커밋 후에는 환급하지 않는다. API-CHAT-005 페르소나 생성은 회원 전용이다. 기존 비회원 공유 상한은 [chat #52](https://github.com/kdt-ureka/ureka-chat/pull/52)의 구현 이력이다.
- 긴급 중단은 API-CHAT-005(유료 생성만)·008·014와 대기 중인 chat worker에 적용한다. 신규 유료 호출 직전에 공유 상태를 검사하고, 이미 시작된 공급자 작업은 완료할 수 있다. 이미 접수된 채팅이 차단되면 기존 SSE 오류 및 상태 조회 경로로 실패를 전달하며 커밋된 차감은 유지한다.

| HTTP | 오류 코드 | 상황 |
|---|---|---|
| 429 | `CHAT_DAILY_LIMIT_EXCEEDED` | 개인 일일 한도 초과 |
| 403 | `CHAT_LOGIN_REQUIRED` | 유효한 비회원 토큰으로 API-CHAT-008·014 요청 |
| 503 | `CHAT_PAID_CALLS_PAUSED` | 긴급 중단 상태에서 신규 유료 호출 차단 |
| 503 | `CHAT_PAID_CALL_STORE_UNAVAILABLE` | 공용 긴급 중단 상태를 확인할 수 없어 신규 호출 차단 |
