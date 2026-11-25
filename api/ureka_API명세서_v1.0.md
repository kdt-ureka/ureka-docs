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
| 인증 | 회원 | 회원 토큰이 필수다. 유효한 비회원 토큰으로 접근하면 403 `AUTH_FORBIDDEN`을 반환한다. | 프로필 수정·추천 |  |  |
| 인증 | 선택 | 회원 또는 비회원 토큰이 필요하다. | 보러 가기 기록 |  |  |
| 인증 | 관리자 | 회원 토큰의 roles에 ADMIN이 있어야 한다. ([JWT_actor_계약_v1.0.md](JWT_actor_계약_v1.0.md) 4절) | 상황판 |  |  |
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
| API-AUTH-003 | v1 | 아이디·닉네임 확인 | GET | /api/auth/v1/account-availability | 없음 |  | field: USERNAME \| NICKNAME<br>value: string |  |  | 200.0 | 확인 성공 |  | { "data": { "field": "USERNAME", "available": true }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 |  | auth.accounts |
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
| API-AUTH-007 | v1 | 로그인 | POST | /api/auth/v1/login | 없음 |  |  | Content-Type: application/json | { "loginId": "string", "password": "string" } | 200.0 | 로그인 성공 | Set-Cookie: refreshToken={토큰}; HttpOnly; SameSite=Lax | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" }, "accessToken": "string", "expiresAt": "string", "nextPath": "/" }, "meta": { "requestId": "string" } } | AUTH-002 | SCR-AUTH-001 | 초안 | 이전 화면이 있으면 프론트가 우선 복귀 | auth.accounts, auth.actors, Redis 리프레시 토큰 |
| API-AUTH-007 | v1 |  |  |  |  |  |  |  |  | 401.0 | 아이디·이메일 또는 비밀번호 불일치 |  | { "error": { "code": "AUTH_INVALID_CREDENTIALS", "message": "로그인 정보를 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-008 | v1 | 로그아웃 | POST | /api/auth/v1/logout | 쿠키 |  |  | Cookie?: refreshToken={토큰}<br>Authorization?: Bearer {토큰} |  | 204.0 | 로그아웃 성공 | Set-Cookie: refreshToken=; Max-Age=0 |  | MYPAGE-006 | SCR-MYPAGE-001 | 초안 | 현재 브라우저만 해제 | Redis 리프레시 토큰 |
| API-AUTH-008 | v1 |  |  |  |  |  |  |  |  | 401.0 | 둘 다 없음 또는 알 수 없는 토큰 | Set-Cookie: refreshToken=; Max-Age=0 | { "error": { "code": "AUTH_UNAUTHORIZED", "message": "로그인이 필요합니다.", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-009 | v1 | 회원 탈퇴 | DELETE | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰} |  | 202.0 | 탈퇴 접수 성공 | Set-Cookie: refreshToken=; Max-Age=0 | { "data": { "withdrawal": { "status": "PROCESSING" } }, "meta": { "requestId": "string" } } | MYPAGE-007 | SCR-MYPAGE-001 | 초안 | 계정을 잠그고 서비스별 정리는 비동기로 재시도한다 | auth.accounts, auth.withdrawal_requests, auth.withdrawal_targets, Redis 리프레시 토큰, INT-USER-001 |
| API-AUTH-009 | v1 |  |  |  |  |  |  |  |  | 503.0 | 탈퇴 접수 실패 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-010 | v1 | 약관 조회 | GET | /api/auth/v1/terms | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "termId": "string", "code": "string", "title": "string", "required": true, "version": "string", "contentUrl": null, "body": "string" }] }, "meta": { "requestId": "string" } } | AUTH-003, MYPAGE-001 | SCR-AUTH-003 | 초안 |  | auth.term_versions |
| API-AUTH-011 | v1 | 약관 변경 조회 | GET | /api/auth/v1/terms/changes | 없음 |  | after?: string |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "termId": "string", "title": "string", "version": "string", "changedAt": "string" }] }, "meta": { "requestId": "string" } } | AUTH-003 | SCR-AUTH-003 | 초안 | 안내만 제공 | auth.term_versions |
| API-AUTH-012 | v1 | 프로필 조회 | GET | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" } }, "meta": { "requestId": "string" } } | MYPAGE-001 | SCR-MYPAGE-001 | 초안 |  | auth.accounts |
| API-AUTH-013 | v1 | 프로필 수정 | PATCH | /api/auth/v1/users/me | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "nickname": "string" } | 200.0 | 수정 성공 |  | { "data": { "user": { "userId": "string", "username": "string", "nickname": "string", "email": "string" } }, "meta": { "requestId": "string" } } | MYPAGE-001 | SCR-MYPAGE-001 | 초안 |  | auth.accounts |
| API-AUTH-013 | v1 |  |  |  |  |  |  |  |  | 409.0 | 닉네임 중복 |  | { "error": { "code": "USER_NICKNAME_DUPLICATED", "message": "이미 사용 중인 닉네임입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-014 | v1 | 아이디 찾기 | POST | /api/auth/v1/username-lookups | 없음 |  |  | Content-Type: application/json | { "email": "string", "emailVerificationToken": "string" } | 200.0 | 조회 성공 |  | { "data": { "username": "string" }, "meta": { "requestId": "string" } } | AUTH-005 | SCR-AUTH-001 | 초안 | 먼저 API-AUTH-004·005로 이메일 인증을 마친다. 증명 토큰을 소비하지 않아 같은 토큰으로 API-AUTH-015를 이어서 부를 수 있다 | auth.accounts, auth.email_verifications |
| API-AUTH-014 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일 인증 안 됨 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "이메일 인증을 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-014 | v1 |  |  |  |  |  |  |  |  | 404.0 | 가입한 계정 없음 |  | { "error": { "code": "COMMON_NOT_FOUND", "message": "요청한 대상을 찾을 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 | 비밀번호 재설정 | POST | /api/auth/v1/password-resets | 없음 |  |  | Content-Type: application/json | { "email": "string", "emailVerificationToken": "string", "newPassword": "string" } | 204.0 | 재설정 성공 |  |  | AUTH-005 | SCR-AUTH-001 | 초안 | 먼저 API-AUTH-004·005로 이메일 인증을 마친다. 증명 토큰을 소비하고 그 계정의 로그인을 모두 끊는다. 새 비밀번호 규칙은 가입과 같다 | auth.accounts, auth.email_verifications |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 400.0 | 이메일 인증 안 됨 |  | { "error": { "code": "AUTH_EMAIL_NOT_VERIFIED", "message": "이메일 인증을 확인해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 404.0 | 가입한 계정 없음 |  | { "error": { "code": "COMMON_NOT_FOUND", "message": "요청한 대상을 찾을 수 없습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-AUTH-015 | v1 |  |  |  |  |  |  |  |  | 503.0 | 재설정 실패 |  | { "error": { "code": "COMMON_SERVICE_UNAVAILABLE", "message": "잠시 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |

## chat

2026-11-24 A안 결정. 장르 추천과 AI 추천 메시지 전송은 기본적으로 회원 전용이며, 화면은 비회원에게 로그인 진입을 안내한다. 서버의 비회원 AI 허용 설정은 기본값이 꺼짐이다. 설정 적용 범위와 오류 응답은 아래 [chat 유료 호출 보호](#chat-유료-호출-보호)를 따른다.

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-CHAT-001 | v1 | 활동 통계 | GET | /api/chat/v1/users/me/activity | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "watchedCount": 0 }, "meta": { "requestId": "string" } } | MYPAGE-004 | SCR-MYPAGE-001 | 초안 |  | chat.watch_click_summaries |
| API-CHAT-002 | v1 | 취향 조회 | GET | /api/chat/v1/users/me/preferences | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [] } }, "meta": { "requestId": "string" } } | MYPAGE-002, MYPAGE-003 | SCR-MYPAGE-001 | 초안 |  | chat.personas.definition, chat.user_ott_providers |
| API-CHAT-003 | v1 | 이용 OTT 변경 | PATCH | /api/chat/v1/users/me/preferences | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "ottProviderIds": [] } | 200.0 | 변경 성공 |  | { "data": { "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [] } }, "meta": { "requestId": "string" } } | MYPAGE-002 | SCR-MYPAGE-001 | 초안 |  | chat.user_ott_providers |
| API-CHAT-004 | v1 | 페르소나 목록 | GET | /api/chat/v1/personas | 선택 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "systemPersonas": [{ "personaId": "string", "type": "SYSTEM", "name": "string", "description": "string", "preferences": null }], "customPersona": null }, "meta": { "requestId": "string" } } | HOME-001, PERSONA-001, PERSONA-002 | SCR-PERSONA-001 | 초안 |  | chat.personas |
| API-CHAT-005 | v1 | 커스텀 생성 | POST | /api/chat/v1/personas | 회원 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "genreIds": [], "ottProviderIds?": [], "eraIds?": [] } | 201.0 | 생성 성공 |  | { "data": { "persona": { "personaId": "string", "type": "CUSTOM", "name": "string", "description": "string", "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [] } } }, "meta": { "requestId": "string" } } | REC_SETUP-001, REC_SETUP-002, REC_SETUP-005, REC_SETUP-006, PERSONA-002, PERSONA-004, PERSONA-006 | SCR-REC_SETUP-006 | 초안 |  | chat.personas, chat.user_ott_providers, chat.idempotency_keys |
| API-CHAT-005 | v1 |  |  |  |  |  |  |  |  | 409.0 | 이미 커스텀 페르소나 있음 |  | { "error": { "code": "PERSONA_CUSTOM_EXISTS", "message": "이미 커스텀 페르소나가 있습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | AI 실패는 공통 오류 |  |
| API-CHAT-006 | v1 | 커스텀 수정 | PATCH | /api/chat/v1/personas/{personaId} | 회원 | personaId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "name?": "string", "preferences?": { "genreIds": [], "ottProviderIds": [], "eraIds?": [] } } | 200.0 | 수정 성공 |  | { "data": { "persona": { "personaId": "string", "type": "CUSTOM", "name": "string", "description": "string", "preferences": { "genreIds": [], "ottProviderIds": [], "eraIds": [] } } }, "meta": { "requestId": "string" } } | REC_SETUP-007, PERSONA-004, PERSONA-005, MYPAGE-003 | SCR-PERSONA-002 | 초안 | 대화 유지 | chat.personas, chat.user_ott_providers |
| API-CHAT-007 | v1 | 대화 삭제 | DELETE | /api/chat/v1/personas/{personaId}/conversation | 선택 | personaId: string |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | CHAT-001, PERSONA-005 | SCR-CHAT-001 | 초안 | 페르소나 유지 | chat.conversations, chat.messages, chat.chat_requests, chat.idempotency_keys |
| API-CHAT-007 | v1 |  |  |  |  |  |  |  |  | 409.0 | 처리 중 요청 있음 |  | { "error": { "code": "CHAT_REQUEST_IN_PROGRESS", "message": "답변 생성 후 다시 시도해 주세요", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-008 | v1 | 장르 기반 추천 | POST | /api/chat/v1/recommendations | 회원 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "personaId": "string", "genreIds": [], "previousRecommendationId?": "string", "conditions?": {}, "finalOverrides?": {} } | 201.0 | 추천 성공, 0~3편 |  | { "data": { "recommendation": { "recommendationId": "string", "personaId": "string", "items": [], "shortage": false, "aiGenerated": true, "createdAt": "string" } }, "meta": { "requestId": "string" } } | PERSONA-003, PERSONA-007, REC-001, REC-005 | SCR-PERSONA-003 | 초안 | 시스템 추천은 유효 장르 3개 이상을 검증한 뒤 접수한다. 접수 시 차감하며 실패해도 반환하지 않는다 | chat.recommendation_runs, chat.recommendation_items, chat.daily_message_usage, chat.idempotency_keys |
| API-CHAT-008 | v1 |  |  |  |  |  |  |  |  | 429.0 | 장르 추천 한도 초과 |  | { "error": { "code": "CHAT_DAILY_LIMIT_EXCEEDED", "message": "오늘 추천 횟수를 모두 사용했습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 회원 일일 10회. 채팅 한도와 별도 |  |
| API-CHAT-009 | v1 | 관심 없음 | PUT | /api/chat/v1/users/me/ignored-contents/{contentId} | 회원 | contentId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 등록 성공 |  | { "data": { "contentId": "string", "ignored": true }, "meta": { "requestId": "string" } } | REC-007 | SCR-REC-002 | 초안 | 3개월 유지 | chat.ignored_contents |
| API-CHAT-010 | v1 | 보러 가기 기록 | POST | /api/chat/v1/contents/{contentId}/watch-clicks | 선택 | contentId: string |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "ottProviderId": "string" } | 201.0 | 기록 성공 |  | { "data": { "contentId": "string", "ottProviderId": "string", "targetUrl": "string", "watched": true }, "meta": { "requestId": "string" } } | PERSONA-007, REC-009, CONTENT-001 | SCR-CONTENT-001 | 초안 | 링크 없음은 404 | chat.watch_click_summaries, chat.idempotency_keys, INT-CONTENT-003 |
| API-CHAT-011 | v1 | 대화 목록 | GET | /api/chat/v1/conversations | 선택 |  | limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "conversationId": "string", "personaId": "string", "personaType": "SYSTEM", "lastMessageAt": null, "updatedAt": "string" }], "nextCursor": null }, "meta": { "requestId": "string" } } | CHAT-001 | SCR-CHAT-001 | 초안 |  | chat.conversations, chat.personas |
| API-CHAT-012 | v1 | 페르소나 대화 조회 | GET | /api/chat/v1/personas/{personaId}/conversation | 선택 | personaId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "conversation": { "conversationId": "string", "personaId": "string", "personaType": "SYSTEM", "lastMessageAt": null, "updatedAt": "string" } }, "meta": { "requestId": "string" } } | CHAT-001, CHAT-002, CHAT-003 | SCR-CHAT-001 | 초안 | 없으면 conversation null | chat.conversations, chat.personas |
| API-CHAT-013 | v1 | 메시지 조회 | GET | /api/chat/v1/conversations/{conversationId}/messages | 선택 | conversationId: string | limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "messageId": "string", "role": "USER", "text": "string", "status": "COMPLETED", "recommendation": null, "createdAt": "string" }], "nextCursor": null }, "meta": { "requestId": "string" } } | CHAT-001, CHAT-002, CHAT-003 | SCR-CHAT-001 | 초안 |  | chat.messages, chat.recommendation_runs, chat.recommendation_items |
| API-CHAT-014 | v1 | 메시지 전송 | POST | /api/chat/v1/personas/{personaId}/chat-requests | 회원 | personaId: string |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Accept: text/event-stream<br>Content-Type: application/json | { "text": "string", "conditions?": {}, "finalOverrides?": {} } | 200.0 | SSE 시작 | Content-Type: text/event-stream | 이벤트: accepted, delta, result, done, error | CHAT-002, CHAT-003, PERSONA-007, REC-001, REC-002, REC-003, REC-004, REC-005, REC-006, SEARCH-005 | SCR-CHAT-001 | 초안 | SSE 이벤트는 이 탭 아래 행을 따른다 | chat.participants, chat.chat_requests, chat.conversations, chat.messages, chat.recommendation_runs, chat.recommendation_items, chat.daily_message_usage, chat.idempotency_keys |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 200.0 | 같은 키가 완료됨 |  | { "data": { "chatRequest": { "chatRequestId": "string", "status": "COMPLETED" } }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 409.0 | 처리 중 요청 있음 |  | { "error": { "code": "CHAT_REQUEST_IN_PROGRESS", "message": "답변을 생성 중입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 409.0 | 같은 키에 다른 본문 |  | { "error": { "code": "COMMON_IDEMPOTENCY_CONFLICT", "message": "요청 내용이 다릅니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-CHAT-014 | v1 |  |  |  |  |  |  |  |  | 429.0 | 채팅 한도 초과 |  | { "error": { "code": "CHAT_DAILY_LIMIT_EXCEEDED", "message": "오늘 질문 횟수를 모두 사용했습니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  | 회원 일일 30회. 접수 시 차감하며 실패해도 반환하지 않는다 |  |
| API-CHAT-015 | v1 | 전송 상태 복구 | GET | /api/chat/v1/chat-requests/{chatRequestId} | 선택 | chatRequestId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "chatRequest": { "chatRequestId": "string", "conversationId": "string", "status": "PROCESSING", "quotaCharged": true, "userMessageId": "string", "assistantMessage": null, "error": null, "createdAt": "string" } }, "meta": { "requestId": "string" } } | CHAT-002, CHAT-003, REC-004 | SCR-CHAT-001 | 초안 |  | chat.chat_requests |
| API-CHAT-016 | v1 | 일일 한도 조회 | GET | /api/chat/v1/message-quota | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "chatQuota": { "limit": 30, "used": 0, "remaining": 30, "resetsAt": "string" }, "genreRecommendationQuota": { "limit": 10, "used": 0, "remaining": 10, "resetsAt": "string" } }, "meta": { "requestId": "string" } } | AUTH-001, PERSONA-003, CHAT-002, CHAT-003, REC-004 | SCR-CHAT-001 | 초안 |  | chat.daily_message_usage |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | accepted | 접수 완료, 처음 1회 |  | { "requestId": "string", "chatRequestId": "string", "conversationId": "string", "userMessageId": "string", "quota": { "limit": 30, "used": 1, "remaining": 29, "resetsAt": "string" }, "quotaCharged": true } |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | delta | 답변 문장 전달, 0회 이상 |  | { "chatRequestId": "string", "text": "string" } |  |  | 초안 | 첫 구현은 완성 문장 1회 가능 |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | result | 검증된 추천 결과, 0~1회 |  | { "chatRequestId": "string", "recommendation": { "recommendationId": "string", "personaId": "string", "items": [], "shortage": false, "aiGenerated": true, "createdAt": "string" } } |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | done | 성공 완료, 성공 시 1회 |  | { "chatRequestId": "string", "assistantMessageId": "string", "quotaCharged": true } |  |  | 초안 | error와 함께 오지 않음 |  |
| API-CHAT-014 | v1 | SSE 이벤트 |  |  |  |  |  |  |  | error | 접수 후 실패, 실패 시 1회 |  | { "chatRequestId": "string", "code": "AI_TIMEOUT", "message": "string", "quotaCharged": true } |  |  | 초안 | 접수 후 실패는 이벤트로 보냄 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | id | 이벤트 ID |  | {chatRequestId}:{sequence} |  |  | 초안 |  |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | ping | 연결 유지 주석 |  | : ping |  |  | 초안 | 15초마다 전송 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | 복구 | accepted 후 연결 끊김 |  | API-CHAT-015로 상태 조회 |  |  | 초안 | accepted 전이면 같은 키로 재전송 |  |
| API-CHAT-014 | v1 | SSE 규칙 |  |  |  |  |  |  |  | 배포 | 프록시 설정 |  | ALB timeout 60초 기준, 응답 버퍼링 금지, Cache-Control: no-store |  |  | 초안 |  |  |

## content

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-CONTENT-001 | v1 | 입력 선택지 | GET | /api/content/v1/catalogs | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "contentTypes": [{ "contentTypeId": "string", "name": "string", "available": true }], "genres": [{ "id": "string", "label": "string", "contentTypeId": "string" }], "otts": [{ "ottProviderId": "string", "label": "string" }], "eras": [{ "id": "string", "label": "string" }], "situations": [{ "id": "string", "label": "string" }], "moods": [{ "id": "string", "label": "string" }] }, "meta": { "requestId": "string" } } | REC_SETUP-001, REC_SETUP-002, REC_SETUP-005, PERSONA-003, REC-002, REC-003 | SCR-REC_SETUP-002 | 초안 | available=false면 준비 중. `contentTypeId`는 `preference_options(kind='CONTENT_TYPE').option_id` UUID이며 채팅 서비스도 ID 검증에 이 API를 호출한다 | catalog.preference_options, catalog.ott_providers |
| API-CONTENT-002 | v1 | 작품 상세 | GET | /api/content/v1/contents/{contentId} | 없음 | contentId: string |  |  |  | 200.0 | 조회 성공 |  | { "data": { "content": { "contentId": "string", "title": "string", "originalTitle": null, "releaseYear": 2026, "contentTypeId": "string", "genreIds": [], "runtimeMinutes": 120, "description": "string", "posterUrl": "string", "backdropUrl": null, "certification": "12", "directors": [{ "personId": "string", "name": "string" }], "cast": [{ "personId": "string", "name": "string", "characterName": null, "profileUrl": null, "isMajorCast": true }], "watchProviders": [{ "ottProviderId": "string", "code": "string", "name": "string", "available": true }] } }, "meta": { "requestId": "string" } } | CONTENT-001, CONTENT-005, REC-009 | SCR-CONTENT-001 | 초안 | TV는 runtimeMinutes가 null일 수 있다. 영상은 이번 버전에 제공하지 않는다. `contentTypeId`는 `contents.content_type` 코드가 아니라 `(kind='CONTENT_TYPE', code=contents.content_type)` 선택지의 `option_id` UUID다 | catalog.contents, catalog.preference_options, catalog.movie_details, catalog.tv_series_details, catalog.content_genres, catalog.preference_option_genres, catalog.content_credits, catalog.people, catalog.content_ott_availability, catalog.ott_providers |
| API-CONTENT-003 | v1 | 통합 검색 | GET | /api/content/v1/search | 없음 |  | q: string<br>type?: all \| content \| actor \| director<br>limit?: number<br>cursor?: string |  |  | 200.0 | 검색 성공 |  | { "data": { "items": [{ "type": "CONTENT", "id": "string", "title": "string" }, { "type": "ACTOR", "id": "string", "name": "string" }], "nextCursor": null }, "meta": { "requestId": "string" } } | SEARCH-001, SEARCH-003 | SCR-SEARCH-001 | 초안 |  | catalog.contents, catalog.people, catalog.content_credits, catalog.search_daily_counts |
| API-CONTENT-004 | v1 | 최근 검색어 저장 | POST | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "query": "string" } | 200.0 | 저장 성공 |  | { "data": { "items": [{ "recentSearchId": "string", "query": "string", "searchedAt": "string" }] }, "meta": { "requestId": "string" } } | SEARCH-002 | SCR-SEARCH-001 | 초안 | 최대 3개 | catalog.recent_searches |
| API-CONTENT-005 | v1 | 최근 검색어 조회 | GET | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [] }, "meta": { "requestId": "string" } } | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-006 | v1 | 최근 검색어 삭제 | DELETE | /api/content/v1/users/me/recent-searches/{recentSearchId} | 회원 | recentSearchId: string |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-007 | v1 | 최근 검색어 전체 삭제 | DELETE | /api/content/v1/users/me/recent-searches | 회원 |  |  | Authorization: Bearer {토큰} |  | 204.0 | 삭제 성공 |  |  | SEARCH-002 | SCR-SEARCH-001 | 초안 |  | catalog.recent_searches |
| API-CONTENT-008 | v1 | 인기 검색어 | GET | /api/content/v1/popular-searches | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "rank": 1, "query": "string" }], "updatedAt": "string" }, "meta": { "requestId": "string" } } | SEARCH-003 | SCR-SEARCH-001 | 초안 | 일 단위 집계 | catalog.search_daily_counts |
| API-CONTENT-009 | v1 | 인물 연관 작품 | GET | /api/content/v1/people/{personId}/contents | 없음 | personId: string | limit?: number<br>cursor?: string |  |  | 200.0 | 조회 성공 |  | { "data": { "items": [], "nextCursor": null }, "meta": { "requestId": "string" } } | SEARCH-001 | SCR-SEARCH-001 | 초안 |  | catalog.content_credits, catalog.contents |

## admin

| API ID | 버전 | 기능 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| API-OPS-001 | v1 | 알림 목록 | GET | /api/admin/v1/alerts | 관리자 |  | detectionStatus?: string<br>reviewStatus?: string<br>feature?: string<br>limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "alertId": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "UNREVIEWED", "incidentId": null, "firedAt": "string", "resolvedAt": null }], "nextCursor": null }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 |  | ops.alerts |
| API-OPS-002 | v1 | 알림 상세 | GET | /api/admin/v1/alerts/{alertId} | 관리자 | alertId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "alert": { "alertId": "string", "fingerprint": "string", "feature": "string", "detectionStatus": "FIRING", "reviewStatus": "UNREVIEWED", "reason": null, "incidentId": null, "firedAt": "string", "resolvedAt": null } }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 |  | ops.alerts |
| API-OPS-003 | v1 | 알림 확인 처리 | PATCH | /api/admin/v1/alerts/{alertId}/review | 관리자 | alertId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "status": "REVIEWED", "reason?": "string" } | 200.0 | 처리 성공 |  | { "data": { "alert": { "alertId": "string", "reviewStatus": "REVIEWED", "reason": "string", "incidentId": null } }, "meta": { "requestId": "string" } } | ADMIN-001 | SCR-ADMIN-001 | 초안 |  | ops.alerts |
| API-OPS-003 | v1 |  |  |  |  |  |  |  |  | 409.0 | 처리할 수 없는 상태 |  | { "error": { "code": "ADMIN_ALERT_REVIEW_INVALID", "message": "처리할 수 없는 상태입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-004 | v1 | 알림·장애 연결 | PUT | /api/admin/v1/alerts/{alertId}/incident | 관리자 | alertId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "incidentId": "string" } | 200.0 | 연결 성공 |  | { "data": { "alert": { "alertId": "string", "incidentId": "string" } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.alerts, ops.incident_timeline |
| API-OPS-004 | v1 |  |  |  |  |  |  |  |  | 409.0 | 이미 연결됨 |  | { "error": { "code": "ADMIN_ALERT_ALREADY_LINKED", "message": "이미 연결된 알림입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-006 | v1 | 장애 목록 | GET | /api/admin/v1/incidents | 관리자 |  | status?: string<br>limit?: number<br>cursor?: string | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "items": [{ "incidentId": "string", "title": "string", "status": "CHECKING", "occurredAt": "string", "recoveredAt": null }], "nextCursor": null }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_features |
| API-OPS-007 | v1 | 장애 등록 | POST | /api/admin/v1/incidents | 관리자 |  |  | Authorization: Bearer {토큰}<br>Idempotency-Key: {키}<br>Content-Type: application/json | { "title": "string", "features": [], "impact": "string", "occurredAt": "string", "alertIds?": [], "userNotice?": { "message": "string", "active": true }, "expectedRecoveryAt": null } | 201.0 | 등록 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "CHECKING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_features, ops.incident_timeline, ops.alerts, ops.idempotency_keys |
| API-OPS-008 | v1 | 장애 상세 | GET | /api/admin/v1/incidents/{incidentId} | 관리자 | incidentId: string |  | Authorization: Bearer {토큰} |  | 200.0 | 조회 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "CHECKING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_features, ops.incident_timeline |
| API-OPS-009 | v1 | 장애 수정 | PATCH | /api/admin/v1/incidents/{incidentId} | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | 수정 필드 1개 이상 | 200.0 | 수정 성공 |  | { "data": { "incident": { "incidentId": "string", "title": "string", "features": [], "impact": "string", "status": "RESPONDING", "occurredAt": "string", "expectedRecoveryAt": null, "recoveredAt": null, "userNotice": { "message": "string", "active": true }, "notes": [] } }, "meta": { "requestId": "string" } } | ADMIN-002, ADMIN-003 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_features, ops.incident_timeline |
| API-OPS-009 | v1 |  |  |  |  |  |  |  |  | 409.0 | 종료된 장애 |  | { "error": { "code": "ADMIN_INCIDENT_CLOSED", "message": "종료된 장애입니다", "details": [] }, "meta": { "requestId": "string" } } |  |  |  |  |  |
| API-OPS-010 | v1 | 대응 상황 변경 | PATCH | /api/admin/v1/incidents/{incidentId}/status | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "status": "string", "note?": "string" } | 200.0 | 변경 성공 |  | { "data": { "incident": { "incidentId": "string", "status": "RESPONDING", "notes": [] } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_timeline |
| API-OPS-011 | v1 | 복구 확인 | POST | /api/admin/v1/incidents/{incidentId}/recovery | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "recoveredAt": "string", "note": "string" } | 200.0 | 처리 성공 |  | { "data": { "incident": { "incidentId": "string", "status": "RECOVERED", "recoveredAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-003 | SCR-ADMIN-001 | 초안 |  | ops.incidents, ops.incident_timeline |
| API-OPS-012 | v1 | 조치 메모 | POST | /api/admin/v1/incidents/{incidentId}/notes | 관리자 | incidentId: string |  | Authorization: Bearer {토큰}<br>Content-Type: application/json | { "text": "string" } | 201.0 | 등록 성공 |  | { "data": { "note": { "noteId": "string", "text": "string", "createdAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-002 | SCR-ADMIN-001 | 초안 |  | ops.incident_timeline |
| API-OPS-013 | v1 | 공개 장애 공지 | GET | /api/admin/v1/public-notice | 없음 |  |  |  |  | 200.0 | 조회 성공 |  | { "data": { "notice": { "message": "string", "updatedAt": "string" } }, "meta": { "requestId": "string" } } | ADMIN-003 | 공통 | 초안 | 공지가 없으면 notice null | ops.incidents |
| API-OPS-013 | v1 |  |  |  |  |  |  |  |  |  | 프론트 조회 실패 |  | 프론트가 배너만 숨김 |  |  |  | IP 제한 제외 |  |

## internal

| API ID | 버전 | 호출 | 메서드 | URL | 인증 | Path 파라미터 | Query 파라미터 | 요청 헤더 | 요청 본문 | 상태 코드 | 상황 | 응답 헤더 | 응답 본문 | 요구사항 ID | 화면 ID | 상태 | 비고 | 관련 테이블 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| INT-REC-001 | v1 | chat → 추천 | POST | /internal/v1/recommendations | 내부망 | | | X-Request-Id, X-Internal-Token | recommend-rag-v1: requestKind/query/preferences/conditions/finalOverrides/previousInterpretation/previousConditionNoticeCode(선택)/excludedContentIds/watchedContentIds(선택)/deadlineAt/targetCount | 200 | 추천 상담 결과 | | responseType/recommendations/notice/messageCode/shortage/aiGenerated/interpretation/metadata | REC-001, REC-004, REC-005 | | 확정 | [상세 계약](../architecture/02-chat-AI-오케스트레이션.md). rag-v1 직접 전환, search-v2 병행 없음. 일반 대화AI 없음. | 사용자 기록 DB 없음 |
| INT-REC-002 | v1 | 구 chat → 추천 | POST | /internal/v1/persona-profiles | 내부망 |  |  |  |  |  | 구 계약 |  |  | REC_SETUP-006 |  | 대체됨 | 2026-11-08 이후 신규 호출 금지. 페르소나 생성은 chat 내부 외부 AI 어댑터가 담당. 외부 API-CHAT-005는 유지 | 없음 |
| INT-CONTENT-001 | v1 | 추천 → content_db | DB 함수 | rag.search_contents_v1(p_query_embedding, p_spec) | 전용 DB 역할 |  |  |  | { "p_query_embedding": "vector(1024)", "p_spec": { "contract_version": "rag-search-v1", "mapping_version": "string", "policy_version": "string", "filter_groups": [], "release_date_ranges": [{ "from": "2020-01-01", "to": "2029-12-31" }], "ott_provider_ids": [], "excluded_content_ids": [], "region": "KR", "offer_type": "flatrate", "candidate_limit": 20 } } | 결과 | 검색 성공 |  | { "contract_version": "rag-search-v1", "status": "OK", "items": [{ "content_id": "uuid", "media_type": "movie", "semantic_score": 0.9, "final_score": 0.9 }], "metadata": {} } | REC-001, REC-005 |  | 초안 | HTTP API가 아니다. 상세는 [ERD v1.1 검색 함수 정의서](../db/erd-v1.1/02_검색함수_인터페이스_정의서.md)를 따른다 | rag.content_embeddings, rag.content_search_documents, rag.rerank_policies, catalog.contents, catalog.content_ott_availability |
| INT-CONTENT-002 | v1 | chat → content | GET | /internal/v1/contents | 내부망 |  | contentIds: string[]<br>ottProviderIds?: string[] | X-Request-Id: {값}<br>X-Internal-Token: {토큰} |  | 200.0 | 조회 성공 |  | { "items": [{ "content": {}, "watchProviders": [], "externalRating": null }] } | REC-005 |  | 초안 | 없는 ID는 제외. content는 API-CONTENT-002의 출연진 배역, 프로필, TV 등급을 포함한다 | catalog.contents, catalog.movie_details, catalog.tv_series_details, catalog.content_genres, catalog.content_credits, catalog.people, catalog.content_ott_availability, catalog.ott_providers |
| INT-CONTENT-003 | v1 | chat → content | GET | /internal/v1/contents/{contentId}/watch-links/{ottProviderId} | 내부망 | contentId: string<br>ottProviderId: string |  | X-Request-Id: {값}<br>X-Internal-Token: {토큰} |  | 200.0 | 조회 성공 |  | { "contentId": "string", "ottProviderId": "string", "targetUrl": "string" } | REC-009 |  | 초안 | 링크 없음 404 | catalog.content_ott_availability, catalog.ott_providers |
| INT-USER-001 | v1 | auth → chat·content·ops | PUT | /internal/v1/subject-cleanups/{cleanupRequestId} | 내부망 | cleanupRequestId: string |  | Content-Type: application/json<br>X-Request-Id: {값}<br>X-Internal-Token: {토큰} | { "subjectKind": "MEMBER", "subjectId": "string", "actorId": "string" } | 204.0 | 정리 완료 |  |  | MYPAGE-007 |  | 초안 | 같은 ID로 재시도 가능. subjectId는 회원 user_id·비회원 actor_id, actorId는 항상 actor_id ([JWT_actor_계약_v1.0.md](JWT_actor_계약_v1.0.md) 8절) | chat.subject_cleanup_receipts, catalog.subject_cleanup_receipts, ops.subject_cleanup_receipts, 서비스별 사용자 데이터 |
| API-OPS-005 | v1 | Alertmanager → admin | POST | /internal/v1/alerts | 내부망 |  |  | Content-Type: application/json | Alertmanager webhook | 202.0 | 수신 성공 |  | { "received": true } | ADMIN-001 |  | 초안 | 같은 fingerprint는 갱신 | ops.alerts |

## 미결정 사항

| No | 항목 | 현재 기준 | 영향 API | 결정 필요 내용 | 상태 |
|---|---|---|---|---|---|
| 1.0 | 장르 추천 한도 | 회원 일일 10회 | API-CHAT-008, API-CHAT-016 | 실제 비용과 이용량 확인 | 임시 |
| 2.0 | AI 수집 데이터 | 최종 영화·TV CSV를 적재한다 | API-CONTENT-001, API-CONTENT-002, INT-CONTENT-001 | 없음 | 확정 |
| 3.0 | chat → 추천 시간 제한 | 전체 p95 5초는 측정 목표, 전체 처리 기한 15초. 단계별 값은 남은 기한 내 적용 | INT-REC-001 | 시간 제한 값 | 대기 |
| 4.0 | 추천 스트리밍 | JSON 1회 | INT-REC-001 | 토큰 단위 전송 시점 | 대기 |
| 5.0 | 관리자 계정 발급 | role=ADMIN | API-OPS-001~013 | 계정 발급 방식 | 대기 |
| 6.0 | 관리자 IP 제한 | 미적용 | /api/admin | 적용 여부 | 대기 |
| 7.0 | 내부 토큰 제거 시점 | 최종 기준은 토큰 없음 | internal 탭 전체 | EKS에서 NetworkPolicy 적용과 차단 테스트 후 코드에서 X-Internal-Token 제거 | 작업 순서 확정 |
| 8.0 | 실패 한도 | 접수 시 차감, 실패해도 반환하지 않음 | API-CHAT-008, API-CHAT-014~016 | 없음 | 확정 |
| 9.0 | 장르 추천 한도 | 채팅과 별도 계산, usage_kind 추가 | API-CHAT-008, API-CHAT-016 | 없음 | 확정 |
| 10.0 | 대화·페르소나 삭제 | 사용자는 대화만 삭제, 페르소나 삭제 없음 | API-CHAT-007 | 없음 | 확정 |
| 11.0 | 선택 장르 최소 개수 | 커스텀 생성·취향 수정과 시스템 장르 추천 모두 3개 이상 | API-CHAT-005, API-CHAT-006, API-CHAT-008 | 없음 (시스템 추천은 2026-11-06 후속 결정) | 확정 |
| 12.0 | 시대 선택 | 선택 기능 유지, 공개일 조건으로 추천 검색에 적용 | API-CONTENT-001, API-CHAT-002, API-CHAT-005, API-CHAT-006, INT-CONTENT-001 | 없음 | 확정 |
| 13.0 | OTT 목록 | 화면 8개 유지. 수집 5개는 넷플릭스, 티빙, 왓챠, 웨이브, 디즈니+ | API-CONTENT-001, API-CHAT-003 | 실제 TMDB ID 검증 | 확정 |
| 14.0 | 인기 검색어 | catalog.search_daily_counts로 일별 집계 | API-CONTENT-003, API-CONTENT-008 | 없음 | 확정 |
| 15.0 | Alertmanager 인증 | 토큰 없음, ops.service_credentials 삭제 | API-OPS-005 | 없음 | 확정 |
| 16.0 | 작품 범위 | 영화와 TV 시리즈 적재. 시즌·회차 추천 제외. `media_type`은 movie/tv 구조 유형, `content_type`은 화면 작품 분류로 독립 관리하며 API `contentTypeId`는 해당 CONTENT_TYPE 선택지 UUID | API-CONTENT-001~003, API-CONTENT-009, INT-CONTENT-001 | 콘텐츠 유형별 검색 predicate는 별도 확정 | 확정 |
| 17.0 | 탈퇴 처리 | 계정 잠금 후 서비스별 비동기 재시도, API-AUTH-009는 202 | API-AUTH-009, INT-USER-001 | 없음 | 확정 |
| 18.0 | 성인물 추천 노출 | is_adult=true는 항상 추천 제외, 19세 등급 기본 포함 | INT-REC-001 | content 공개 탐색 정책은 별도 범위, 추천 검색 구현 인계 필요 | 추천 정책 확정 (2026-11-16 박준우(AI)) |

## 2026-11-16 A안 후속 결정

추천 상담·조건 우선순위·0건/부족/대체 및 제목찾기 미지원은 [현행 오케스트레이션](../architecture/02-chat-AI-오케스트레이션.md)을 따른다. 기존 INT-REC-001 검색 응답은 이전 이미지의 이력이며 새 rag-v1 배포와 병행하지 않는다. 공통 필드 타입/분기 규칙은 [공통 스키마](recommend-rag-v1_공통스키마.md)를 따른다. 일반 대화AI는 제거하고 외부 메시지·카드·SSE 형식과 접수 후 차감은 유지한다.

### chat 유료 호출 보호

- [chat #53](https://github.com/kdt-ureka/ureka-chat/issues/53)의 설정이 기본값인 꺼짐이면, 유효한 비회원 토큰으로 API-CHAT-008·014를 호출해도 접수·차감·외부 호출 전에 HTTP 403으로 거부한다. 기존 회원 권한 오류는 `AUTH_FORBIDDEN`이다. 비회원 AI 차단에 별도 코드가 필요한지는 chat·프론트 연동에서 확정하고 이 표에 반영한다.
- 비회원 AI 허용 설정을 명시적으로 켠 환경에서는 API-CHAT-008·014의 회원 인증 기본 규칙에 예외로 유효한 비회원 토큰을 허용한다. 기존 비회원 개인 한도는 채팅·장르 추천 각각 KST 일일 3회다. 장르 추천에는 [chat #52](https://github.com/kdt-ureka/ureka-chat/pull/52)의 비회원 공유 상한도 적용한다(초기 설정값 KST 일일 200건). 장르 추천의 개인·공유 차감과 실행 기록은 같은 트랜잭션에서 확정한다. 멱등 재전송은 다시 차감하지 않으며 커밋 후에는 환급하지 않는다. 회원 개인 한도는 채팅 30회, 장르 추천 10회다. API-CHAT-005의 페르소나 생성은 항상 회원 전용이다.
- 긴급 중단은 API-CHAT-005·008·014와 대기 중인 chat worker에 적용한다. 신규 유료 호출 직전에 공유 상태를 검사하고, 이미 시작된 공급자 작업은 완료할 수 있다. 이미 접수된 채팅이 차단되면 기존 SSE 오류 및 상태 조회 경로로 실패를 전달하며 커밋된 차감은 유지한다.

| HTTP | 오류 코드 | 상황 |
|---|---|---|
| 429 | `CHAT_DAILY_LIMIT_EXCEEDED` | 개인 일일 한도 초과 |
| 429 | `CHAT_GUEST_DAILY_LIMIT_EXCEEDED` | 비회원 AI 허용 상태에서 장르 추천 공유 상한 도달 |
| 503 | `CHAT_PAID_CALLS_PAUSED` | 긴급 중단 상태에서 신규 유료 호출 차단 |
| 503 | `CHAT_PAID_CALL_STORE_UNAVAILABLE` | 공용 긴급 중단 상태를 확인할 수 없거나, 비회원 장르 추천이 허용된 상태에서 공유 차감 상태를 확인할 수 없어 신규 호출 차단 |
