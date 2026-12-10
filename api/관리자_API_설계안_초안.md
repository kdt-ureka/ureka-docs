# 관리자 API 설계안 (초안)

- 상태: 초안. 확정 전이다. 확인이 끝나면 [API 명세서](ureka_API명세서_v1.0.md) 표로 옮기고 이 문서는 지운다.
- 기준 화면: 피그마 "관리자 콘솔" 페이지 23개 화면 (2026-12-10에 본 상태)
- 기준 문서: 요구사항 ADMIN-001~003, [ADR-07](../architecture/05-기술결정기록.md), [ERD v1.1](../db/erd-v1.1/01_ERD_최종설계.md)의 ops 표

## 1. 요약

피그마 관리자 화면이 쓰는 API를 한 곳에 모았다.

| 묶음 | 화면 수 | API | 서버 상태 |
|---|---|---|---|
| 장애 대응 | 12 | API-OPS-001~013 (기존 번호) | 006·007·008·009·013은 배포됨. 나머지와 아래 "더하는 칸"은 구현해 두었고 올리기 전 |
| 관리자 로그인·계정 | 11 | 새로 7개 (번호 제안: API-AUTH-016~022) | 설계만 있음. 구현 전 |
| 회원 관리 (보기만) | 피그마에 없음. 예시 그림 1장 | 새로 1개 (번호 제안: API-AUTH-023) | 설계만 있음. 구현 전 |

이 문서가 바꾸는 것은 세 가지다.

1. 기존 API-OPS 응답에 피그마가 보여 주는 칸을 **더한다**. 기존 칸은 빼거나 바꾸지 않는다.
2. 관리자 로그인·계정 API를 **새로 정한다**.
3. 회원 관리 API를 **보기만 하는 범위로 새로 정한다** (12/07 회의에서 나온 것).

**관리자 관련 기능은 이 설계안 범위로 끝낸다.** 여기에 없는 기능(회원 정지, 작품 관리 등)은 더 만들지 않는다.

## 2. 화면과 API

### 2-1. 장애 대응

| 피그마 화면 | 화면이 하는 일 | API |
|---|---|---|
| ADMIN-001 감지 알림 | 알림 목록, 탭 숫자, 알림 하나 자세히 보기 | API-OPS-001, 002 |
| ADMIN-001-1 확인 시작 후 | 알림을 "확인 중"으로 바꿈 | API-OPS-003 |
| ADMIN-006 알림 확인 종료 | 사유를 적고 "확인 완료"로 바꿈 | API-OPS-003 |
| ADMIN-005 기존 장애에 연결 | 진행 중인 장애를 골라 알림을 연결 | API-OPS-006(고를 목록), 004 |
| ADMIN-002 장애 목록 | 장애 목록, 탭 숫자 | API-OPS-006 |
| ADMIN-004 장애 등록 | 새 장애를 적음 | API-OPS-007 |
| ADMIN-003 장애 상세 | 장애 내용, 연결 알림, 변경 이력, 메모 쓰기 | API-OPS-008, 012 |
| ADMIN-009 장애 내용 수정 | 제목·영향·시각·사용자 안내 수정 | API-OPS-009 |
| ADMIN-007 대응 상황 수정 | 확인 중 ↔ 대응 중 | API-OPS-010 |
| ADMIN-008 복구 확인 후 종료 | 복구 시각과 내용을 적고 닫음 | API-OPS-011 |
| STATES | 빈 목록·오류 표시 | 위 API의 빈 응답과 오류 응답 |
| (사용자 화면 배너) | 진행 중인 안내 문구 조회 | API-OPS-013 |
| (화면 없음) | Alertmanager가 알림을 넣어 줌 | API-OPS-005 |

### 2-2. 관리자 로그인·계정

| 피그마 화면 | 화면이 하는 일 | API |
|---|---|---|
| ADMIN-LOGIN-001 관리자 로그인 | 아이디·비밀번호로 로그인 | API-AUTH-016 |
| ADMIN-LOGIN-002 로그인 오류 | 틀렸을 때 문구 | API-AUTH-016의 401 |
| ADMIN-LOGIN-003 일반 회원 거절 | 일반 회원이 관리자 주소를 열었을 때 | 기존 403 `AUTH_FORBIDDEN` |
| ADMIN-LOGIN-004 비밀번호 바꾸기 (시안) | 첫 로그인 때 새 비밀번호 | API-AUTH-018 |
| ADMIN-LOGIN-004-1, 004-2 (시안) | 규칙 오류, 두 칸 불일치 | API-AUTH-018의 400 / 화면에서만 검사 |
| ADMIN-ACCOUNT-001 관리자 계정 목록 | 계정 목록 | API-AUTH-019 |
| ADMIN-ACCOUNT-002 새 관리자 계정 만들기 | 아이디·이름·임시 비밀번호 | API-AUTH-020 |
| ADMIN-ACCOUNT-005 계정 만들기 완료 | 아이디와 임시 비밀번호를 한 번 보여 줌 | API-AUTH-020의 응답 |
| ADMIN-ACCOUNT-003 계정 끄기 확인 | 끄기, 켜기 | API-AUTH-021 |
| ADMIN-ACCOUNT-004 계정 지우기 확인 | 지우기 | API-AUTH-022 |
| ADMIN-ERROR-403 권한 없음 | 일반 관리자가 계정 화면을 열었을 때 | API-AUTH-019~022의 403 |
| (모든 화면의 위쪽·왼쪽 아래) | 로그인한 사람의 아이디·이름·역할 | API-AUTH-017 |
| (왼쪽 아래 나가기 버튼) | 로그아웃 | 기존 API-AUTH-008 |

## 3. 장애 대응 API에 더하는 칸

주소·권한·오류는 API 명세서 그대로다. 아래 칸만 응답이나 요청에 더한다.

| API | 더하는 칸 | 뜻 | 피그마에서 쓰는 곳 |
|---|---|---|---|
| API-OPS-001 응답 `items[]` | `title` | 알림 이름 | 감지 알림 목록의 제목 |
| | `lastUpdatedAt` | 마지막으로 바뀐 시각 | 목록의 "최근 변경" |
| API-OPS-001 응답 | `counts { total, unreviewed, inReview, reviewed, unknownSignal, oldestUnreviewedAt }` | 전체 알림 기준 숫자. 거르는 조건과 상관없다 | 화면 위 숫자, 탭 숫자 |
| API-OPS-002 응답 | `title`, `environment`, `evidenceSummary`, `lastUpdatedAt`, `reviewer`, `reviewerUsername` | 알림 이름, 환경, 요약, 마지막 변경, 확인한 사람(계정 번호), 확인한 사람의 아이디 | 알림 상세 |
| API-OPS-006 응답 `items[]` | `features[]` | 영향받는 기능 | 장애 목록의 기능 |
| | `createdAt`, `updatedAt` | 등록 시각, 마지막 변경 시각 | 목록의 "등록", "최근 변경" |
| | `linkedAlertCount` | 연결한 알림 개수 | 기존 장애에 연결 창의 "연결 알림 1건" |
| | `linkedAlertsResolved` | 진행 중인 장애인데 연결 알림이 모두 꺼졌으면 true | "연결 알림 감지 해제됨" 표시 |
| API-OPS-006 응답 | `counts { total, checking, responding, recovered }` | 전체 장애 기준 숫자 | 탭 숫자 |
| API-OPS-007·009 요청 `userNotice` | `status` (선택): `UNKNOWN` `NONE` `ACTIVE` `ENDED` | 사용자 안내 현황 4가지. 안 보내면 기존 `active`로 정한다 | 장애 등록·수정의 "사용자 안내 현황" |
| API-OPS-008 응답 | `noticeStatus` | 사용자 안내 현황 | 장애 상세 |
| | `createdAt`, `updatedAt`, `recoveryNote` | 등록·변경 시각, 복구 내용 | 장애 상세 |
| | `alerts[] { alertId, title, feature, detectionStatus, reviewStatus, firedAt, resolvedAt }` | 연결한 알림 | 장애 상세의 "연결 알림" |
| | `timeline[] { entryId, type, author, authorUsername, text, createdAt }` | 변경 이력. `type`은 `NOTE` `STATUS` `EDIT` `LINK`. `author`는 계정 번호, `authorUsername`은 관리자 아이디 | 장애 상세의 "변경 이력" |
| API-OPS-011 요청 | `noticeStatus` (선택): `UNKNOWN` `NONE` `ENDED` | 닫을 때 안내 현황. 안 보내면 "안내 중"이던 것만 "안내 종료"로 바뀐다. `ACTIVE`는 거절한다 | 복구 확인 창의 "사용자 안내 현황" |

알림 확인 상태는 3가지다: `UNREVIEWED`(미확인), `IN_REVIEW`(확인 중), `REVIEWED`(확인 완료). ERD v1.1과 같다.

- 목록 필터 `reviewStatus`와 응답의 `reviewStatus` 모두 이 3가지를 쓴다. 프론트의 `NEW`는 `UNREVIEWED`로 바꾼다.
- API-OPS-003 요청은 두 가지다. 지금 명세서에는 `REVIEWED`만 있어서 `IN_REVIEW`를 더한다.
  - 확인 시작: `{ "status": "IN_REVIEW" }` (`reason`은 선택). 미확인일 때만 된다.
  - 확인 완료: `{ "status": "REVIEWED", "reason": "..." }` (`reason` 필수)
  - 할 수 없는 상태면 409 `ADMIN_ALERT_REVIEW_INVALID`

누가 했는지 보이는 방법:

- `reviewerUsername`, `authorUsername`은 관리자 아이디(예: `ops-admin-01`)다. 일반 관리자도 상세 응답에서 바로 받는다. 계정 목록 API(슈퍼관리자 전용)를 부를 필요가 없다.
- 관리자 토큰에 아이디를 넣고, ops가 기록할 때 아이디도 같이 저장한다. JWT 계약을 고쳐야 한다(6절 2번).
- 이 칸이 생기기 전에 남긴 기록은 `null`이다. 그때는 계정 번호를 보여 준다.

### API-OPS-005 알림 받기

- `POST /internal/v1/alerts`, 본문은 Alertmanager webhook 그대로, 응답 `202 { "received": true }`
- 같은 `fingerprint`가 다시 오면 줄을 늘리지 않고 감지 상태만 고친다. 운영자의 확인·장애 연결은 바꾸지 않는다.
- 어느 기능의 알림인지는 알림의 `feature` 라벨로 정한다. 라벨이 없으면 서비스 이름으로 고른다: recommend → `SYSTEM_REC`, content → `SEARCH`, chat → `SYSTEM_CHAT`.
- 기능을 정할 수 없는 알림(auth, 노드 등)은 저장하지 않는다. ERD가 알림의 기능에서 `AUTH`를 뺐기 때문이다.

## 4. 관리자 로그인·계정 API (새로 정함)

auth 서비스에 둔다. ADR-07의 결정(관리자 전용 로그인, 슈퍼관리자가 계정 생성)을 API로 옮긴 것이다. 번호는 제안이다.

공통:

- 응답 틀은 다른 API와 같다: 성공 `{ "data": ..., "meta": { "requestId" } }`, 실패 `{ "error": { "code", "message", "details" }, "meta" }`
- 역할은 `ADMIN`(관리자), `SUPER_ADMIN`(슈퍼관리자) 두 가지
- 계정 상태는 `ACTIVE`(사용 중), `DISABLED`(꺼짐) 두 가지
- "슈퍼관리자" 권한인 API를 일반 관리자가 부르면 403 `AUTH_FORBIDDEN`

| API ID (제안) | 기능 | 방식·주소 | 권한 | 요청 | 성공 응답 | 실패 |
|---|---|---|---|---|---|---|
| API-AUTH-016 | 관리자 로그인 | POST `/api/auth/v1/admin/login` | 없음 | `{ "username", "password" }` | 200 `{ "admin": { "accountId", "username", "name", "role" }, "accessToken", "expiresAt", "passwordChangeRequired" }` + 리프레시 쿠키 | 401 `AUTH_INVALID_CREDENTIALS`. 비밀번호가 틀린 경우, 일반 회원 계정인 경우, 꺼진 계정인 경우 모두 같은 응답 |
| API-AUTH-017 | 내 관리자 정보 | GET `/api/auth/v1/admin/me` | 관리자 | 없음 | 200 `{ "admin": { "accountId", "username", "name", "role" }, "passwordChangeRequired" }` | 401, 403 |
| API-AUTH-018 | 비밀번호 바꾸기 | POST `/api/auth/v1/admin/password` | 관리자 | `{ "newPassword" }` | 204. 다시 로그인하지 않고 쓰던 세션으로 계속 이용한다. 이후 `passwordChangeRequired`는 false다 | 400 `COMMON_INVALID_INPUT` (`details`에 `newPassword`) |
| API-AUTH-019 | 관리자 계정 목록 | GET `/api/auth/v1/admin/accounts` | 슈퍼관리자 | 없음 | 200 `{ "items": [{ "accountId", "username", "name", "role", "status", "createdAt", "lastLoginAt" }] }` | 403 |
| API-AUTH-020 | 관리자 계정 만들기 | POST `/api/auth/v1/admin/accounts` | 슈퍼관리자 | `{ "username", "name", "temporaryPassword" }` (`temporaryPassword`는 선택. 비우면 서버가 만든다) | 201 `{ "account": { 목록과 같은 칸 }, "temporaryPassword" }`. 임시 비밀번호는 이 응답에서만 한 번 준다 | 409 `AUTH_DUPLICATED_VALUE` (아이디 중복), 400, 403 |
| API-AUTH-021 | 계정 끄기·켜기 | PATCH `/api/auth/v1/admin/accounts/{accountId}` | 슈퍼관리자 | `{ "status": "DISABLED" }` 또는 `{ "status": "ACTIVE" }` | 200 `{ "account": { ... } }`. 끄면 그 계정의 리프레시 토큰을 모두 없앤다 | 409 (본인 계정, 마지막 슈퍼관리자), 404, 403 |
| API-AUTH-022 | 계정 지우기 | DELETE `/api/auth/v1/admin/accounts/{accountId}` | 슈퍼관리자 | 없음 | 204 | 409 (본인 계정, 마지막 슈퍼관리자), 404, 403 |

기존 API와의 관계:

- 로그아웃과 토큰 재발급은 기존 API-AUTH-008, API-AUTH-002를 그대로 쓴다.
- 한 브라우저에 세션은 하나다. 리프레시 쿠키를 회원과 같이 쓰기 때문이다. 관리자로 로그인하면 같은 브라우저의 회원 로그인은 풀리고, 반대도 같다. 회원 화면과 관리자 화면을 같이 보려면 창을 따로(일반 창과 시크릿 창) 쓴다.
- `passwordChangeRequired`가 true면 화면은 반드시 비밀번호 변경 화면(API-AUTH-018)으로 보낸다. 서버가 다른 API를 막지는 않는다.
- 관리자 계정은 회원 쪽에 섞이지 않는다. 일반 로그인이 안 되고, 회원 목록(API-AUTH-023)과 회원 수에도 들어가지 않는다. 회원 토큰과 회원 로그인은 바뀌지 않는다.
- 일반 로그인(API-AUTH-007)은 관리자 계정이면 401 `AUTH_INVALID_CREDENTIALS`로 거절한다.
- 비밀번호 규칙은 피그마 문구를 따랐다: 영문·숫자·특수문자 중 2가지 이상, 10자 이상.

같이 바뀌어야 하는 것:

| 어디 | 무엇 |
|---|---|
| auth DB (ERD 문서 + Flyway) | 계정 종류(일반 회원 / 관리자), `SUPER_ADMIN` 역할, 계정 상태, 이름, 마지막 로그인 시각, 비밀번호 변경 필요 여부 |
| [JWT 계약](JWT_actor_계약_v1.0.md) | `roles`에 `SUPER_ADMIN` 추가. 관리자 토큰에만 관리자 아이디 클레임 추가. 지금은 회원 토큰만 설명한다 |
| ops 권한 검사 | 지금은 `roles`에 `ADMIN`이 있어야 통과한다. `SUPER_ADMIN`도 통과시킨다 |
| ops DB (ERD 문서 + Flyway) | 알림 확인·변경 이력에 관리자 아이디를 같이 저장하는 칸 |
| 첫 슈퍼관리자 | API도 화면도 없다. DB에 직접 한 번 넣는다. 그 뒤 계정은 슈퍼관리자가 화면에서 만든다 |

## 5. 회원 관리 API (새로 정함, 보기만)

12/07 회의에서 회원 관리와 컨텐츠 관리가 필요하다는 말이 나왔다. 요구사항정의서와 피그마에는 아직 없다. 여기서는 **회원 목록을 보는 것만** 정한다. 회원 정지는 넣지 않는다. 작품 관리(작품 목록, 적재 기록, 숨기기)는 content 서비스에 새 작업이 필요해서 이번 범위에서 뺐다.

- 읽기만 한다. DB는 바꾸지 않는다.
- 일반 회원만 나온다. 관리자 계정은 나오지 않는다.
- `counts.total`은 전체 회원 수다. `query`·`status`로 걸러도 바뀌지 않는다. 알림·장애 목록의 `counts`와 같은 규칙이다.
- 권한은 관리자(`ADMIN` 또는 `SUPER_ADMIN`). 아니면 403 `AUTH_FORBIDDEN`
- 목록은 다른 목록 API와 같이 `limit`(기본 20, 최대 100)과 `cursor`로 넘긴다.
- 화면은 피그마에 없어서 예시 그림을 붙였다. 예시이고 확정이 아니다.

| API ID (제안) | 기능 | 방식·주소 | 서비스 | 요청 | 성공 응답 |
|---|---|---|---|---|---|
| API-AUTH-023 | 회원 목록 | GET `/api/auth/v1/admin/users` | auth | `query`(아이디·닉네임 일부), `status`, `limit`, `cursor` | 200 `{ "items": [{ "userId", "username", "nickname", "emailMasked", "provider", "status", "createdAt" }], "nextCursor", "counts": { "total" } }` |

칸의 뜻:

| 칸 | 뜻 | DB |
|---|---|---|
| `provider` | 가입 방식: `LOCAL`(아이디), `GOOGLE`, `NAVER` | `auth.accounts.provider` |
| 회원 `status` | `PENDING_SIGNUP`(가입 중), `ACTIVE`(사용 중), `WITHDRAWING`(탈퇴 처리 중). 가입이 끝난 계정인지를 뜻한다. 지금 접속해 있는지가 아니다 | `auth.accounts.status` |
| `emailMasked` | 이메일 앞 두 글자만 남기고 가린 값. 전체 이메일은 주지 않는다 | `auth.accounts.email` |

마지막 로그인 시각은 넣지 않았다. auth DB에 저장하는 곳이 없다.

예시 그림:

![회원 목록 예시](images/admin/admin-members.png)

## 6. 정해야 하는 것

| 번호 | 무엇 | 지금 이 문서가 고른 것 | 누가 봐야 하나 |
|---|---|---|---|
| 1 | "안내 중"으로 저장하면 사용자 화면에 배너가 뜨는가 | 뜬다 (요구사항 ADMIN-003, API-OPS-013). 피그마 문구는 "게시되지 않습니다"라서 반대다 | PD, 프론트 |
| 2 | 변경 이력의 "누가" | 관리자 토큰에 아이디를 넣고 ops가 기록에 같이 저장한다. 응답에 `authorUsername`으로 준다. JWT 계약을 고쳐야 한다 | CN, auth |
| 3 | 첫 로그인 때 비밀번호를 꼭 바꾸게 하는가 | 화면이 반드시 변경 화면으로 보낸다. 서버는 다른 API를 막지 않는다. 바꾼 뒤에는 쓰던 세션으로 계속 이용한다 | 팀 |
| 4 | 알림 받기(API-OPS-005)에 토큰이 필요한가 | 없다 (API 명세서 결정 15). JWT 계약 11절에는 미결정으로 남아 있다 | CN |
| 5 | 알림의 기능을 서비스 이름으로 고르는 규칙 | 3절의 규칙 | CN, AI |
| 6 | 확인 완료한 알림이 다시 울리면 | 확인 상태를 그대로 둔다 | CN |
| 7 | 계정 지우기 | 실제로 지운다. 지운 사람이 남긴 장애 기록의 계정 번호는 남는다 | auth |
| 8 | 회원 목록에서 이메일을 어디까지 보이는가 | 앞 두 글자만. 개인정보라 전체는 주지 않는다 | auth, 팀 |
| 9 | 회원 관리 화면 | 피그마에 없다. 예시 그림을 보고 PD가 화면을 정해야 한다 | PD |
| 10 | 한 브라우저에서 회원과 관리자를 같이 로그인 | 안 된다. 세션은 하나다. 따로 두려면 관리자용 쿠키와 재발급·로그아웃 API 2개가 더 필요해서 넣지 않았다 | 프론트, 팀 |

## 7. 진행 순서

1. 이 문서 확인 (프론트, PD, auth 담당)
2. 확인된 내용을 API 명세서 표와 ERD·JWT 계약에 옮김
3. 서버 올림: ops(장애 대응)는 구현이 있어 바로, auth(로그인·계정, 회원 목록)는 구현부터
4. 프론트가 화면에 연결
