# 오늘한편 통합 ERD — 설계 최종 제출본 v1.1

2026-11-06 · 57개 테이블 / 462개 속성 / 같은 DB FK 56개

> v1.1 = v1.0 + AI팀 v0.0.21(대표 영상 컬럼화, 합성 임베딩 문자열 미저장). v1.0은 설계 이력 v0.0.21(채팅 한도·검색 집계 등)과 같은 내용이었다.

## 제출 상태와 범위

**설계 기준선 최종본**이다. 사용자 수용 및 AI 답변을 반영한 논리·속성·구조 제약을 제공하며, 서비스·운영 DB 구축·검색 함수·업무 무결성 트리거·권한·백필·성능 검증 완료본은 아니다. [2026-11-06 검증 기록](07_정적검증.md)에 PostgreSQL 16 + pgvector의 빈 DB 4개 구조 적용과 v1.0→v1.1 content/auth 이행 검증이 기록돼 있다. PostgreSQL 18 및 실제 서비스·운영 검증은 별도 인계한다.

- 인증9 / 채팅14 / 작품24(catalog19·rag3·ingest2) / 운영6. 추천 서비스는 사용자 기록 DB를 별도로 만들지 않는다.
- 버전 있는 DB 검색 함수 직접 호출 방향은 사용자가 전달한 AI팀 동의로 양측 합의했다. 구체 인자/반환·보안·수치 설정은 이 제출본의 CN 상세 기준이며 구현 시작 시 AI 코드와 대조한다.
- 기존 v0.0.18·검토본·원문은 보존했다. AI TV요약만으로 모든 NULL/default를 알 수 없어, v2.1 원천 컬럼 보존과 명시한 CN 상세 선택으로 빈 부분을 닫았다. 출처 구분은04·08 문서를 따른다.
- row 제약은 선언했고, 콘텐츠당 활성 벡터1개·귀속불변·완전수집 최종화 등 교차행 제약은03 문서의 확정 알고리즘을 Phase 3에서 구현·시험해야 한다. 행CHECK만으로 보장한다고 하지 않는다.
- 업무 코드/OTT URL/장르 seed의 실제 값은 별도 인계 데이터다. 추측한 실데이터를 등록하지 않는다. 초기 비지원 분류·빈 그룹은 명시적 검증 오류이며 필터를 몰래 해제하지 않는다.

## 핵심 구조

공통 catalog.contents UUID → content_external_ids(source,media_type,external_id)로 외부키를 분리한다. movie_details/tv_series_details는 고정 discriminator와 복합FK로 부모유형을 검증한다. 문서→콘텐츠, 임베딩→문서로 귀속하며 UUID를 임베딩에 중복 저장하지 않는다.

대화·추천 클릭 증명은 chat_db, 작품·검색·수집과 회원별 작품 평가는 content_db, 운영은 ops_db에 저장한다. 회원 탈퇴가 공용 작품/벡터를 지우지 않는다. 현재 OTT 제공 상태는 content_ott_availability의 단일 원천이다. 작품 URL이 없으면 검증된 OTT홈으로 이동하고 버튼 문구를 구분한다.

장르: 선택지 N:M, 묶음내 OR / 같은분류 선택지 OR / 분류 AND 장르 / 분류별 묶음 OR. 옵션·상위 분류의 실제 코드와 조건은 versioned seed를 검증해 적용한다.

## 연계 문서

[확대 관계도](통합관계_확대보기.html) · [검색 함수 인터페이스](02_검색함수_인터페이스_정의서.md) · [Phase 3 인계](03_Phase3_구현및검증_인계.md) · [합의/상세결정](04_합의와_설계결정.md) · [구조 SQL](06_구조DDL_SQL/README.md)

## v1.0 제품 결정 (v0.0.21 반영분)

| 항목 | 확정 내용 | DB 변경 |
|---|---|---|
| 실패 한도 | 채팅과 장르 추천은 접수 시 차감, 실패해도 반환 없음 | `reserved_count`, `quota_status` 삭제 |
| 장르 추천 한도 | 채팅과 별도 계산 | `daily_message_usage.usage_kind`, PK 변경 |
| 삭제 범위 | 사용자는 대화만 삭제, 커스텀 페르소나 삭제 없음 | 규칙 변경 |
| 커스텀 최소 장르 | 3개 | 규칙 변경 |
| 시대 선택 | 선택 기능 유지, 추천 검색에 적용 | `p_spec.release_date_ranges` |
| OTT 목록 | 화면 8개 유지, 수집 5개 | seed 규칙 변경 |
| 인기 검색어 | 일별 집계 | `catalog.search_daily_counts` 추가 |
| Alertmanager 인증 | 토큰 없이 NetworkPolicy로 보호 | `ops.service_credentials` 삭제 |
| 작품 범위 | 최종 CSV의 영화와 TV 시리즈 적재 | 구조 변경 없음 |
| 탈퇴 처리 | 계정 잠금 후 서비스별 비동기 재시도 | API-AUTH-009 202, INT-USER-001 변경 |

`aiGenerated`는 `recommendation_runs.execution_versions.aiGenerated`에 저장하고 `shortage`는 `result_count`와 목표 편수로 계산한다. TV `creator_crew_names`에는 인물 ID가 없으므로 ID를 보강하기 전에는 인물과 연결하지 않고 격리한다.

## 2026-11-06 후속 장르 선택 결정

커스텀 페르소나 생성·취향 수정과 시스템 장르 추천은 모두 중복 없는 유효 장르 ID 3개 이상을 요구한다. 콘텐츠 유형 선택은 개수에 포함하지 않는다. API·Validation 기준을 채팅 서비스의 접수 경계에서 검증하며, 분류별 검색 그룹 각각에 3개를 요구하는 뜻은 아니다. API·서비스 코드 적용과 회귀 검증은 후속 작업이다.

## API와 DB 이름

| API | DB |
|---|---|
| `termId` | `auth.term_versions.term_version_id` |
| 페르소나 `name`, `type` | `chat.personas.display_name`, `kind` |
| 페르소나 `description`, 지침, `genreIds`, `eraIds` | `chat.personas.definition` |
| 메시지 `text` | `chat.messages.content` |
| `quotaCharged` | 접수된 요청은 항상 true |
| `recommendationId` | `chat.recommendation_runs.run_id` |
| `shortage` | `result_count`와 목표 편수로 계산 |
| `aiGenerated` | `execution_versions.aiGenerated` |
| `ottProviderId` | `ott_provider_id` |
| `targetUrl` | `content_ott_availability.external_url`, 없으면 `ott_providers.home_url` |
| `description` | `catalog.contents.overview` |
| `posterUrl`, `backdropUrl` | `poster_path`, `backdrop_path`로 생성 |
| `releaseYear` | `initial_release_date`의 연도 |
| `runtimeMinutes` | `movie_details.runtime_minutes`, TV는 null |
| `certification` | `movie_details.certification_kr_normalized`, `tv_series_details.certification_normalized` |
| `directors`, `cast` | `content_credits`, `people` |
| 출연 `characterName`, `isMajorCast` | `content_credits.character_name`, `is_major_cast` |
| 출연 `profileUrl` | `people.profile_path`로 생성 |
| 선택지 `available` | `preference_options.is_active` |
| 선택지 `label`, OTT `label` | `preference_options.label`, `ott_providers.name` |
| 인기 검색어 `query` | `search_daily_counts.query` |
| 알림 `reason`, `firedAt`, `resolvedAt` | `review_note`, `first_detected_at`, `signal_ends_at` |
| 장애 `features`, `notes` | `incident_features`, `incident_timeline` |
| `userNotice.message`, `active` | `notice_message`, `notice_status = ACTIVE` |
| `cleanupRequestId` | `subject_cleanup_receipts.cleanup_request_id` |

## 전체 테이블 명세

필수=NOT NULL, 선택=NULL 허용. 기본값의 ‘명시 입력/앱 발급’ 등은 DB DEFAULT가 아니라 서버가 값을 제공한다는 의미다. UUID는 앱/작품 등록 경로가 발급한다. BIGINT IDENTITY는 DB가 발급한다. JSON 키와 교차표 업무 규칙은 별도 검증이 필요하다.


### auth.accounts — 일반·구글·네이버 계정 및 가입 상태

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| user_id | UUID | N | 서버 UUID | 로그인 수단별 별도 계정 ID |
| provider | TEXT | N | 명시 입력 | LOCAL / GOOGLE / NAVER |
| provider_subject | TEXT | N | 명시 입력 | LOCAL은 정규 username, 소셜은 제공자의 불변 사용자 ID |
| username | TEXT | Y | 명시 입력 | LOCAL 전용 로그인 ID |
| email | TEXT | Y | 명시 입력 | trim·소문자. 소셜은 제공되지 않으면 NULL 허용하는 상세 설계안 |
| password_hash | TEXT | Y | 명시 입력 | LOCAL 전용 해시. 소셜은 NULL |
| nickname | TEXT | Y | 명시 입력 | NFC·2~10자. 소셜 가입 진행 중 NULL 허용 |
| email_verified_at | TIMESTAMPTZ | Y | 명시 입력 | 실제 확인한 시각만 저장. 소셜 여부로 임의 채우지 않음 |
| status | TEXT | N | PENDING_SIGNUP | PENDING_SIGNUP / ACTIVE / WITHDRAWING / DISABLED(관리자 계정 꺼짐) |
| auth_version | BIGINT | N | 1 | 계정 전체 차단/권한 상태의 단조 증가 버전, Redis 재구성 및 갱신 검증 기준 |
| kind | TEXT | N | MEMBER | MEMBER(회원) / ADMIN(관리자 전용 계정). 회원 기능은 MEMBER만 본다 |
| name | TEXT | Y | 명시 입력 | 관리자 이름 1~30자. 회원은 NULL |
| password_change_required | BOOLEAN | N | FALSE | 임시 비밀번호로 만든 관리자 계정이면 TRUE. 비밀번호를 바꾸면 FALSE |
| last_login_at | TIMESTAMPTZ | Y | 명시 입력 | 관리자 로그인에 성공한 마지막 시각. 회원은 NULL |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시 서버 갱신 |

**키·제약**

```sql
PRIMARY KEY (user_id)
UNIQUE (provider, provider_subject)
CHECK (provider IN ('LOCAL','GOOGLE','NAVER'))
CHECK (status IN ('PENDING_SIGNUP','ACTIVE','WITHDRAWING','DISABLED'))
CHECK (auth_version > 0)
CHECK (provider <> 'LOCAL' OR (username IS NOT NULL AND password_hash IS NOT NULL AND (kind = 'ADMIN' OR email IS NOT NULL)))
CHECK (provider = 'LOCAL' OR (username IS NULL AND password_hash IS NULL))
CHECK (provider <> 'LOCAL' OR (username ~ '^[a-z0-9]{4,20}$' AND provider_subject = username))
CHECK (nickname IS NULL OR (char_length(nickname) BETWEEN 2 AND 10 AND nickname ~ '^[A-Za-z0-9가-힣]+$'))
CHECK (status <> 'ACTIVE' OR kind = 'ADMIN' OR nickname IS NOT NULL)
CHECK (status <> 'ACTIVE' OR provider <> 'LOCAL' OR kind = 'ADMIN' OR email_verified_at IS NOT NULL)
CHECK (char_length(btrim(provider_subject)) > 0)
CHECK (kind IN ('MEMBER','ADMIN'))
CHECK (kind <> 'MEMBER' OR (name IS NULL AND password_change_required = FALSE AND last_login_at IS NULL AND status <> 'DISABLED'))
CHECK (kind <> 'ADMIN' OR (provider = 'LOCAL' AND email IS NULL AND nickname IS NULL AND email_verified_at IS NULL AND name IS NOT NULL AND char_length(name) BETWEEN 1 AND 30 AND status IN ('ACTIVE','DISABLED')))
CHECK (updated_at >= created_at)
```

**추가 인덱스**

```sql
CREATE UNIQUE INDEX accounts_local_username_uk ON auth.accounts(username) WHERE provider='LOCAL';
CREATE UNIQUE INDEX accounts_local_email_uk ON auth.accounts(email) WHERE provider='LOCAL';
CREATE UNIQUE INDEX accounts_nickname_uk ON auth.accounts(lower(nickname)) WHERE nickname IS NOT NULL;
```

**처리·삭제/시행 규칙**

- LOCAL 이메일만 중복 금지하는 기존 일반가입 동작 유지안을 적용한다. 다른 제공자의 같은 이메일은 허용한다. 이 세부 제약은 최종 검토할 구현 선택이다.
- PENDING_SIGNUP은 일반 회원 권한이 없다. 소셜 동일(provider,subject) 재진입은 같은 가입을 재개한다. 필수 동의·닉네임·자격 검증 후 ACTIVE 전환.
- 계정 탈퇴 요청 커밋 시 WITHDRAWING·auth_version 증가. 별도 삭제가 완료될 때까지 최소 계정 상태 유지.
- 일반 가입·이메일 인증의 4~20자/6자리/5분 등 원본 세부값은 기존 문서 계승 설계값이며 이번 작성으로 새 사용자 정책 승인으로 승격하지 않는다.
- 관리자 전용 계정(kind=ADMIN)은 회원과 같은 표에 두되 이메일·닉네임이 없다. 회원 로그인·내 정보·복구는 kind=MEMBER 행만 본다. 아이디는 회원과 관리자를 합쳐 중복을 막는다.
- 관리자 계정을 끄면(DISABLED) 그 계정의 리프레시 토큰을 모두 폐기한다. 본인 계정과 마지막 남은 활성 SUPER_ADMIN은 끄거나 지울 수 없다.
- provider와 provider_subject를 둘 다 비우고 넣으면 DB가 LOCAL과 username으로 채운다. 이 칸을 모르는 이전 버전과, SQL로 직접 넣는 첫 슈퍼관리자가 그대로 들어가게 하려는 것이다.

### auth.actors — 회원·비회원의 서비스 이용 주체

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 앱 발급 | 대화·한도·요청의 공통 소유 ID |
| kind | TEXT | N | 명시 입력 | MEMBER / GUEST |
| user_id | UUID | Y | NULL | MEMBER의 회원 FK; GUEST는 NULL |
| guest_token_hash | TEXT | Y | NULL | guestToken Bearer 원문의 해시; MEMBER는 NULL |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 회원 주체 또는 비회원 최초 발급 시각 |
| expires_at | TIMESTAMPTZ | Y | NULL | GUEST 최초 발급+7일; MEMBER는 NULL |

**키·제약**

```sql
PRIMARY KEY (actor_id)
UNIQUE (user_id)
UNIQUE (guest_token_hash)
FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE
CHECK ((kind='MEMBER' AND user_id IS NOT NULL AND guest_token_hash IS NULL AND expires_at IS NULL) OR (kind='GUEST' AND user_id IS NULL AND guest_token_hash IS NOT NULL AND expires_at IS NOT NULL))
CHECK (expires_at IS NULL OR expires_at > created_at)
```

**추가 인덱스**

```sql
CREATE INDEX app_actors_idx_1 ON auth.actors (expires_at);
```

**처리·삭제/시행 규칙**

- GUEST expires_at는 created_at+7일, 연장 없음. 임시 기록은 회원에게 병합하지 않는다.
- MEMBER는 가입 완료 전 생성하지 않는 설계안. UNIQUE(user_id)로 회원당1개.
- 인증이 만료 상태 원본을 판단한다. 만료 시 자격을 거부하고 서비스별 정리를 재시도한다.

### auth.email_verifications — 가입 전 이메일 인증·일회성 가입 증명

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| verification_id | UUID | N | 앱 발급 | API verificationId |
| email | TEXT | N | 명시 입력 | 인증 대상 이메일; 발송·재발송 직렬화 키 |
| code_digest | TEXT | N | 명시 입력 | 6자리 코드의 서버 비밀키 기반 HMAC 등; 원문 미보관 |
| proof_token_hash | TEXT | Y | NULL | 인증 성공 후 발급한 가입 증명 토큰의 해시 |
| status | TEXT | N | PENDING | PENDING / VERIFIED / INVALIDATED / FAILED |
| failed_attempts | SMALLINT | N | 0 | 코드 실패 횟수; 5회 도달 시 무효 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 코드 발급 시각 |
| expires_at | TIMESTAMPTZ | N | created_at + 5분 | 코드 및 가입 증명의 유효 종료 |
| verified_at | TIMESTAMPTZ | Y | NULL | 코드 확인 성공 시각 |
| consumed_at | TIMESTAMPTZ | Y | NULL | 가입에서 증명을 한 번 사용한 시각 |
| consumed_user_id | UUID | Y | NULL | 증명을 소비한 가입 완료 회원 |

**키·제약**

```sql
PRIMARY KEY (verification_id)
UNIQUE (proof_token_hash)
FOREIGN KEY (consumed_user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE
CHECK (status IN ('PENDING','VERIFIED','INVALIDATED','FAILED'))
CHECK (failed_attempts BETWEEN 0 AND 5)
CHECK (expires_at > created_at)
CHECK ((consumed_at IS NULL) = (consumed_user_id IS NULL))
```

**추가 인덱스**

```sql
CREATE INDEX auth_email_verifications_idx_1 ON auth.email_verifications (email, created_at DESC);
CREATE INDEX auth_email_verifications_idx_2 ON auth.email_verifications (expires_at);
```

**처리·삭제/시행 규칙**

- LOCAL 가입용. 인증 성공 proof를 한 번 소비하며 가입 완료와 동일 로컬 트랜잭션으로 저장.
- 같은 이메일의 소셜 계정이 있어도 자동 통합/전체 삭제하지 않는다. 미소비 proof 정리는 LOCAL 가입 목적과 요청에 한정.
- 코드5분/오류5회/재발송60초는 v0.0.17 계승 설계값. 실제 발송은 트랜잭션 밖에서 하고 실패 상태를 기록.

### auth.permission_change_events — 개인정보처리시스템 접근권한 변경 이력

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| event_id | UUID | N | 서버 UUID | 이력 ID |
| subject_ref | TEXT | N | 명시 입력 | 권한 대상의 통제된 감사 식별자 |
| operator_ref | TEXT | N | 명시 입력 | 변경 수행자 또는 운영 작업 식별자 |
| permission | TEXT | N | 명시 입력 | 권한 코드 |
| action | TEXT | N | 명시 입력 | GRANT / REVOKE |
| occurred_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 서버 기록 시각 |
| request_id | TEXT | N | 명시 입력 | 중복 기록/추적 키 |
| retain_until | TIMESTAMPTZ | N | 명시 입력 | occurred_at에서 달력3년 이상, 명시 산출 |

**키·제약**

```sql
PRIMARY KEY (event_id)
UNIQUE (request_id,subject_ref,permission,action)
CHECK (action IN ('GRANT','REVOKE'))
CHECK (retain_until > occurred_at)
```

**추가 인덱스**

```sql
CREATE INDEX permission_events_subject_idx ON auth.permission_change_events(subject_ref,occurred_at);
```

**처리·삭제/시행 규칙**

- 법정 이력을 지원하기 위한 상세 설계 선택으로 새로 추가. 테이블명·감사 식별자 형식은 사용자 정책을 대신하지 않음.
- 변경 전후 현재 역할·계정 auth_version·변경 이력은 원자 저장. 최초 부여도 GRANT로 기록.
- 계정에 CASCADE FK 없음. 일반 화면 표시 익명화와 구분해 최소 추적정보를 분리·제한 보관. retain_until은 명세된 3년을 실제 쓰기/보존검증에서 확인.

### auth.term_versions — 현재·과거 약관의 변경 불가능한 버전

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| term_version_id | UUID | N | 앱 발급 | 약관 버전 내부 ID |
| term_code | TEXT | N | 명시 입력 | 약관 종류; API termId와 대응하는 안정 코드 |
| version | TEXT | N | 명시 입력 | 해당 약관 종류의 버전 문자열 |
| title | TEXT | N | 명시 입력 | 팝업 제목 |
| body | TEXT | N | 명시 입력 | 그 버전의 약관 본문; URL만 바뀌어 과거 내용이 달라지지 않음 |
| required | BOOLEAN | N | 명시 입력 | 해당 버전 필수 동의 여부 |
| effective_at | TIMESTAMPTZ | N | 명시 입력 | 효력 시작 |
| change_summary | TEXT | Y | NULL | 변경 안내 요약; 최초 버전은 NULL 가능 |

**키·제약**

```sql
PRIMARY KEY (term_version_id)
UNIQUE (term_code, version)
UNIQUE (term_code, effective_at)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 약관 버전은 덮어쓰지 않는다. 회원별 동의 event_order로 순서 판정.
- 소셜 가입에도 가입 완료에 필요한 필수 동의를 확인. 탈퇴 시 개인 동의 삭제, 공용 약관 버전 유지.

### auth.user_consents — 회원의 버전별 약관 동의 이력

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| consent_id | UUID | N | 앱 발급 | 동의 기록 ID |
| event_order | BIGINT | N | DB identity | 동일 시각에도 순서를 정하는 증가값 |
| user_id | UUID | N | 명시 입력 | 동의 회원 |
| term_version_id | UUID | N | 명시 입력 | 실제 동의 대상 버전 |
| agreed | BOOLEAN | N | 명시 입력 | 해당 동의 값 |
| recorded_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 기록 시각 |

**키·제약**

```sql
PRIMARY KEY (consent_id)
UNIQUE (event_order)
FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE
FOREIGN KEY (term_version_id) REFERENCES auth.term_versions(term_version_id) ON DELETE RESTRICT
```

**추가 인덱스**

```sql
CREATE INDEX auth_user_consents_idx_1 ON auth.user_consents (user_id, term_version_id, event_order DESC);
```

**처리·삭제/시행 규칙**

- 약관 버전은 덮어쓰지 않는다. 회원별 동의 event_order로 순서 판정.
- 소셜 가입에도 가입 완료에 필요한 필수 동의를 확인. 탈퇴 시 개인 동의 삭제, 공용 약관 버전 유지.

### auth.user_roles — 서버가 관리하는 현재 회원 역할

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| user_id | UUID | N | 명시 입력 | 역할을 가진 회원 FK |
| role | TEXT | N | 명시 입력 | USER / ADMIN / SUPER_ADMIN |

**키·제약**

```sql
PRIMARY KEY (user_id, role)
FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE
CHECK (role IN ('USER','ADMIN','SUPER_ADMIN'))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 현재 역할 원본. 변경 시 accounts.auth_version과 역할 변경 이력을 같은 인증 DB 트랜잭션에서 갱신한다.
- 다른 서비스는 인증 DB 행을 직접 잠그지 않으며 현재권한/폐기 검증 내부계약을 사용한다.
- SUPER_ADMIN은 관리자 계정을 만들고 끄고 지울 수 있는 역할이다. SUPER_ADMIN인 계정은 ADMIN도 함께 가진다. 첫 SUPER_ADMIN은 API 없이 DB에 직접 넣는다.

### auth.withdrawal_requests — 탈퇴 전체 진행 원장

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| request_id | UUID | N | 서버 UUID | 탈퇴 작업 ID |
| user_id | UUID | Y | 명시 입력 | 처리 중 계정 ID 논리 연결. 계정 삭제 후 NULL로 정리 |
| status | TEXT | N | PROCESSING | PROCESSING / COMPLETED |
| requested_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 접수 시각 |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 | 전체 삭제·필요 자격 차단 확인 후 완료 |
| purge_after | TIMESTAMPTZ | Y | 명시 입력 | 전체 완료 즉시 삭제 대상 시각(=completed_at). 처리 중 NULL |

**키·제약**

```sql
PRIMARY KEY (request_id)
CHECK (status IN ('PROCESSING','COMPLETED'))
CHECK ((status='PROCESSING' AND user_id IS NOT NULL AND completed_at IS NULL) OR (status='COMPLETED' AND completed_at IS NOT NULL))
CHECK (completed_at IS NULL OR completed_at >= requested_at)
CHECK ((status='PROCESSING' AND purge_after IS NULL) OR (status='COMPLETED' AND user_id IS NULL AND purge_after IS NOT NULL AND purge_after=completed_at))
```

**추가 인덱스**

```sql
CREATE UNIQUE INDEX withdrawals_one_open ON auth.withdrawal_requests(user_id) WHERE status='PROCESSING';
```

**처리·삭제/시행 규칙**

- WITHDRAWING 설정과 작업 생성·대상 작업 생성은 같은 로컬 트랜잭션. 토큰 차단 확인 전 탈퇴 접수 성공으로 안내하지 않는 설계안.
- 대상 서비스 정리와 Redis 계열 차단이 끝나면 인증 자체 데이터 삭제·계정 삭제·user_id NULL·COMPLETED를 확정. 완료 원장의 UUID에 사용자 ID를 인코딩하지 않는다.
- 근거 재검토안: 전체 삭제·자격 차단·최종 회신 처리를 확인하면 추가 보관일 없이 자식 targets와 원장을 지체 없이 삭제한다. 완료 시 user_id=NULL, purge_after=completed_at. 미완료 최소 진행정보만 작업 목적에 한해 유지하며 지연은 경보·수동 복구한다. 별도 법정 이력/파기 기록과 혼동하지 않는다.

**다른 서비스 논리 참조**

- user_id → auth.accounts.user_id (같은 DB지만 삭제 원장을 보존하기 위해 의도적으로 FK 없음)

### auth.withdrawal_targets — 서비스별 탈퇴 정리·재시도

DB: `auth_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| request_id | UUID | N | 명시 입력 | 탈퇴 원장 |
| target_service | TEXT | N | 명시 입력 | AUTH_REDIS / CHAT / CONTENT / OPS |
| status | TEXT | N | PENDING | PENDING / PROCESSING / RETRY_WAIT / COMPLETED |
| attempt_count | INTEGER | N | 0 | 전송 시 증가 |
| next_attempt_at | TIMESTAMPTZ | Y | 명시 입력 | 재시도 예정 시각 |
| last_attempted_at | TIMESTAMPTZ | Y | 명시 입력 | 최근 시도 |
| lease_until | TIMESTAMPTZ | Y | 명시 입력 | 중단 worker의 작업 회수 기준 |
| last_error_code | TEXT | Y | 명시 입력 | 정제된 오류 코드, 민감 원문 없음 |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 | 정리 완료 응답을 받은 시각 |

**키·제약**

```sql
PRIMARY KEY (request_id, target_service)
FOREIGN KEY (request_id) REFERENCES auth.withdrawal_requests(request_id) ON DELETE CASCADE
CHECK (target_service IN ('AUTH_REDIS','CHAT','CONTENT','OPS'))
CHECK (status IN ('PENDING','PROCESSING','RETRY_WAIT','COMPLETED'))
CHECK (attempt_count >= 0)
CHECK ((status='COMPLETED') = (completed_at IS NOT NULL))
```

**추가 인덱스**

```sql
CREATE INDEX withdrawal_retry_idx ON auth.withdrawal_targets(status,next_attempt_at);
```

**처리·삭제/시행 규칙**

- 작업 claim/lease 갱신만 짧은 트랜잭션. 외부 서비스 I/O 동안 DB 잠금을 유지하지 않는다.
- 에러로 전체 탈퇴를 되돌리지 않고 재시도한다. request_id를 대상 서비스의 멱등 정리 키로 전달.

### chat.chat_requests — 추천과 독립적인 채팅 접수·실패·복구 기록

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| chat_request_id | UUID | N | 앱 발급 | API chatRequestId |
| actor_id | UUID | N | 명시 입력 | 인증·식별된 소유자 |
| conversation_id | UUID | N | 명시 입력 | 메시지를 누적할 대화 |
| persona_id | UUID | N | 명시 입력 | 대화의 페르소나 |
| user_message_id | UUID | N | 명시 입력 | 해당 사용자 메시지 |
| assistant_message_id | UUID | Y | NULL | 처리 중·완료·실패 답변 메시지 |
| status | TEXT | N | PROCESSING | PROCESSING / COMPLETED / FAILED |
| input_snapshot | JSONB | N | 접수 트랜잭션에서 생성 | 취향·OTT·최종조건·문맥 참조·제외목록의 불변 입력 사본; API 응답 미노출 |
| usage_date | DATE | N | 명시 입력 | 차감한 KST 날짜; 요청 후 자정 경과에도 변경하지 않음 |
| usage_kind | TEXT | N | 'CHAT' | 한도 종류. 채팅 요청은 CHAT 고정 |
| error_code | TEXT | Y | NULL | 실패 시 API 오류 코드 |
| error_message | TEXT | Y | NULL | 사용자 안내용 오류; 제공자 비밀정보 제외 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 접수 시각 |
| completed_at | TIMESTAMPTZ | Y | NULL | 완료·실패 시각 |
| processing_deadline_at | TIMESTAMPTZ | N | 명시 입력 | 접수 시 timeout 설정으로 산출, 복구 worker 회수 기준 |
| lease_owner | TEXT | Y | 명시 입력 | 현재 처리 worker ID |
| lease_until | TIMESTAMPTZ | Y | 명시 입력 | 작업 임대 종료 |

**키·제약**

```sql
PRIMARY KEY (chat_request_id)
UNIQUE (user_message_id)
UNIQUE (assistant_message_id)
UNIQUE (chat_request_id, conversation_id, actor_id, persona_id)
FOREIGN KEY (conversation_id, actor_id, persona_id) REFERENCES chat.conversations(conversation_id, actor_id, persona_id) ON DELETE CASCADE
FOREIGN KEY (user_message_id, conversation_id) REFERENCES chat.messages(message_id, conversation_id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED
FOREIGN KEY (assistant_message_id, conversation_id) REFERENCES chat.messages(message_id, conversation_id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED
FOREIGN KEY (actor_id, usage_date, usage_kind) REFERENCES chat.daily_message_usage(actor_id, usage_date, usage_kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED
CHECK (status IN ('PROCESSING','COMPLETED','FAILED'))
CHECK (jsonb_typeof(input_snapshot)='object')
CHECK (status <> 'COMPLETED' OR assistant_message_id IS NOT NULL)
CHECK (status <> 'FAILED' OR error_code IS NOT NULL)
CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL))
CHECK (processing_deadline_at > created_at)
CHECK (usage_kind = 'CHAT')
```

**추가 인덱스**

```sql
CREATE UNIQUE INDEX app_chat_requests_idx_1 ON chat.chat_requests (conversation_id) WHERE status='PROCESSING';
CREATE INDEX app_chat_requests_idx_2 ON chat.chat_requests (actor_id, created_at DESC);
CREATE INDEX app_chat_requests_idx_3 ON chat.chat_requests (conversation_id);
```

**처리·삭제/시행 규칙**

- 대화별 PROCESSING 요청 최대1개 부분 UNIQUE. 같은 키 재전송은 같은 요청 조회, 다른 키 동시 접수는 한도 확보 전 거절.
- 한도는 접수 트랜잭션에서 차감한다. 정상 일반 대화·0편 안내·AI 실패·timeout 모두 반환하지 않는다.
- 서버 중단 시 deadline/lease와 요청 잠금으로 FAILED 수렴. 재시도 외부 AI 작업의 중복 완료는 상태 조건부 갱신으로 차단.
- SSE 연결 종료는 자동 실패 근거 아님. 완료 결과 저장을 먼저 커밋하고 done 전송.

### chat.conversations — 회원별 최대 10개 누적 대화

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| conversation_id | UUID | N | 앱 발급 | API conversationId |
| actor_id | UUID | N | 명시 입력 | 회원 또는 비회원 소유자 |
| persona_id | UUID | N | 명시 입력 | 현재 페르소나 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 첫 메시지 접수 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 마지막 메시지·상태 갱신 |
| title | TEXT | N | 첫 사용자 메시지 | 사용자가 변경할 수 있는 대화 제목 |

**키·제약**

```sql
PRIMARY KEY (conversation_id)
UNIQUE (conversation_id, actor_id, persona_id)
FOREIGN KEY (persona_id) REFERENCES chat.personas(persona_id) ON DELETE CASCADE
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX app_conversations_idx_1 ON chat.conversations (persona_id);
CREATE INDEX app_conversations_idx_2 ON chat.conversations (actor_id, updated_at DESC);
```

**처리·삭제/시행 규칙**

- 회원당 최대 10개를 첫 메시지 접수 트랜잭션에서 보장한다. CUSTOM은 요청 회원의 소유 페르소나인지 확인한다. 신규 추천 채팅 대화는 회원에게 생성한다. 기존 GUEST 대화의 소유권과 만료 정리에는 actor를 계속 사용한다.
- 사용자는 conversationId로 선택한 대화를 삭제할 수 있다. 처리 중 요청이 있으면 거절하고, 삭제 시 메시지·채팅 요청·대화에 연결된 추천을 함께 지우며 관련 멱등 키를 INVALIDATED로 바꾼다. 일일 사용량은 유지한다.

### chat.daily_message_usage — KST 날짜·사용 종류별 일일 사용량

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 한도 적용 주체 |
| usage_date | DATE | N | 명시 입력 | 접수 시각을 Asia/Seoul로 변환한 날짜 |
| usage_kind | TEXT | N | 'CHAT' | CHAT / GENRE_RECOMMENDATION |
| daily_limit | INTEGER | N | 명시 입력 | 생성 시 운영값 사본. 회원 CHAT 30, GENRE_RECOMMENDATION 10. 비회원 추천 요청은 차감 전에 차단 |
| used_count | INTEGER | N | 0 | 접수한 요청 수. 실패해도 줄이지 않음 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 마지막 차감 시각 |

**키·제약**

```sql
PRIMARY KEY (actor_id, usage_date, usage_kind)
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
CHECK (usage_kind IN ('CHAT','GENRE_RECOMMENDATION'))
CHECK (daily_limit >= 0 AND used_count >= 0)
CHECK (used_count <= daily_limit)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 접수 시 used_count<daily_limit 조건부로 used_count를 1 올린다. 요청 접수와 같은 트랜잭션이며 실패해도 되돌리지 않는다.
- 운영값 변경은 다음 새 날짜 행부터 적용하는 상세 설계안. 기존 날짜의 소급 조정은 별도 운영 작업.
- KST 날짜 고정. 사용량은 대화 삭제로 초기화하지 않는다.
- 한도는 접수 서비스의 원자 조건부 갱신으로 보장하고 CHECK는 초과 저장을 막는 마지막 방어선이다.

### chat.idempotency_keys — 사용자·엔드포인트별 24시간 중복 요청 방지

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| idempotency_id | UUID | N | 앱 발급 | 중복 관리 ID |
| actor_id | UUID | N | 명시 입력 | 키 소유 이용 주체 |
| endpoint_key | TEXT | N | 명시 입력 | 메서드+라우트 템플릿; 예 POST /personas/{personaId}/chat-requests |
| key_hash | TEXT | N | 명시 입력 | Idempotency-Key 해시 |
| request_hash | TEXT | N | 명시 입력 | 실제 경로 인자+정규화 본문의 지문 |
| scope_persona_id | UUID | Y | NULL | 페르소나 관련 결과의 정리 범위 |
| scope_conversation_id | UUID | Y | NULL | 대화 전송 키의 삭제 범위. 삭제된 대화 ID도 키 만료까지 남긴다 |
| status | TEXT | N | PROCESSING | PROCESSING / COMPLETED / FAILED / INVALIDATED |
| result_ref | JSONB | N | '{}'::jsonb | chatRequestId·recommendationId 등 복구 참조; 민감 본문 중복 저장 최소화 |
| http_status | SMALLINT | Y | NULL | 재사용할 최종 HTTP 상태 |
| response_snapshot | JSONB | Y | NULL | 빠른 생성·클릭 등 재사용할 최소 JSON 응답 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 최초 접수 |
| expires_at | TIMESTAMPTZ | N | created_at + 24시간 | 중복 보장 종료 |

**키·제약**

```sql
PRIMARY KEY (idempotency_id)
UNIQUE (actor_id, endpoint_key, key_hash)
FOREIGN KEY (scope_persona_id) REFERENCES chat.personas(persona_id) ON DELETE SET NULL
CHECK (status IN ('PROCESSING','COMPLETED','FAILED','INVALIDATED'))
CHECK (expires_at > created_at)
CHECK (jsonb_typeof(result_ref)='object')
CHECK (response_snapshot IS NULL OR jsonb_typeof(response_snapshot)='object')
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX app_idempotency_keys_idx_1 ON chat.idempotency_keys (expires_at);
CREATE INDEX app_idempotency_keys_idx_2 ON chat.idempotency_keys (scope_persona_id);
```

**처리·삭제/시행 규칙**

- 동일 DB의 키·제약과 아래 논리 참조를 따른다. 외부 자격 검증/입력 처리는 담당 서비스에서 수행.

### chat.ignored_contents — 회원별 관심 없음 3개월 제외

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 해당 MEMBER의 채팅 이용 주체 |
| user_id | UUID | N | 명시 입력 | 등록 회원 |
| content_id | UUID | N | 명시 입력 | 제외 작품 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 해당 유효 제외 기간의 등록 시각 |
| expires_at | TIMESTAMPTZ | N | KST 기준 created_at + 달력3개월 | 제외 종료 시각 |

**키·제약**

```sql
PRIMARY KEY (user_id, content_id)
CHECK (expires_at > created_at)
FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX app_ignored_contents_idx_1 ON chat.ignored_contents (expires_at);
```

**처리·삭제/시행 규칙**

- 등록 KST 시각에서 달력3개월 만료(월말 보정)는 원문 계승 상세안. 유효기간 중 반복 등록은 연장하지 않음.
- 취소는 행 삭제 방식. 만료 후 재등록은 새 시각과 만료로 생성. 해제 후 제외 목록에 넣지 않음.
- 관심 없음과 봤어요·찜을 서로 자동 변경하지 않음.

**다른 서비스 논리 참조**

- user_id → auth.accounts(user_id)（別サービス・物理FKなし）
- content_id → catalog.contents(content_id)（別サービス・物理FKなし）
- content_id → content_db.catalog.contents.content_id (서비스 간 논리참조, FK 없음)

### chat.messages — 추천 유무와 무관한 사용자·답변 메시지

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| message_id | UUID | N | 앱 발급 | API messageId |
| conversation_id | UUID | N | 명시 입력 | 소속 대화 |
| sequence_no | BIGINT | N | 명시 입력 | 대화 안에서 증가하는 표시 순번 |
| role | TEXT | N | 명시 입력 | USER / ASSISTANT |
| content | TEXT | N | 명시 입력 | 사용자 원문 또는 답변; 처리 중 빈 답변 허용 |
| payload | JSONB | N | '{}'::jsonb | conditions·finalOverrides 등 부가 구조화 입력 |
| status | TEXT | N | 명시 입력 | PROCESSING / COMPLETED / FAILED |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| completed_at | TIMESTAMPTZ | Y | NULL | 최종 완료·실패 시각 |

**키·제약**

```sql
PRIMARY KEY (message_id)
UNIQUE (conversation_id, sequence_no)
UNIQUE (message_id, conversation_id)
FOREIGN KEY (conversation_id) REFERENCES chat.conversations(conversation_id) ON DELETE CASCADE
CHECK (sequence_no > 0)
CHECK (role IN ('USER','ASSISTANT'))
CHECK (status IN ('PROCESSING','COMPLETED','FAILED'))
CHECK (jsonb_typeof(payload)='object')
CHECK (completed_at IS NULL OR completed_at >= created_at)
CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- USER 접수 즉시 COMPLETED, ASSISTANT는 PROCESSING→COMPLETED/FAILED. 원문은 content만 저장.
- status=PROCESSING이면 completed_at NULL, 최종상태면 completed_at 필수. 카드 원본은 recommendation_items.
- 메시지 순번은 대화 잠금과 UNIQUE(conversation_id,sequence_no)로 할당.
- 입력 유형이 필요하면 현 물리 모델에 없는 input_kind 컬럼을 가정하지 않고 payload.input_kind 한 곳에 저장하는 기준. 자연어 원문은 content에 저장.

### chat.participants — 채팅 로컬 이용 주체

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 인증 발급 actor ID 그대로 사용 |
| kind | TEXT | N | 명시 입력 | MEMBER / GUEST |
| user_id | UUID | Y | 명시 입력 | MEMBER의 인증 계정 ID |
| status | TEXT | N | ACTIVE | ACTIVE / BLOCKED |
| expires_at | TIMESTAMPTZ | Y | 명시 입력 | GUEST의 인증 발급 고정 만료 사본 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 로컬 생성 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 로컬 상태 변경 |

**키·제약**

```sql
PRIMARY KEY (actor_id)
UNIQUE (actor_id,user_id)
UNIQUE (user_id)
CHECK (kind IN ('MEMBER','GUEST'))
CHECK (status IN ('ACTIVE','BLOCKED'))
CHECK ((kind='MEMBER' AND user_id IS NOT NULL AND expires_at IS NULL) OR (kind='GUEST' AND user_id IS NULL AND expires_at IS NOT NULL))
```

**추가 인덱스**

```sql
CREATE INDEX participants_expiry_idx ON chat.participants(expires_at);
```

**처리·삭제/시행 규칙**

- 인증 후 멱등 생성. 토큰 해시·닉네임·암호는 복제하지 않는다.
- 로컬 상태만으로 최종 인증하지 않는다. 삭제 정리/완료 쓰기는 actor 또는 회원별 동일 잠금 순서를 사용.

**다른 서비스 논리 참조**

- actor_id → auth.actors.actor_id
- user_id → auth.accounts.user_id

### chat.personas — 시스템·회원 커스텀 페르소나와 현재 취향

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| persona_id | UUID | N | 앱 발급 | API personaId |
| owner_actor_id | UUID | Y | 명시 입력 | CUSTOM 소유 MEMBER actor, SYSTEM은 NULL |
| owner_user_id | UUID | Y | NULL | CUSTOM 소유 회원; SYSTEM은 NULL |
| kind | TEXT | N | 명시 입력 | SYSTEM / CUSTOM |
| display_name | TEXT | N | 명시 입력 | 페르소나 표시 이름; 회원 닉네임 검증 규칙과 별개 |
| definition | JSONB | N | 명시 입력 | 현재 장르 option_id, 시대 option_id, 설명, 지침 설정 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 이름·취향 변경 시각 |

**키·제약**

```sql
PRIMARY KEY (persona_id)
UNIQUE (owner_user_id)
CHECK ((kind='SYSTEM' AND owner_user_id IS NULL) OR (kind='CUSTOM' AND owner_user_id IS NOT NULL))
CHECK (char_length(btrim(display_name)) > 0)
CHECK (kind <> 'CUSTOM' OR (char_length(display_name) BETWEEN 1 AND 20 AND display_name !~ E'[\n\r]'))
CHECK (jsonb_typeof(definition)='object')
FOREIGN KEY (owner_actor_id,owner_user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE
CHECK ((kind='SYSTEM' AND owner_actor_id IS NULL) OR (kind='CUSTOM' AND owner_actor_id IS NOT NULL))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- CUSTOM 소유 actor/user 조합과 회원 권한을 검증. 장르 최소 3개, 시대는 선택.
- 이름·취향 변경은 대화 유지. 사용자 페르소나 삭제 기능은 없고 탈퇴·비회원 만료 정리에서만 행을 지운다.

**다른 서비스 논리 참조**

- owner_user_id → auth.accounts(user_id)（別サービス・物理FKなし）

### chat.recommendation_items — 추천 작품 카드와 이유

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| item_id | UUID | N | 앱 발급 | 추천 카드 행 |
| run_id | UUID | N | 명시 입력 | 소속 추천 |
| rank | SMALLINT | N | 명시 입력 | 1~3 |
| content_id | UUID | N | 명시 입력 | 카탈로그 내부 작품 |
| display_snapshot | JSONB | N | 명시 입력 | 당시 제목·러닝타임·장르·설명·포스터·시청처 등의 카드 정보 |
| reason | TEXT | N | 명시 입력 | 추천 이유 |

**키·제약**

```sql
PRIMARY KEY (item_id)
FOREIGN KEY (run_id) REFERENCES chat.recommendation_runs(run_id) ON DELETE CASCADE
UNIQUE (run_id, rank)
UNIQUE (run_id, content_id)
CHECK (rank BETWEEN 1 AND 3)
CHECK (char_length(btrim(reason)) > 0)
CHECK (jsonb_typeof(display_snapshot)='object')
```

**추가 인덱스**

```sql
CREATE INDEX app_recommendation_items_idx_1 ON chat.recommendation_items (content_id);
```

**처리·삭제/시행 규칙**

- content_id는 작품 내부 UUID 논리 참조. TMDB ID로 직접 대체하지 않음.
- 과거 표시 사본은 보존하고 실제 이동 때 현재 작품 API 링크 확인. 추후 숨김/저작권 정리 정책은 별도.

**다른 서비스 논리 참조**

- content_id → catalog.contents(content_id)（別サービス・物理FKなし）
- content_id → content_db.catalog.contents.content_id (서비스 간 논리참조, FK 없음)

### chat.recommendation_runs — 메시지 또는 장르 버튼에 의한 추천 실행

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| run_id | UUID | N | 앱 발급 | API recommendationId |
| actor_id | UUID | N | 명시 입력 | 결과 소유자 |
| persona_id | UUID | N | 명시 입력 | 추천 페르소나 |
| conversation_id | UUID | Y | NULL | 채팅 추천의 대화; 비메시지 추천은 NULL 가능 |
| chat_request_id | UUID | Y | NULL | 채팅으로 발생한 경우의 요청 |
| input_snapshot | JSONB | N | 명시 입력 | 실제 적용 취향·OTT·최종 조건·문맥·추천 제외 ID(채팅은 같은 대화에서 추천한 작품, 장르 추천은 직전 추천) |
| execution_versions | JSONB | N | '{}'::jsonb | 확인 가능한 모델·프롬프트 등 버전 |
| status | TEXT | N | PROCESSING | PROCESSING / COMPLETED / FAILED |
| result_count | SMALLINT | N | 0 | 최종 추천 작품 수; 처리 중0 |
| notice | TEXT | Y | NULL | 부족·0편·실패 관련 사용자 안내 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 시작 시각 |
| completed_at | TIMESTAMPTZ | Y | NULL | 종료 시각 |

**키·제약**

```sql
PRIMARY KEY (run_id)
UNIQUE (chat_request_id)
FOREIGN KEY (persona_id) REFERENCES chat.personas(persona_id) ON DELETE CASCADE
FOREIGN KEY (conversation_id, actor_id, persona_id) REFERENCES chat.conversations(conversation_id, actor_id, persona_id) ON DELETE CASCADE
FOREIGN KEY (chat_request_id, conversation_id, actor_id, persona_id) REFERENCES chat.chat_requests(chat_request_id, conversation_id, actor_id, persona_id) ON DELETE CASCADE
CHECK (chat_request_id IS NULL OR conversation_id IS NOT NULL)
CHECK (jsonb_typeof(input_snapshot)='object')
CHECK (jsonb_typeof(execution_versions)='object')
CHECK (status IN ('PROCESSING','COMPLETED','FAILED'))
CHECK (result_count BETWEEN 0 AND 3)
CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL))
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
CHECK ((chat_request_id IS NULL AND conversation_id IS NULL) OR (chat_request_id IS NOT NULL AND conversation_id IS NOT NULL))
```

**추가 인덱스**

```sql
CREATE INDEX app_recommendation_runs_idx_1 ON chat.recommendation_runs (actor_id, persona_id, created_at DESC);
CREATE INDEX app_recommendation_runs_idx_2 ON chat.recommendation_runs (conversation_id);
```

**처리·삭제/시행 규칙**

- 채팅 추천이면 request/conversation/actor/persona 전체 조합 FK. 비메시지 추천은 request와conversation 모두 NULL로 저장하는 상세 설계안.
- 채팅 원본 input_snapshot을 같은 값으로 사용, 처리 도중 현재 설정을 다시 읽어 조건을 바꾸지 않음. 일반 대화는 run 없음.
- 시스템 장르 추천은 중복 없는 유효 장르 ID 3개 이상을 접수 전에 검증한다. 커스텀 페르소나 생성·취향 수정도 같은 최소 개수를 적용하며, 자연어 검색 그룹마다 3개를 요구하지 않는다.
- COMPLETED 전에 result_count=자식 개수 확인. rank1..3+UNIQUE로 최대3. 0편 정상·자동완화 없음.
- 직전 1편이상 성공 결과는 다음 추천 제외 기준. 실패/0편은 기존 기준 유지. 동시 다른 경로 추천의 순서는 서버 완료 순서로 고정하는 상세 설계안.

### chat.subject_cleanup_receipts — 탈퇴·비회원 만료의 로컬 쓰기 차단 및 정리 확인

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| subject_id | UUID | N | 명시 입력 | MEMBER는 user_id, GUEST는 actor_id |
| subject_kind | TEXT | N | 명시 입력 | MEMBER / GUEST |
| cleanup_request_id | UUID | N | 명시 입력 | 인증 발급 정리 요청 ID |
| status | TEXT | N | BLOCKED | BLOCKED / COMPLETED |
| blocked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 로컬 쓰기 금지 시각 |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 | 로컬 정리 커밋 시각 |
| purge_after | TIMESTAMPTZ | Y | 명시 입력 | 안전 조건 확인 후 삭제 대상 시각. 미확인 시 NULL, 추가 유예일 없음 |
| replay_safe_after | TIMESTAMPTZ | Y | 명시 입력 | 기존 자격/진행작업/재시도의 유효 재생 상한. 근거 확인 없이 임의 시각 입력 금지 |

**키·제약**

```sql
PRIMARY KEY (subject_kind,subject_id)
UNIQUE (cleanup_request_id)
CHECK (subject_kind IN ('MEMBER','GUEST'))
CHECK (status IN ('BLOCKED','COMPLETED'))
CHECK ((status='COMPLETED') = (completed_at IS NOT NULL))
CHECK (completed_at IS NULL OR completed_at >= blocked_at)
CHECK ((status='BLOCKED' AND purge_after IS NULL) OR (status='COMPLETED' AND (purge_after IS NULL OR (replay_safe_after IS NOT NULL AND purge_after >= completed_at AND purge_after >= replay_safe_after))))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 별도 서비스의 뒤늦은 요청 재생성 차단을 위한 상세설계 추가. 대상별 동일 로컬 잠금으로 정리와 개인정보 쓰기를 직렬화.
- 멱등 같은 요청은 재사용. 계정 ID를 로그에 노출하지 않고 보호 저장. 잔여 차단표도 개인정보이므로 영구 보관 아님.
- 근거 재검토안: 로컬 삭제 후에도 인증 차단·필요 회신·기존 요청/작업/재시도의 쓰기 가능성이 남으면 최소 차단표만 유지한다. 안전 조건과 실제 replay_safe_after를 확인하면 추가 유예일 없이 삭제한다. NULL은 미확인이며 영구보관 허용이 아니다. 지연 경보·복구 및 삭제 후 계정 부재 시 쓰기 거부가 필수다.  

**다른 서비스 논리 참조**

- cleanup_request_id → 인증 탈퇴/만료 정리 작업 ID (물리FK 없음)

### chat.user_content_states — 회원의 찜·직접 봤어요

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 회원의 로컬 이용 주체 |
| user_id | UUID | N | 명시 입력 | 인증 회원 ID |
| content_id | UUID | N | 명시 입력 | 작품 내부 ID |
| is_bookmarked | BOOLEAN | N | false | 찜 여부 |
| is_watched | BOOLEAN | N | false | 직접 표시한 봤어요 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각 |

**키·제약**

```sql
PRIMARY KEY (user_id,content_id)
FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX content_states_actor_idx ON chat.user_content_states(actor_id);
```

**처리·삭제/시행 규칙**

- 회원 전용. 클릭으로 is_watched를 바꾸지 않음. 둘다 false인 행은 제거 가능하나 동시 갱신을 잠금/UPSERT로 직렬화.
- 북마크/봤어요의 PUT은 목표 상태를 전달하고 다른 상태를 유지. 별점·리뷰 필드 없음.

**다른 서비스 논리 참조**

- content_id → catalog.contents.content_id
- content_id → content_db.catalog.contents.content_id (서비스 간 논리참조, FK 없음)

### chat.user_ott_providers — 회원 이용 OTT 설정의 단일 원본

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 해당 MEMBER의 채팅 이용 주체 |
| user_id | UUID | N | 명시 입력 | 설정 회원 |
| ott_provider_id | UUID | N | 명시 입력 | 이용 OTT; catalog.ott_providers의 공통 UUID 논리참조(다른DB 물리FK 없음) |
| is_active | BOOLEAN | N | true | 추천 필터에 적용할 선택 상태 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 선택 변경 시각 |

**키·제약**

```sql
PRIMARY KEY (user_id, ott_provider_id)
FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX app_user_ott_providers_idx_1 ON chat.user_ott_providers (ott_provider_id);
```

**처리·삭제/시행 규칙**

- 로그인 자격에서 actor/user를 결정, 요청 본문 ID를 신뢰하지 않음. GUEST는 user_id NOT NULL 및 복합 FK로 금지.

**다른 서비스 논리 참조**

- user_id → auth.accounts(user_id)（別サービス・物理FKなし）
- ott_provider_id → catalog.ott_providers(ott_provider_id)（別サービス・物理FKなし）
- ott_provider_id → content_db.catalog.ott_providers.ott_provider_id (논리참조)

### chat.recommendation_watch_clicks — 추천 작품 시청처 최초 클릭 증명

DB: `chat_db` · [회원별 작품 별점 DB 계약](회원별_작품_별점_DB_계약.md)

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 시청처를 클릭한 chat 참가자 |
| content_id | UUID | N | 명시 입력 | 추천에 포함된 공용 작품 ID |
| first_clicked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 처음 증명된 시청처 클릭 시각 |

**키·제약**

```sql
PRIMARY KEY (actor_id, content_id)
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
```

**추가 인덱스**

```sql
CREATE INDEX recommendation_watch_clicks_page_idx ON chat.recommendation_watch_clicks (actor_id, first_clicked_at DESC, content_id ASC);
```

**처리·삭제/시행 규칙**

- 본인 소유의 성공 추천에 작품이 포함됐는지 검증한다. 링크 확인 후 시청 요약과 증명을 한 트랜잭션으로 저장하며 재클릭 시 최초 시각을 유지한다.
- 대화·추천 이력을 삭제해도 증명은 유지한다. 참가자 삭제 시 증명도 함께 삭제한다. 기존 클릭 요약은 소급 변환하지 않는다.
- 작품 영구 삭제는 content에서 처리하며 작품 UUID는 재사용하지 않는다.

**다른 서비스 논리 참조**

- content_id → content_db.catalog.contents.content_id (논리 참조, 물리 FK 없음)

### chat.watch_click_summaries — 유효 시청처 클릭의 최초·최근 요약

DB: `chat_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| actor_id | UUID | N | 명시 입력 | 회원/비회원 로컬 이용 주체 |
| content_id | UUID | N | 명시 입력 | 작품 내부 ID |
| first_clicked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 첫 유효 클릭 |
| last_clicked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 가장 최근 새 클릭 |
| last_ott_provider_id | UUID | N | 명시 입력 | 최근 검증된 시청처 ID; catalog.ott_providers의 공통 UUID 논리참조(다른DB 물리FK 없음) |

**키·제약**

```sql
PRIMARY KEY (actor_id,content_id)
FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE
CHECK (last_clicked_at >= first_clicked_at)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 작품 API로 현재 링크를 먼저 확인하고, 로컬 정리 차단 상태 재확인 후 클릭·중복키 결과를 함께 커밋. 외부 I/O 중 로컬 DB 잠금 유지 금지.
- 동일 중복키 재전송은 last_clicked_at 갱신 안 함. guest 만료 시 삭제.

**다른 서비스 논리 참조**

- content_id → catalog.contents.content_id
- last_ott_provider_id → catalog.ott_providers.ott_provider_id
- content_id → content_db.catalog.contents.content_id (서비스 간 논리참조, FK 없음)
- last_ott_provider_id → content_db.catalog.ott_providers.ott_provider_id (논리참조)

### catalog.preference_options — 유형·장르·시대·국가·상황·기분·분류 선택지

DB: `content_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| option_id | UUID | N | 앱 발급 | API 선택지 ID |
| kind | TEXT | N | 명시 입력 | CONTENT_TYPE / GENRE / ERA / COUNTRY / SITUATION / MOOD / CATEGORY / SUBCATEGORY |
| code | TEXT | N | 명시 입력 | kind 안의 고유 코드 |
| label | TEXT | N | 명시 입력 | 표시 이름 |
| parent_option_id | UUID | Y | NULL | 장르의 콘텐츠 유형, 하위 분류의 상위 분류 |
| sort_order | INTEGER | N | 0 | 목록 표시 순서 |
| is_active | BOOLEAN | N | true | 선택 가능 여부 |

**키·제약**

```sql
PRIMARY KEY (option_id)
UNIQUE (kind, code)
FOREIGN KEY (parent_option_id) REFERENCES catalog.preference_options(option_id) ON DELETE RESTRICT
CHECK (kind IN ('CONTENT_TYPE','GENRE','ERA','COUNTRY','SITUATION','MOOD','CATEGORY','SUBCATEGORY'))
CHECK (parent_option_id IS NULL OR parent_option_id <> option_id)
```

**추가 인덱스**

```sql
CREATE INDEX catalog_preference_options_idx_1 ON catalog.preference_options (parent_option_id, sort_order);
```

**처리·삭제/시행 규칙**

- kind/parent 관계·비순환·실제 코드 검증은 카탈로그 서비스. 비활성화로 기존 ID를 지우지 않음.
- 시대(REC_SETUP-005)는 2026-12-08부터 Won't다. 새 화면은 시대를 묻지 않는다. 다만 구버전 화면과 검색 함수 v2 복귀를 위해 전환 기간 동안 ERA 선택지와 저장된 값을 유지한다(#157). v2에서는 추천 서비스가 ERA 선택지를 release_date_ranges로 바꿔 검색에 적용하고, 상관없어요는 조건 없음이다. 선호 국가는 COUNTRY 선택지로 둔다: code는 ISO 3166-1 대문자 2자이고 catalog.countries에 있는 코드만 쓴다(FK 없음, 카탈로그 서비스가 검증). label은 한국어 이름, sort_order는 화면 순서다(REC_SETUP-003, API-CONTENT-001 countries, 2026-12-08 #157). 지역·제외장르·제외 국가 취향은 저장하지 않는다.
- GENRE는 preference_option_genres에서 N:M 연결. 상위 분류별 분리된 조건그룹을 유지하고 OR/AND는 수용 기록에 따름. 새 tmdb_genre_id/rag_mapping 컬럼을 병행 추가하지 않음.
- 복합 검색 규칙은 매핑 seed·버전 관리의 일부이며, 새 함수 입력에 분류별 그룹을 보존. 그룹 단독 선택·미지원 분류를 허용한다고 추측하지 않고 유효 GENRE 선택 조건으로 검증.

### catalog.recent_searches — 회원별 최근 검색어 최대3개

DB: `content_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| recent_search_id | UUID | N | 앱 발급 | API recentSearchId |
| user_id | UUID | N | 명시 입력 | 검색 회원 |
| query | TEXT | N | 명시 입력 | 실행한 검색어; 앞뒤 공백 제거 후 저장 |
| searched_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 마지막 재검색 시각 |
| sort_sequence | BIGINT | N | DB identity 또는 증가값 | 동일 시각 순서를 구분; 재검색에도 새 순번 |

**키·제약**

```sql
PRIMARY KEY (recent_search_id)
UNIQUE (user_id, query)
CHECK (char_length(btrim(query)) > 0)
```

**추가 인덱스**

```sql
CREATE INDEX app_recent_searches_idx_1 ON catalog.recent_searches (user_id, sort_sequence DESC);
```

**처리·삭제/시행 규칙**

- 회원별 로컬 advisory lock 또는 정리 차단 행 잠금으로 UPSERT·최대3개 정리. 인증 accounts 행 잠금 금지.
- trim 후 동일 문자열 재검색은 시각/순번 갱신. 검색 성공0건도 저장, 오류는 미저장. 비회원 미저장.
- 개별/전체 삭제 및 탈퇴 정리 지원.

**다른 서비스 논리 참조**

- user_id → auth.accounts(user_id)（別サービス・物理FKなし）

### catalog.search_daily_counts — 인기 검색어 일별 집계

DB: `content_db` · v0.0.21 제품 결정

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| search_date | DATE | N | 명시 입력 | KST 검색 날짜 |
| query | TEXT | N | 명시 입력 | 정규화한 검색어 |
| search_count | BIGINT | N | 0 | 해당 날짜 검색 횟수 |

**키·제약**

```sql
PRIMARY KEY (search_date, query)
CHECK (char_length(btrim(query)) BETWEEN 1 AND 100)
CHECK (search_count >= 0)
```

**추가 인덱스**

```sql
CREATE INDEX catalog_search_daily_counts_idx_1 ON catalog.search_daily_counts (search_date, search_count DESC);
```

**처리·삭제/시행 규칙**

- 서비스 검색 기록을 일 단위로 집계한다. 사용자 식별자는 저장하지 않는다.
- 통합 검색(API-CONTENT-003)에서 성공한 검색 가운데 `type`이 `all`(보내지 않은 경우 포함)이고 `cursor`가 없는 요청만 1회로 센다. 화면이 작품을 찾으려고 `type=content`로 부른 요청은 세지 않는다 (ureka-docs#192).

### catalog.subject_cleanup_receipts — 탈퇴·비회원 만료의 로컬 쓰기 차단 및 정리 확인

DB: `content_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| subject_id | UUID | N | 명시 입력 | MEMBER는 user_id, GUEST는 actor_id |
| subject_kind | TEXT | N | 명시 입력 | MEMBER / GUEST |
| cleanup_request_id | UUID | N | 명시 입력 | 인증 발급 정리 요청 ID |
| status | TEXT | N | BLOCKED | BLOCKED / COMPLETED |
| blocked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 로컬 쓰기 금지 시각 |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 | 로컬 정리 커밋 시각 |
| purge_after | TIMESTAMPTZ | Y | 명시 입력 | 안전 조건 확인 후 삭제 대상 시각. 미확인 시 NULL, 추가 유예일 없음 |
| replay_safe_after | TIMESTAMPTZ | Y | 명시 입력 | 기존 자격/진행작업/재시도의 유효 재생 상한. 근거 확인 없이 임의 시각 입력 금지 |

**키·제약**

```sql
PRIMARY KEY (subject_kind,subject_id)
UNIQUE (cleanup_request_id)
CHECK (subject_kind IN ('MEMBER','GUEST'))
CHECK (status IN ('BLOCKED','COMPLETED'))
CHECK ((status='COMPLETED') = (completed_at IS NOT NULL))
CHECK (completed_at IS NULL OR completed_at >= blocked_at)
CHECK ((status='BLOCKED' AND purge_after IS NULL) OR (status='COMPLETED' AND (purge_after IS NULL OR (replay_safe_after IS NOT NULL AND purge_after >= completed_at AND purge_after >= replay_safe_after))))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 별도 서비스의 뒤늦은 요청 재생성 차단을 위한 상세설계 추가. 대상별 동일 로컬 잠금으로 정리와 개인정보 쓰기를 직렬화.
- 멱등 같은 요청은 재사용. 계정 ID를 로그에 노출하지 않고 보호 저장. 잔여 차단표도 개인정보이므로 영구 보관 아님.
- 근거 재검토안: 로컬 삭제 후에도 인증 차단·필요 회신·기존 요청/작업/재시도의 쓰기 가능성이 남으면 최소 차단표만 유지한다. 안전 조건과 실제 replay_safe_after를 확인하면 추가 유예일 없이 삭제한다. NULL은 미확인이며 영구보관 허용이 아니다. 지연 경보·복구 및 삭제 후 계정 부재 시 쓰기 거부가 필수다.  이 서비스는 원래 guest 최근 검색을 저장하지 않으므로 guest 레코드를 새로 생성하지 않음.

**다른 서비스 논리 참조**

- cleanup_request_id → 인증 탈퇴/만료 정리 작업 ID (물리FK 없음)

### ops.alerts — 자동 감지 상태와 운영자 확인

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| alert_id | UUID | N | 앱 발급 | API alertId |
| fingerprint | TEXT | N | 명시 입력 | Alertmanager 중복 수신 식별자 |
| title | TEXT | N | 명시 입력 | 검증·정제한 alertname/요약 제목 |
| feature | TEXT | N | 명시 입력 | 자동 감지 대상 Feature; AUTH 제외 |
| environment | TEXT | N | 명시 입력 | 배포 환경 label |
| evidence_summary | TEXT | N | 명시 입력 | 검증한 요약만 저장; 내부 오류 원문 없음 |
| detection_status | TEXT | N | 명시 입력 | FIRING / RESOLVED / UNKNOWN |
| review_status | TEXT | N | UNREVIEWED | UNREVIEWED / IN_REVIEW / REVIEWED |
| first_detected_at | TIMESTAMPTZ | N | 최초 startsAt | 첫 감지 시각; 반복 수신 시 불변 |
| last_updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 최신 감지·확인·연결 변경 시 서버 갱신 |
| signal_starts_at | TIMESTAMPTZ | N | startsAt | 현재 감지 회차 시작; 역순 판별용 |
| signal_ends_at | TIMESTAMPTZ | Y | NULL | resolved 신호 종료; firing은NULL 정규화 |
| reviewer_user_id | UUID | Y | NULL | 확인 담당자의 계정 논리 참조 |
| reviewer_ref | TEXT | Y | NULL | API reviewer 표시 식별자 |
| review_started_at | TIMESTAMPTZ | Y | NULL | 확인 시작; 바로 종료한 경우NULL 허용 |
| review_note | TEXT | Y | NULL | 확인 종료 사유 |
| incident_id | UUID | Y | NULL | 연결된 장애는 최대1개 |
| review_completed_at | TIMESTAMPTZ | Y | 명시 입력 | 확인 종료 서버 시각 |
| retain_until | TIMESTAMPTZ | Y | 명시 입력 | 확인 완료/마지막 변경 및 연결 장애 보존을 고려한 삭제 하한 |

**키·제약**

```sql
PRIMARY KEY (alert_id)
UNIQUE (fingerprint)
FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE RESTRICT
CHECK (feature IN ('SYSTEM_REC','CUSTOM_REC_CHAT','CUSTOM_PERSONA_CREATE','CHAT_HISTORY','SEARCH','SYSTEM_CHAT','AUTH') AND feature <> 'AUTH')
CHECK (char_length(btrim(fingerprint))>0 AND char_length(btrim(title))>0 AND char_length(btrim(environment))>0 AND char_length(btrim(evidence_summary))>0)
CHECK (detection_status IN ('FIRING','RESOLVED','UNKNOWN'))
CHECK (review_status IN ('UNREVIEWED','IN_REVIEW','REVIEWED'))
CHECK (review_status <> 'IN_REVIEW' OR (reviewer_ref IS NOT NULL AND review_started_at IS NOT NULL))
CHECK (review_status <> 'REVIEWED' OR (reviewer_ref IS NOT NULL AND review_note IS NOT NULL AND char_length(btrim(review_note))>0))
CHECK ((review_status='REVIEWED') = (review_completed_at IS NOT NULL))
```

**추가 인덱스**

```sql
CREATE INDEX ops_alerts_list_idx ON ops.alerts (review_status, last_updated_at DESC, alert_id);
CREATE INDEX ops_alerts_incident_idx ON ops.alerts (incident_id);
CREATE INDEX ops_alerts_filter_idx ON ops.alerts (feature, detection_status);
```

**처리·삭제/시행 규칙**

- fingerprint 동일 반복은 감지 신호만 갱신, reviewer/연결장애를 덮어쓰지 않음. 재발·역순 비교는 CN 계약 대조.
- UNREVIEWED→IN_REVIEW→REVIEWED, 직접 종료 허용/사유 필수. 자동 신호 해제는 장애 복구가 아님.
- 알림은 한 장애만, 장애는 여러 알림. 같은 연결 멱등, 타 장애/종료 장애 연결 거절.
- 진행 중 신호 또는 미확인 기록은 삭제하지 않음. 연결 장애가 보존 중이면 함께 보존 후 로컬 관계 역순으로 정리.

**다른 서비스 논리 참조**

- reviewer_user_id → auth.accounts(user_id)（別サービス・物理FKなし）

### ops.idempotency_keys — 운영 장애 등록 요청 중복 방지

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| idempotency_id | UUID | N | 앱 발급 | 중복 관리 ID |
| admin_user_id | UUID | N | 명시 입력 | 인증 관리자 계정 ID 논리 참조 |
| endpoint_key | TEXT | N | 명시 입력 | 메서드+라우트 템플릿; 운영 장애 등록 endpoint의 실제 메서드/라우트 사용 |
| key_hash | TEXT | N | 명시 입력 | Idempotency-Key 해시 |
| request_hash | TEXT | N | 명시 입력 | 실제 경로 인자+정규화 본문의 지문 |
| status | TEXT | N | PROCESSING | PROCESSING / COMPLETED / FAILED / INVALIDATED |
| result_ref | JSONB | N | '{}'::jsonb | incident_id 등 운영 장애의 최소 복구 참조; 민감 본문 중복 저장 최소화 |
| http_status | SMALLINT | Y | NULL | 재사용할 최종 HTTP 상태 |
| response_snapshot | JSONB | Y | NULL | 장애 등록 결과 등 재사용할 최소 JSON 응답 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 최초 접수 |
| expires_at | TIMESTAMPTZ | N | created_at + 24시간 | 중복 보장 종료 |

**키·제약**

```sql
PRIMARY KEY (idempotency_id)
UNIQUE (admin_user_id,endpoint_key,key_hash)
CHECK (status IN ('PROCESSING','COMPLETED','FAILED','INVALIDATED'))
CHECK (expires_at > created_at)
CHECK (jsonb_typeof(result_ref)='object')
CHECK (response_snapshot IS NULL OR jsonb_typeof(response_snapshot)='object')
```

**추가 인덱스**

```sql
CREATE INDEX ops_idempotency_expiry_idx ON ops.idempotency_keys(expires_at);
```

**처리·삭제/시행 규칙**

- 중복키 보장24시간은 원문 계승 설계값. incident_id 등 최소 참조만 저장.
- 재전송 시 현재 ADMIN 권한부터 확인. 장애+영향기능+연결+timeline+중복 응답 저장은 같은 ops 트랜잭션.
- 운영자 탈퇴 개인정보 정리 때 개인 캐시·키 기록은 제거하며 일반 장애 이력·법정 이력과 구분.

**다른 서비스 논리 참조**

- admin_user_id → auth.accounts.user_id

### ops.incident_features — 장애 영향 기능

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| incident_id | UUID | N | 명시 입력 | 장애 FK |
| feature | TEXT | N | 명시 입력 | API Feature enum |

**키·제약**

```sql
PRIMARY KEY (incident_id, feature)
FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE CASCADE
CHECK (feature IN ('SYSTEM_REC','CUSTOM_REC_CHAT','CUSTOM_PERSONA_CREATE','CHAT_HISTORY','SEARCH','SYSTEM_CHAT','AUTH'))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 최소 1개는 동일 트랜잭션·지연 검증 대상. 배열 전체 교체, 중복은 PK로 금지.

### ops.incident_timeline — 조치 메모와 불변 변경 이력

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| entry_id | UUID | N | 앱 발급 | 내부 timeline 순서 ID; NOTE의 API noteId |
| incident_id | UUID | N | 명시 입력 | 장애 FK |
| type | TEXT | N | 명시 입력 | NOTE / STATUS / EDIT / LINK |
| author_user_id | UUID | Y | NULL | 서버의 현재 관리자 논리 참조; 탈퇴 시NULL |
| author_ref | TEXT | N | 서버 결정 | API author용 표시 식별자 |
| text | TEXT | N | 명시 입력 | 정제된 메모 또는 서버 생성 변경 요약 |
| details | JSONB | N | '{}'::jsonb | 정제된 변경 필드·알림 ID 등 기계 판독용; 민감 원문 금지 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 서버 기록 시각 |

**키·제약**

```sql
PRIMARY KEY (entry_id)
FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE RESTRICT
CHECK (type IN ('NOTE','STATUS','EDIT','LINK'))
CHECK (char_length(btrim(author_ref))>0 AND char_length(btrim(text))>0)
CHECK (jsonb_typeof(details)='object')
```

**추가 인덱스**

```sql
CREATE INDEX ops_incident_timeline_order_idx ON ops.incident_timeline (incident_id, created_at, entry_id);
```

**처리·삭제/시행 규칙**

- 정상 API에서는 append-only. 장애 변경과 동일 트랜잭션에서 type별 이력 작성. NOTE 추가는 종료 후도 허용.
- 법정 개인정보 접속/권한 이력의 대체 테이블이 아니다.
- 탈퇴 시 일반 표시 author_user_id NULL·author_ref는 탈퇴한 운영자. 정정 권한은 개인정보 정리 전용 작업에만 부여하고 본문 민감정보 별도 정리.
- 연결 장애 보존 완료 후 timeline→영향기능→연결알림→장애 순으로 삭제. 새 메모 경합은 장애 잠금 후 retain_until 재검사.

**다른 서비스 논리 참조**

- author_user_id → auth.accounts(user_id)（別サービス・物理FKなし）

### ops.incidents — 장애 대응·복구 확인

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| incident_id | UUID | N | 앱 발급 | API incidentId |
| title | TEXT | N | 명시 입력 | 장애 제목·trim 후 비빈값 |
| status | TEXT | N | CHECKING | CHECKING / RESPONDING / RECOVERED |
| impact | TEXT | N | 명시 입력 | 영향 요약 |
| occurred_at | TIMESTAMPTZ | Y | NULL | 발생 시각 미확인 허용 |
| expected_recovery_at | TIMESTAMPTZ | Y | NULL | 복구 예정 미정 허용 |
| notice_status | TEXT | N | UNKNOWN | UNKNOWN / NONE / ACTIVE / ENDED |
| notice_message | TEXT | Y | NULL | 실제 공지 게시 동작이 아닌 안내 기록 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 등록 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 내용·상태·연결·메모 변경 시 서버 갱신 |
| recovered_at | TIMESTAMPTZ | Y | NULL | 요청의 실제 복구 확인 시각 |
| recovery_note | TEXT | Y | NULL | 복구 확인 내용 |
| confirmed_by_user_id | UUID | Y | NULL | 복구 확인자의 계정 논리 참조; 일반 표시 정리 |
| confirmed_by_ref | TEXT | Y | NULL | API confirmedBy용 운영자 표시 식별 문자열 |
| closed_recorded_at | TIMESTAMPTZ | Y | 명시 입력 | 서버가 복구 종료를 커밋한 시각, 사용자 입력 recovered_at과 구분 |
| retain_until | TIMESTAMPTZ | Y | 명시 입력 | 종료/추가 기록을 고려한 내부1년 삭제 가능 하한 |

**키·제약**

```sql
PRIMARY KEY (incident_id)
CHECK (status IN ('CHECKING','RESPONDING','RECOVERED'))
CHECK (char_length(btrim(title)) > 0 AND char_length(btrim(impact)) > 0)
CHECK (notice_status IN ('UNKNOWN','NONE','ACTIVE','ENDED'))
CHECK (notice_status <> 'ACTIVE' OR (notice_message IS NOT NULL AND char_length(btrim(notice_message))>0))
CHECK ((status='RECOVERED' AND recovered_at IS NOT NULL AND recovery_note IS NOT NULL AND char_length(btrim(recovery_note))>0 AND confirmed_by_ref IS NOT NULL) OR (status<>'RECOVERED' AND recovered_at IS NULL AND recovery_note IS NULL AND confirmed_by_user_id IS NULL AND confirmed_by_ref IS NULL))
CHECK (updated_at >= created_at)
CHECK ((status='RECOVERED') = (closed_recorded_at IS NOT NULL))
CHECK (retain_until IS NULL OR closed_recorded_at IS NOT NULL)
```

**추가 인덱스**

```sql
CREATE INDEX ops_incidents_status_idx ON ops.incidents (status, updated_at DESC, incident_id);
```

**처리·삭제/시행 규칙**

- CHECKING↔RESPONDING, RECOVERED는 복구 API만 진입. 종료 후 수정/연결/상태 변경 거절, 추가 NOTE만 허용.
- 영향기능 최소 1개와 UPDATE+timeline은 트랜잭션으로 검증. 단순 CHECK로 자식 수 보장했다고 하지 않음.
- 보존은 종료/확인완료 후1년 내부정책. 종료 후 NOTE는 retain_until을 새 기록+1년 이상으로 갱신하는 세부 설계안. 법정 이력에는 별도 기간 적용.
- 일반 운영자 표시를 정리해도 복구 확인 사실/시각을 지우지 않는다.

**다른 서비스 논리 참조**

- confirmed_by_user_id → auth.accounts(user_id)（別サービス・物理FKなし）

### ops.subject_cleanup_receipts — 탈퇴·비회원 만료의 로컬 쓰기 차단 및 정리 확인

DB: `ops_db` · v0.0.18 전체 속성 계승 + 명시된 통합명 변경

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| subject_id | UUID | N | 명시 입력 | MEMBER는 user_id, GUEST는 actor_id |
| subject_kind | TEXT | N | 명시 입력 | MEMBER / GUEST |
| cleanup_request_id | UUID | N | 명시 입력 | 인증 발급 정리 요청 ID |
| status | TEXT | N | BLOCKED | BLOCKED / COMPLETED |
| blocked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 로컬 쓰기 금지 시각 |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 | 로컬 정리 커밋 시각 |
| purge_after | TIMESTAMPTZ | Y | 명시 입력 | 안전 조건 확인 후 삭제 대상 시각. 미확인 시 NULL, 추가 유예일 없음 |
| replay_safe_after | TIMESTAMPTZ | Y | 명시 입력 | 기존 자격/진행작업/재시도의 유효 재생 상한. 근거 확인 없이 임의 시각 입력 금지 |

**키·제약**

```sql
PRIMARY KEY (subject_kind,subject_id)
UNIQUE (cleanup_request_id)
CHECK (subject_kind IN ('MEMBER','GUEST'))
CHECK (status IN ('BLOCKED','COMPLETED'))
CHECK ((status='COMPLETED') = (completed_at IS NOT NULL))
CHECK (completed_at IS NULL OR completed_at >= blocked_at)
CHECK ((status='BLOCKED' AND purge_after IS NULL) OR (status='COMPLETED' AND (purge_after IS NULL OR (replay_safe_after IS NOT NULL AND purge_after >= completed_at AND purge_after >= replay_safe_after))))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 별도 서비스의 뒤늦은 요청 재생성 차단을 위한 상세설계 추가. 대상별 동일 로컬 잠금으로 정리와 개인정보 쓰기를 직렬화.
- 멱등 같은 요청은 재사용. 계정 ID를 로그에 노출하지 않고 보호 저장. 잔여 차단표도 개인정보이므로 영구 보관 아님.
- 근거 재검토안: 로컬 삭제 후에도 인증 차단·필요 회신·기존 요청/작업/재시도의 쓰기 가능성이 남으면 최소 차단표만 유지한다. 안전 조건과 실제 replay_safe_after를 확인하면 추가 유예일 없이 삭제한다. NULL은 미확인이며 영구보관 허용이 아니다. 지연 경보·복구 및 삭제 후 계정 부재 시 쓰기 거부가 필수다.  

**다른 서비스 논리 참조**

- cleanup_request_id → 인증 탈퇴/만료 정리 작업 ID (물리FK 없음)

### catalog.contents — 영화·TV 공통 작품 원장

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 | 작품 서비스 발급 공통 내부키 |
| media_type | TEXT | N | 명시 입력 | movie / tv |
| content_type | TEXT | N | 명시 입력 | 서비스 화면 작품 분류 코드; MOVIE / ANIMATION / VARIETY / FACTUAL / STAGE |
| content_type_kind | TEXT | Y | 'CONTENT_TYPE' 생성 | preference_options 복합 FK 판별자; 상수 생성식으로 항상 값이 생기지만 migration에 명시적 NOT NULL은 없음 |
| title | TEXT | N | 명시 입력 | 공통 표시 제목 |
| original_title | TEXT | N | 명시 입력 | 영화 원제/TV 원어 제목 정규화 |
| overview | TEXT | N | 명시 입력 | 줄거리; 미완성 작품은 정식 검색 활성화 금지 |
| tagline | TEXT | Y | 명시 입력 | 원천 태그라인 |
| content_group | TEXT | Y | 명시 입력 | 원천/서비스 보조 분류; media_type/장르를 대체하지 않음 |
| initial_release_date | DATE | Y | 명시 입력 | 영화 최초개봉/TV 첫공개일; 원천 미상은NULL, 기간필터에서 제외 |
| original_language | TEXT | Y | 명시 입력 | 원천 소문자 2자리 언어코드, 미상NULL |
| status | TEXT | Y | 명시 입력 | 원천 개봉/방영 상태; 검색처리 status와 다름 |
| vote_average | NUMERIC(5,3) | N | 0 | 원천 평균평점 0~10 |
| vote_count | INTEGER | N | 0 | 원천 투표수 |
| popularity | DOUBLE PRECISION | N | 0 | 유한한 비음수 원천인기도 |
| poster_path | TEXT | Y | 명시 입력 | 원천 포스터 상대경로 |
| backdrop_path | TEXT | Y | 명시 입력 | 원천 배경 이미지 상대경로 |
| is_adult | BOOLEAN | N | false | 원천 성인물 표시 |
| video_key | TEXT | Y | 명시 입력 | 대표 영상 외부 키 |
| video_name | TEXT | Y | 명시 입력 | 대표 영상 이름 |
| video_type | TEXT | Y | 명시 입력 | Trailer/Teaser/Clip |
| video_site | TEXT | Y | 명시 입력 | 대표 영상 사이트 |
| video_official | BOOLEAN | Y | 명시 입력 | 대표 영상 공식 여부 |
| video_language | TEXT | Y | 명시 입력 | 대표 영상 언어코드 |
| video_published_at | TIMESTAMPTZ | Y | 명시 입력 | 대표 영상 게시 시각 |
| video_url | TEXT | Y | 명시 입력 | 대표 영상 URL |
| is_searchable | BOOLEAN | N | false | 파생 검색자격; 전용 갱신경로만 변경 |
| search_excluded_at | TIMESTAMPTZ | Y | CURRENT_TIMESTAMP | 현재 검색불가 시작; searchable이면NULL |
| manual_hidden | BOOLEAN | N | false | 운영 수동숨김; 기존 AI 명칭 유지 예외 |
| policy_excluded | BOOLEAN | N | false | 정책제외; 기존 AI 명칭 유지 예외 |
| fetched_at_utc | TIMESTAMPTZ | N | 명시 입력 | 원천 최종수집시각; 기존 AI 명칭 유지 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각; 앱 또는 갱신 trigger 의무 |
| backdrop_path | TEXT | Y | 명시 입력 | 원천 배경 이미지 상대경로 |
| is_adult | BOOLEAN | N | false | 원천 성인물 표시 |

**키·제약**

```sql
PRIMARY KEY (content_id)
UNIQUE (content_id, media_type)
CHECK (media_type IN ('movie','tv'))
FOREIGN KEY (content_type_kind, content_type) REFERENCES catalog.preference_options(kind, code) ON DELETE RESTRICT
CHECK (char_length(btrim(title)) > 0)
CHECK (char_length(btrim(original_title)) > 0)
CHECK (char_length(btrim(overview)) > 0)
CHECK (tagline IS NULL OR char_length(btrim(tagline)) > 0)
CHECK (content_group IS NULL OR char_length(btrim(content_group)) > 0)
CHECK (poster_path IS NULL OR char_length(btrim(poster_path)) > 0)
CHECK (backdrop_path IS NULL OR char_length(btrim(backdrop_path)) > 0)
CHECK (video_key IS NULL OR char_length(btrim(video_key)) > 0)
CHECK (video_name IS NULL OR char_length(btrim(video_name)) > 0)
CHECK (video_site IS NULL OR char_length(btrim(video_site)) > 0)
CHECK (video_type IS NULL OR video_type IN ('Trailer','Teaser','Clip'))
CHECK (video_language IS NULL OR video_language ~ '^[a-z]{2}$')
CHECK (video_url IS NULL OR video_url ~ '^https://[^[:space:]]+$')
CHECK ((video_key IS NULL AND video_name IS NULL AND video_type IS NULL AND video_site IS NULL AND video_official IS NULL AND video_language IS NULL AND video_published_at IS NULL AND video_url IS NULL) OR (video_key IS NOT NULL AND video_name IS NOT NULL AND video_type IS NOT NULL AND video_site IS NOT NULL AND video_official IS NOT NULL AND video_language IS NOT NULL AND video_published_at IS NOT NULL AND video_url IS NOT NULL))
CHECK (status IS NULL OR char_length(btrim(status)) > 0)
CHECK (original_language IS NULL OR original_language ~ '^[a-z]{2}$')
CHECK (vote_average BETWEEN 0 AND 10)
CHECK (vote_count >= 0)
CHECK (popularity >= 0 AND popularity < 'Infinity'::double precision)
CHECK ((is_searchable AND search_excluded_at IS NULL AND NOT manual_hidden AND NOT policy_excluded) OR (NOT is_searchable AND search_excluded_at IS NOT NULL))
CHECK (backdrop_path IS NULL OR char_length(btrim(backdrop_path)) > 0)
```

**추가 인덱스**

```sql
CREATE INDEX catalog_contents_media_date_idx ON catalog.contents (media_type, initial_release_date) WHERE is_searchable;
CREATE INDEX catalog_contents_searchable_idx ON catalog.contents (content_id) WHERE is_searchable;
```

**처리 규칙**

- `media_type`은 원천 작품 구조 유형(`movie`/`tv`), `content_type`은 서비스 화면 작품 분류이며 서로 독립이다. 예를 들어 영화와 TV 모두 `content_type='ANIMATION'`일 수 있다.
- 최신 공통 staging CSV의 `primary_category`는 원본을 바꾸지 않고 ingest 경계에서 `content_type`으로 매핑한다: `MOVIE_DRAMA→MOVIE`, `ANIMATION→ANIMATION`, `VARIETY→VARIETY`, `CURRENT_AFFAIRS_EDUCATION→FACTUAL`.
- 지원 범위는 위 4개다. 빈 값이나 `STAGE`를 포함한 정의되지 않은 `primary_category`는 `media_type`·장르·표시명으로 추론하지 않고 quarantine한다. 매핑 변경은 버전을 올리고 기존 작품 재분류 여부를 별도 결정한다.
- API `contentTypeId`는 `contents.content_type` 코드 문자열이 아니라 `preference_options(kind='CONTENT_TYPE', code=contents.content_type).option_id` UUID다.

**처리·삭제/시행 규칙**

- 공통 UUID는 재사용하지 않는다. 원천ID는 content_external_ids에 분리하고 같은 번호의 movie/tv를 구별한다.
- 기존 v2.1 공통메타데이터를 보존했다. TV에서 원천일자/언어/상태 미상은NULL 허용하는 CN 상세기준이며 완성데이터가 있다고 가정하지 않는다.
- 검색 가능 상태는 활성OTT 현재 제공·완료활성임베딩·정책을 전용갱신경로에서 검사. 행CHECK만으로 교차표조건을 보장하지 않는다.
- soft 숨김/OTT이탈/벡터실패는UUID삭제사유가 아니다. 개인정보 탈퇴는 공용작품을 삭제하지 않음.
- 대표 영상은 콘텐츠당 최대 1개. Trailer → Teaser → Clip 순으로 선택하며 모두 없으면 video_* 8개는 전부 NULL이다.
- 영화/TV 상세에는 영상 컬럼을 두지 않고 별도 content_videos 테이블도 만들지 않는다.

### catalog.member_content_ratings — 회원별 작품 별점·한줄평

DB: `content_db` · [회원별 작품 별점 DB 계약](회원별_작품_별점_DB_계약.md)

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| user_id | UUID | N | 명시 입력 | 회원 JWT sub 및 INT-USER-001 MEMBER subjectId |
| content_id | UUID | N | 명시 입력 | 평가한 작품 ID |
| rating_half_steps | SMALLINT | N | 명시 입력 | API 별점의 두 배인 1~10 정수 |
| created_at | TIMESTAMPTZ | N | 명시 입력 | 최초 평가 저장 시각 |
| updated_at | TIMESTAMPTZ | N | 명시 입력 | 마지막 평가 갱신 시각. 최초 저장 시 created_at과 동일 |
| review_text | TEXT | Y | NULL | 정규화한 선택 한줄평 |

**키·제약**

```sql
PRIMARY KEY (user_id, content_id)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
CHECK (rating_half_steps BETWEEN 1 AND 10)
CHECK (review_text IS NULL OR char_length(review_text) BETWEEN 1 AND 200)
```

**추가 인덱스**

```sql
CREATE INDEX member_content_ratings_content_id_idx ON catalog.member_content_ratings (content_id);
```

작품 영구 삭제 시 연쇄 삭제할 평가 행을 `content_id`로 찾는 데 사용한다.

**처리·삭제/시행 규칙**

- 별점과 한줄평은 복합 키에 원자적으로 갱신한다. reviewText 생략은 기존 값을 유지하고 명시 null은 삭제한다.
- 작품 영구 삭제 시 평가가 함께 삭제된다. 회원 탈퇴 시 회원 차단과 별점·한줄평 삭제를 같은 트랜잭션으로 처리한다. GUEST 정리는 회원 평가를 삭제하지 않는다.
- 외부 HTTP 호출 전후로 쓰기 잠금을 유지하지 않는다. 최종 저장 트랜잭션에서 회원 차단·작품 존재·기존 별점을 다시 확인한다.
- 신작순 날짜는 catalog.contents.initial_release_date를 사용하며 날짜가 없는 작품은 마지막에 둔다.

**다른 서비스 논리 참조**

- user_id → auth_db.auth.accounts.user_id (논리 참조, 물리 FK 없음)

### catalog.member_preference_events — 회원별 클릭 취향 기록

DB: `content_db` · [회원별 클릭 취향 DB 계약](회원별_클릭_취향_DB_계약.md)

2026-12-09 (이슈 #120): ureka-content의 `V29__member_preference_events.sql`(kdt-ureka/ureka-content#71, 병합됨)이 만드는 표다. 회원이 작품 상세를 열거나(API-CONTENT-015) 보러 가기·관심 없음을 누른 기록(INT-CONTENT-004)을 모으고, 채팅 추천용 클릭 취향 요약(INT-CONTENT-005)을 만든다. 무게는 저장하지 않고 요약을 만들 때 [API 계약](../../api/회원별_클릭_취향_계약.md)의 표로 정한다.

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| user_id | UUID | N | 명시 입력 | 회원 JWT sub 및 INT-USER-001 MEMBER subjectId |
| event_id | TEXT | N | 명시 입력 | 상세 보기는 content가 만든 UUID 문자열, 보러 가기는 chat의 `idempotency_id`, 관심 없음은 chat이 저장 성공마다 발급한 UUID. 1~128자 |
| content_id | UUID | N | 명시 입력 | 행동한 작품 ID |
| action | TEXT | N | 명시 입력 | DETAIL_VIEW / WATCH_CLICK / NOT_INTERESTED |
| screen | TEXT | N | 명시 입력 | HOME / SEARCH / CONTENT_DETAIL / RECOMMENDATION / DISCOVER / ARTICLE / SHORTS / DIRECT |
| occurred_at | TIMESTAMPTZ | N | 명시 입력 | 행동 시각. 관심 없음은 같은 작품의 알림 가운데 가장 최신 시각 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 저장 시각 |

**키·제약**

```sql
PRIMARY KEY (user_id, event_id)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
CHECK (char_length(event_id) BETWEEN 1 AND 128)
CHECK (action IN ('DETAIL_VIEW', 'WATCH_CLICK', 'NOT_INTERESTED'))
CHECK (screen IN ('HOME', 'SEARCH', 'CONTENT_DETAIL', 'RECOMMENDATION', 'DISCOVER', 'ARTICLE', 'SHORTS', 'DIRECT'))
```

**추가 인덱스**

```sql
CREATE UNIQUE INDEX member_preference_events_not_interested_idx ON catalog.member_preference_events (user_id, content_id) WHERE action = 'NOT_INTERESTED';
CREATE INDEX member_preference_events_user_occurred_idx ON catalog.member_preference_events (user_id, occurred_at DESC);
CREATE INDEX member_preference_events_content_idx ON catalog.member_preference_events (content_id);
```

첫 인덱스는 관심 없음을 회원·작품마다 한 줄로 둔다. 둘째는 요약과 정리에서 회원의 기록을 시각 순서로 읽는다. 셋째는 작품 영구 삭제 시 연쇄 삭제할 행을 찾는다.

**처리·삭제/시행 규칙**

- 같은 회원의 쓰기(상세 보기, 알림)와 정리, 탈퇴 정리는 별점과 같은 회원 잠금으로 순서를 지킨다. 관심 없음이 새로 오면 같은 작품의 보러 가기 줄을 지운 뒤 관심 없음 한 줄을 저장하고, 두 단계를 한 트랜잭션에서 처리한다. 관심 없음이 이미 있는 작품의 보러 가기는 저장하지 않는다.
- 매일 한 번 정리한다. occurred_at이 3개월보다 오래된 줄을 지우고, 회원당 200줄을 넘으면 오래된 줄부터 지운다. 최근 클릭 30편에 해당하는 작품의 줄과 관심 없음 줄은 상한 정리에서 지우지 않는다.
- 작품 영구 삭제 시 기록이 함께 삭제된다. 회원 탈퇴(MEMBER) 시 그 회원의 줄을 모두 지우고, 차단 이후의 쓰기로 줄이 다시 생기지 않게 한다. GUEST 정리는 이 표를 지우지 않는다.
- 이 표는 content만 읽고 쓴다. chat과 recommend는 INT-CONTENT-005의 요약만 받고 저장하지 않는다.

**다른 서비스 논리 참조**

- user_id → auth_db.auth.accounts.user_id (논리 참조, 물리 FK 없음)

### catalog.content_external_ids — 공통 작품과 외부 원천 식별자 연결

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| source | TEXT | N | 명시 입력 | 초기 tmdb; 문자열 출처코드 |
| media_type | TEXT | N | 명시 입력 | movie/tv |
| external_id | BIGINT | N | 명시 입력 | 유형 안에서의 TMDB 숫자키 |

**키·제약**

```sql
PRIMARY KEY (content_id, source, media_type)
UNIQUE (source, media_type, external_id)
FOREIGN KEY (content_id, media_type) REFERENCES catalog.contents(content_id, media_type) ON DELETE RESTRICT
CHECK (char_length(btrim(source)) > 0)
CHECK (media_type IN ('movie','tv'))
CHECK (external_id > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 복합FK로 원장과 외부 매핑의유형을 일치. TMDB 원천별키 유일성을 검사한다.
- 현재 숫자 원천ID 계약. 향후 문자열ID 원천은 새 이행/계약으로 확장.

### catalog.collections — 영화 시리즈·프랜차이즈 기준 정보

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| collection_id | BIGINT | N | 명시 입력 |  |
| name | TEXT | N | 명시 입력 |  |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각; 앱 또는 갱신 trigger 의무 |

**키·제약**

```sql
PRIMARY KEY (collection_id)
CHECK (collection_id > 0)
CHECK (char_length(btrim(name)) > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- TMDB 영화 프랜차이즈 기준 정보. TV시즌으로 해석하지 않음.

### catalog.movie_details — 영화 전용 상세

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| media_type | TEXT | N | 'movie' | 부모유형 검사 전용 고정값; 업무입력 아님 |
| runtime_minutes | SMALLINT | Y | 명시 입력 | 원천0은NULL, 양수만 보존 |
| release_date_kr | DATE | Y | 명시 입력 |  |
| certification_kr_raw | TEXT | Y | 명시 입력 |  |
| certification_kr_normalized | TEXT | Y | 명시 입력 | ALL/12/15/19 또는미상NULL |
| collection_id | BIGINT | Y | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (content_id)
CHECK (media_type='movie')
FOREIGN KEY (content_id, media_type) REFERENCES catalog.contents(content_id, media_type) ON DELETE CASCADE
FOREIGN KEY (collection_id) REFERENCES catalog.collections(collection_id) ON DELETE SET NULL
CHECK (runtime_minutes IS NULL OR runtime_minutes > 0)
CHECK (certification_kr_raw IS NULL OR char_length(btrim(certification_kr_raw)) > 0)
CHECK (certification_kr_normalized IS NULL OR certification_kr_normalized IN ('ALL','12','15','19'))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- AI 요약의 certification은 원천 v2.1 raw/normalized 두필드로 보존한다.
- 고정 discriminator+복합FK로 TV원장에 영화상세 행 연결을 거절. movie인 원장에 상세 행이 반드시 있어야 하는 최소 참여는 적재완료 검증으로 보장.

### catalog.tv_series_details — TV 시리즈 전용 상세

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| media_type | TEXT | N | 'tv' | 부모유형 검사 전용 고정값 |
| tv_type | TEXT | Y | 명시 입력 | 원천TV 분류. 미정코드추측금지 |
| number_of_seasons | INTEGER | Y | 명시 입력 |  |
| number_of_episodes | INTEGER | Y | 명시 입력 |  |
| certification_country | TEXT | Y | 명시 입력 | TV 관람등급 국가 |
| certification_raw | TEXT | Y | 명시 입력 | TV 관람등급 원문 |
| certification_normalized | TEXT | Y | 명시 입력 | ALL/12/15/19 정규값 |

**키·제약**

```sql
PRIMARY KEY (content_id)
CHECK (media_type='tv')
FOREIGN KEY (content_id, media_type) REFERENCES catalog.contents(content_id, media_type) ON DELETE CASCADE
CHECK (tv_type IS NULL OR char_length(btrim(tv_type)) > 0)
CHECK (number_of_seasons IS NULL OR number_of_seasons >= 0)
CHECK (number_of_episodes IS NULL OR number_of_episodes >= 0)
CHECK (certification_country IS NULL OR certification_country ~ '^[A-Z]{2}$')
CHECK (certification_raw IS NULL OR char_length(btrim(certification_raw)) > 0)
CHECK (certification_normalized IS NULL OR certification_normalized IN ('ALL','12','15','19'))
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- TV 시리즈 단위. 시즌/회차별 엔터티를 추가하지 않음. 부모tv에만귀속되도록 복합FK로보장.
- 상세 행 존재/완료 전 검색 활성화 금지는 적재/활성경로에서 검증.

### catalog.genres — TMDB 영화·TV 장르 기준 정보

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| genre_id | INTEGER | N | 명시 입력 |  |
| name | TEXT | N | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (genre_id)
CHECK (genre_id > 0)
CHECK (char_length(btrim(name)) > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 원천 ID가 식별 기준이다. movie/TV seed를 함께 검증하고 같은 표시명에 근거 없는 유일 제약은 추가하지 않음.

### catalog.content_genres — 작품별 원천 장르

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| genre_id | INTEGER | N | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (content_id, genre_id)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
FOREIGN KEY (genre_id) REFERENCES catalog.genres(genre_id) ON DELETE RESTRICT
```

**추가 인덱스**

```sql
CREATE INDEX catalog_content_genres_reverse_idx ON catalog.content_genres (genre_id, content_id);
```

**처리·삭제/시행 규칙**

- 영화/TV 공통 장르관계.

### catalog.preference_option_genres — 서비스 선택지와 TMDB 장르 N:M

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| option_id | UUID | N | 명시 입력 |  |
| genre_id | INTEGER | N | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (option_id, genre_id)
FOREIGN KEY (option_id) REFERENCES catalog.preference_options(option_id) ON DELETE CASCADE
FOREIGN KEY (genre_id) REFERENCES catalog.genres(genre_id) ON DELETE RESTRICT
```

**추가 인덱스**

```sql
CREATE INDEX catalog_option_genres_reverse_idx ON catalog.preference_option_genres (genre_id, option_id);
```

**처리·삭제/시행 규칙**

- GENRE 옵션만 연결한다. 앱 저장 검증과 적재 전 검증 SQL을 Phase 3 필수 조건으로 선택. 단순 FK가 kind를 검사한다고 하지 않음.
- 복합 선택지는 N:M. 상위 분류별 규칙의 실제 seed는 코드·데이터 인계 항목이며, 선택지 간 OR/AND 정책은 결정 기록대로 확정.

### catalog.countries — 국가 기준 정보

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| country_code | TEXT | N | 명시 입력 |  |
| name | TEXT | Y | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (country_code)
CHECK (country_code ~ '^[A-Z]{2}$')
CHECK (name IS NULL OR char_length(btrim(name)) > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- ISO 국가기준. 선호 국가 선택지(표시 이름·순서)는 이 표가 아니라 preference_options(kind='COUNTRY')에 둔다(2026-12-08 #157).

### catalog.content_countries — 영화 제작국·TV 원산국 관계

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| country_code | TEXT | N | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (content_id, country_code)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
FOREIGN KEY (country_code) REFERENCES catalog.countries(country_code) ON DELETE RESTRICT
```

**추가 인덱스**

```sql
CREATE INDEX catalog_content_countries_reverse_idx ON catalog.content_countries (country_code, content_id);
```

**처리·삭제/시행 규칙**

- 영화제작국/TV origin_country를구분해원천매핑.

### catalog.people — 원천 인물

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| person_id | BIGINT | N | 명시 입력 |  |
| name | TEXT | Y | 명시 입력 |  |
| original_name | TEXT | Y | 명시 입력 |  |
| profile_path | TEXT | Y | 명시 입력 | TMDB 인물 프로필 상대경로 |

**키·제약**

```sql
PRIMARY KEY (person_id)
CHECK (person_id > 0)
CHECK (name IS NULL OR char_length(btrim(name)) > 0)
CHECK (original_name IS NULL OR char_length(btrim(original_name)) > 0)
CHECK (name IS NOT NULL OR original_name IS NOT NULL)
CHECK (profile_path IS NULL OR char_length(btrim(profile_path)) > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 원천인물KEY와원어/표시이름보존.

### catalog.content_credits — 작품 출연·감독·TV 제작자

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| person_id | BIGINT | N | 명시 입력 |  |
| role | TEXT | N | 명시 입력 | cast/director/creator |
| billing_order | SMALLINT | Y | 명시 입력 |  |
| character_name | TEXT | Y | 명시 입력 | 작품 내 배역명 |
| is_major_cast | BOOLEAN | N | false | 주요 출연 여부 |

**키·제약**

```sql
PRIMARY KEY (content_id, person_id, role)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
FOREIGN KEY (person_id) REFERENCES catalog.people(person_id) ON DELETE RESTRICT
CHECK (role IN ('cast','director','creator'))
CHECK (billing_order IS NULL OR billing_order >= 0)
CHECK (role <> 'cast' OR billing_order IS NOT NULL)
CHECK (character_name IS NULL OR char_length(btrim(character_name)) > 0)
CHECK (role = 'cast' OR character_name IS NULL)
CHECK (role = 'cast' OR NOT is_major_cast)
```

**추가 인덱스**

```sql
CREATE UNIQUE INDEX catalog_cast_order_uq ON catalog.content_credits (content_id, billing_order) WHERE role='cast';
CREATE INDEX catalog_content_credits_person_idx ON catalog.content_credits (person_id, role, content_id);
```

**처리·삭제/시행 규칙**

- creator 추가. cast 순서 유일성은 부분 유일 인덱스로 표현.

### catalog.ott_providers — 서비스 공통 OTT 기준 정보

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| ott_provider_id | UUID | N | 명시 입력 | 작품 서비스발급,기존SMALLINT와명시매핑 |
| code | TEXT | N | 명시 입력 |  |
| name | TEXT | N | 명시 입력 |  |
| tmdb_provider_id | INTEGER | Y | 명시 입력 |  |
| is_active | BOOLEAN | N | true |  |
| home_url | TEXT | Y | 명시 입력 | 검증된공식홈 주소;fallback기준 정보 |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각; 앱 또는 갱신 trigger 의무 |

**키·제약**

```sql
PRIMARY KEY (ott_provider_id)
UNIQUE (code)
UNIQUE (tmdb_provider_id)
CHECK (char_length(btrim(code)) > 0)
CHECK (char_length(btrim(name)) > 0)
CHECK (code ~ '^[a-z][a-z0-9_]*$')
CHECK (tmdb_provider_id IS NULL OR tmdb_provider_id > 0)
CHECK (home_url IS NULL OR home_url ~ '^https://[^[:space:]]+$')
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 화면 목록 8개(넷플릭스, 티빙, 쿠팡플레이, 디즈니+, 웨이브, 왓챠, 라프텔, 기타)를 등록한다. 수집 대상은 netflix, tving, watcha, wavve, disney_plus 5개이며 실제 원천 ID·UUID 매핑을 검증해 등록한다. 쿠팡플레이, 라프텔, 기타는 추천 필터에서 제외한다.
- is_active와 영화별 is_available은 별개. SQL URL 형식 검사는 허용 도메인·실제 유효성을 보장하지 않으므로 기준 정보 관리 경로에서 확인.
- 홈 주소가 없거나 미검증이면 임의 링크 생성 금지. 기능 활성 전 초기 사용 OTT의 검증된 홈 주소가 모두 있는지 필수 점검.

### catalog.content_ott_availability — 현재 영화·TV OTT 제공 상태

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| ott_provider_id | UUID | N | 명시 입력 |  |
| region | TEXT | N | 'KR' |  |
| offer_type | TEXT | N | 'flatrate' |  |
| is_available | BOOLEAN | N | true |  |
| external_url | TEXT | Y | 명시 입력 | provider별 작품 딥링크(url_*) |
| url_checked_at | TIMESTAMPTZ | Y | 명시 입력 |  |
| consecutive_misses | SMALLINT | N | 0 |  |
| first_seen_at | TIMESTAMPTZ | N | 명시 입력 |  |
| last_seen_at | TIMESTAMPTZ | N | 명시 입력 |  |
| last_changed_at | TIMESTAMPTZ | N | 명시 입력 |  |
| last_seen_run_id | BIGINT | Y | 명시 입력 |  |
| last_missed_run_id | BIGINT | Y | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (content_id, ott_provider_id, region, offer_type)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
FOREIGN KEY (ott_provider_id) REFERENCES catalog.ott_providers(ott_provider_id) ON DELETE RESTRICT
FOREIGN KEY (last_seen_run_id) REFERENCES ingest.ingestion_runs(run_id) ON DELETE RESTRICT
FOREIGN KEY (last_missed_run_id) REFERENCES ingest.ingestion_runs(run_id) ON DELETE RESTRICT
CHECK (region ~ '^[A-Z]{2}$')
CHECK (char_length(btrim(offer_type)) > 0)
CHECK (consecutive_misses >= 0)
CHECK (last_seen_at >= first_seen_at)
CHECK (last_changed_at >= first_seen_at)
CHECK (external_url IS NULL OR external_url ~ '^https://[^[:space:]]+$')
```

**추가 인덱스**

```sql
CREATE INDEX catalog_availability_provider_idx ON catalog.content_ott_availability (ott_provider_id, region, offer_type, content_id) WHERE is_available;
```

**처리·삭제/시행 규칙**

- 현재 제공 상태의 단일 원천.
- 초기 검색은 KR/flatrate로 제한. 스키마는 다른 지역·제공 형식으로 확장 가능. 실패·부분·역순 수집은 상태 갱신 금지.
- 마지막 run 키가 실제로 같은 scope·유형인지 전용 최종화 경로에서 검증. 행 FK만으로 scope 일치까지 보장하지 않음.
- 작품 URL이 없어도 제공 중일 수 있다. 링크 클릭은 현재 상태 검증과 home fallback 정책을 적용.
- url_*만 있고 제공 상태가 false인 영화 67행, TV 138행은 자동 활성화하지 않고 격리한다.

### catalog.content_alternative_titles — 영화·TV 대체 제목

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| content_id | UUID | N | 명시 입력 |  |
| country_code | TEXT | N | 명시 입력 |  |
| title | TEXT | N | 명시 입력 |  |
| title_type | TEXT | N | '' | 원천 미제공 시 빈 문자열 허용 |

**키·제약**

```sql
PRIMARY KEY (content_id, country_code, title, title_type)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
FOREIGN KEY (country_code) REFERENCES catalog.countries(country_code) ON DELETE RESTRICT
CHECK (char_length(btrim(title)) > 0)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 제목 사용 국가와 제작 국가를 혼동하지 않음.

### rag.rerank_policies — 재정렬 버전과 가중치

DB: `content_db` · 설계 기준선 전체 속성

2026-11-22 (이슈 #93): ureka-content의 `V19__search_contents_v2.sql`(PR #49, main `9d9c1cc`)이 이 표를 고쳤다. 아래 내용은 V19를 적용한 뒤의 정의다. 바뀐 곳은 취향 가중치 컬럼 3개 추가, `vote_count_cap`의 NULL 허용, `cosine_transform`의 허용 값 추가, 식마다 쓰는 컬럼의 조합을 강제하는 CHECK 추가, 활성 정책 인덱스의 교체다. 이 표는 content의 검색 함수만 읽는다. 검색 함수가 받는 `policy_version` 문자열과 함수의 입력·반환은 바뀌지 않았다.

2026-12-09 (이슈 #164): ureka-content의 `V28__search_contents_v3.sql`(kdt-ureka/ureka-content#67, PR kdt-ureka/ureka-content#68로 2026-12-09 병합)이 이 표를 다시 고친다. 아래 내용은 V28을 적용한 뒤의 정의다. 바뀐 곳은 `cosine_transform`의 허용 값 `minmax_pool_v3` 추가, 검색 함수 v3이 쓰는 컬럼 6개 추가, 식마다 쓰는 컬럼의 조합 CHECK에 v3 갈래 추가, `rag-rerank-v3` 행 추가다. v1·v2 행의 값과 뜻, 활성 정책 인덱스는 그대로다.

`cosine_transform`은 그 정책이 어느 식을 쓰는지 구분하는 값이다. `shift_scale_v1`은 검색 함수 v1(`rag.search_contents_v1`)의 식이고, `minmax_pool_v1`은 검색 함수 v2(`rag.search_contents_v2`)의 식이고, `minmax_pool_v3`은 검색 함수 v3(`rag.search_contents_v3`)의 식이다. v3의 정규화는 v2와 같고, 취향 항에 클릭 취향과 국가가 들어간다. 식의 정의는 [v1 정의서](02_검색함수_인터페이스_정의서.md), [v2 정의서](17_검색함수_v2_인터페이스_정의서.md) 4절, [v3 정의서](18_검색함수_v3_인터페이스_정의서.md) 4절에 있다.

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| policy_version | TEXT | N | 명시 입력 |  |
| cosine_transform | TEXT | N | 'shift_scale_v1' | 정책이 쓰는 식. `shift_scale_v1`은 v1의 식(1 - distance / 2), `minmax_pool_v1`은 v2의 식(후보 풀 안에서 최솟값·최댓값 정규화), `minmax_pool_v3`은 v3의 식(정규화는 v2와 같고, 취향 항에 클릭 취향과 국가를 넣음) |
| semantic_weight | NUMERIC(5,4) | N | 명시 입력 | 의미 항의 가중치. rag-rerank-v1, rag-rerank-v2, rag-rerank-v3 모두 0.8500 |
| quality_weight | NUMERIC(5,4) | N | 명시 입력 | `shift_scale_v1`에서는 평점·투표 수 항의 가중치, `minmax_pool_v1`과 `minmax_pool_v3`에서는 정규화 log(1 + vote_count) 항의 가중치. rag-rerank-v1, rag-rerank-v2, rag-rerank-v3 모두 0.1500 |
| vote_count_cap | INTEGER | Y | 명시 입력 | `shift_scale_v1`에서만 쓴다. rag-rerank-v1은 10000. `minmax_pool_v1`과 `minmax_pool_v3`에서는 NULL |
| preference_weight | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v1`과 `minmax_pool_v3`에서 쓴다. 취향 항의 가중치. rag-rerank-v2와 rag-rerank-v3은 0.2000 |
| preference_genre_weight | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v1`과 `minmax_pool_v3`에서 쓴다. 취향 안에서 장르 항의 비율. rag-rerank-v2와 rag-rerank-v3은 0.7000 |
| preference_era_weight | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v1`에서만 쓴다. 취향 안에서 시대 일치의 비율. rag-rerank-v2는 0.3000. `minmax_pool_v3`에서는 NULL(v3은 시대를 쓰지 않음) |
| preference_country_weight | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 취향 안에서 국가 항의 비율. rag-rerank-v3은 0.3000 |
| click_boost_cap | NUMERIC(6,4) | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 클릭 점수의 상한 배율(v3 정의서 4.2절). 1보다 크다. rag-rerank-v3은 3.0000 |
| click_min_count | INTEGER | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 클릭 점수를 주는 최소 편수(4.2절). rag-rerank-v3은 2 |
| click_share_basis | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 클릭 점수의 비중 기준(4.2절). rag-rerank-v3은 0.3000 |
| click_trust_cap | NUMERIC(5,4) | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 온보딩 값이 있는 항목의 신뢰도 상한(4.3절). rag-rerank-v3은 0.5000 |
| click_trust_basis | INTEGER | Y | 명시 입력 | `minmax_pool_v3`에서만 쓴다. 신뢰도가 1이 되는 누른 작품 수(4.3절의 신뢰도 기준 편수). rag-rerank-v3은 5 |
| is_active | BOOLEAN | N | false |  |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |  |
| description | TEXT | Y | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (policy_version)
CHECK (char_length(btrim(policy_version)) > 0)
CHECK (cosine_transform IN ('shift_scale_v1', 'minmax_pool_v1', 'minmax_pool_v3'))
CHECK (semantic_weight BETWEEN 0 AND 1 AND quality_weight BETWEEN 0 AND 1)
CHECK (semantic_weight + quality_weight = 1.0000)
CHECK (vote_count_cap > 0)
CHECK (description IS NULL OR char_length(btrim(description)) > 0)
-- 식마다 쓰는 컬럼의 조합 (rerank_policies_formula_columns_check)
CHECK (
    (cosine_transform = 'shift_scale_v1'
        AND vote_count_cap IS NOT NULL
        AND preference_weight IS NULL AND preference_genre_weight IS NULL AND preference_era_weight IS NULL
        AND preference_country_weight IS NULL AND click_boost_cap IS NULL AND click_min_count IS NULL
        AND click_share_basis IS NULL AND click_trust_cap IS NULL AND click_trust_basis IS NULL)
    OR
    (cosine_transform = 'minmax_pool_v1'
        AND vote_count_cap IS NULL
        AND preference_weight IS NOT NULL AND preference_weight BETWEEN 0 AND 1
        AND preference_genre_weight IS NOT NULL AND preference_genre_weight BETWEEN 0 AND 1
        AND preference_era_weight IS NOT NULL AND preference_era_weight BETWEEN 0 AND 1
        AND preference_country_weight IS NULL AND click_boost_cap IS NULL AND click_min_count IS NULL
        AND click_share_basis IS NULL AND click_trust_cap IS NULL AND click_trust_basis IS NULL)
    OR
    (cosine_transform = 'minmax_pool_v3'
        AND vote_count_cap IS NULL
        AND preference_weight IS NOT NULL AND preference_weight BETWEEN 0 AND 1
        AND preference_genre_weight IS NOT NULL AND preference_genre_weight BETWEEN 0 AND 1
        AND preference_era_weight IS NULL
        AND preference_country_weight IS NOT NULL AND preference_country_weight BETWEEN 0 AND 1
        AND click_boost_cap IS NOT NULL AND click_boost_cap > 1
        AND click_min_count IS NOT NULL AND click_min_count >= 1
        AND click_share_basis IS NOT NULL AND click_share_basis > 0 AND click_share_basis <= 1
        AND click_trust_cap IS NOT NULL AND click_trust_cap BETWEEN 0 AND 1
        AND click_trust_basis IS NOT NULL AND click_trust_basis >= 1)
)
```

상한 배율이 1보다 커야 하는 것은 점수 식이 (배율 − 1) ÷ (상한 배율 − 1)이기 때문이다. 비중 기준이 0보다 커야 하는 것은 점수 식이 클릭 비율 ÷ 비중 기준이기 때문이다 (v3 정의서 4.2절).

**추가 인덱스**

```sql
-- 식(cosine_transform)마다 활성 정책은 하나. 표 전체에서 하나로 제한하던 rag_one_active_policy_uq를 대체한다
CREATE UNIQUE INDEX rag_one_active_policy_per_formula_uq ON rag.rerank_policies (cosine_transform) WHERE is_active;
```

**저장된 정책 행** (ureka-content V19, V28 기준)

| policy_version | cosine_transform | semantic_weight | quality_weight | vote_count_cap | preference_weight | preference_genre_weight | preference_era_weight | is_active |
|---|---|---|---|---|---|---|---|---|
| rag-rerank-v1 | shift_scale_v1 | 0.8500 | 0.1500 | 10000 | NULL | NULL | NULL | true |
| rag-rerank-v2 | minmax_pool_v1 | 0.8500 | 0.1500 | NULL | 0.2000 | 0.7000 | 0.3000 | true |
| rag-rerank-v3 | minmax_pool_v3 | 0.8500 | 0.1500 | NULL | 0.2000 | 0.7000 | NULL | true |

`rag-rerank-v3`의 v3 전용 컬럼은 `preference_country_weight` 0.3000, `click_boost_cap` 3.0000, `click_min_count` 2, `click_share_basis` 0.3000, `click_trust_cap` 0.5000, `click_trust_basis` 5다. v1·v2 행에서는 이 여섯 컬럼이 모두 NULL이다. v3의 값은 측정 없이 정한 출발값이며 #154에서 시험한다 (v3 정의서 4.4절).

**처리·삭제/시행 규칙**

- 정책 행은 새 버전 추가로 관리. 버전 없는 상수 SQL에 가중치를 중복 관리하지 않음.
- 완성된 재정렬 수식·품질 회귀는 AI팀이 실제 검색 SQL에서 제공. 설계 완료를 검색 구현 완료로 표시하지 않음.
- 활성 정책은 식(`cosine_transform`)마다 하나다. recommend가 전환하는 동안 v1, v2, v3 함수가 함께 호출될 수 있으므로 `rag-rerank-v1`, `rag-rerank-v2`, `rag-rerank-v3`이 동시에 활성이다.
- 값을 바꾼 정책은 새 이름의 행으로 추가하고 기존 행은 고치지 않는다. #154처럼 같은 식의 정책 여러 개(예: `rag-rerank-v3.1`)를 시험할 때는 행을 비활성으로 넣어 두고, 시험할 정책으로 활성 표시를 옮겨 가며 돌린다. 같은 식의 정책 두 개를 동시에 활성으로 둘 수는 없다. 검색 함수는 꺼진 정책 이름을 `POLICY_VERSION_UNAVAILABLE`로 거절하므로, 시험 중에 활성 정책이 바뀌어도 결과가 조용히 섞이지 않고 오류로 드러난다.
- 시험 정책으로 활성 표시를 옮기는 일은 시험용(로컬) DB에서만 하고, 끝나면 `rag-rerank-v3`을 다시 활성으로 둔다. 서비스가 쓰는 DB(dev, prod)에서는 옮기지 않는다. 서비스가 v3을 쓰는 환경에서 옮기면 서비스가 보내는 `rag-rerank-v3` 요청이 거절되어 추천이 멈추기 때문이다. 서비스와 평가 도구의 DB 계정은 함수 실행 권한만 있어서 정책 표를 고칠 수 없으므로, 옮기는 일은 시험하는 사람이 그 DB에서 직접 SQL로 한다 (2026-12-09, PR #165 리뷰에서 recommend 담당 제안).
- 검색 함수는 자기 식의 정책만 받는다. v1 함수는 `cosine_transform = 'shift_scale_v1'`인 활성 정책만, v2 함수는 `cosine_transform = 'minmax_pool_v1'`인 활성 정책만, v3 함수는 `cosine_transform = 'minmax_pool_v3'`인 활성 정책만 받는다. 다른 식의 정책 이름을 넣으면(예: v2 함수에 `rag-rerank-v3`, v3 함수에 `rag-rerank-v2`) `POLICY_VERSION_UNAVAILABLE`로 거절한다. v1 함수의 이 확인은 ureka-content `V20__search_contents_v1_policy_formula_check.sql`이 더했다. V20 전에는 v1 함수가 v2의 정책을 받아 `final_score`가 null인 정상 응답을 냈다. 올바른 정책 이름(`rag-rerank-v1`)을 쓰는 v1 호출의 입력, 반환, 점수는 V20 전후가 같다.
- 구현과 검증의 상태 (2026-11-22): V19와 V20은 ureka-content main에 병합되었고, ureka-content의 시험(전용 DB에 전체 마이그레이션을 적용하는 방식)으로 확인했다. 서버의 DB에 V19·V20이 적용되었는지는 이 문서를 고친 시점에 확인하지 못했다 (CN 담당의 후속 작업).
- 구현과 검증의 상태 (2026-12-09): V28은 PR kdt-ureka/ureka-content#68로 2026-12-09 병합되었다. 그 PR의 시험으로 확인했고, 서버 DB 덤프(2026-11-27)를 복원한 측정 전용 DB에도 적용해 확인했다. dev DB에는 2026-12-10에 적용했다(CN 확인). prod DB에는 아직 적용하지 않았다.

### rag.preference_base_rates — 클릭 취향의 기준 비율

DB: `content_db` · [v3 정의서](18_검색함수_v3_인터페이스_정의서.md) 4.4절

2026-12-09 (이슈 #164): ureka-content의 `V28__search_contents_v3.sql`(kdt-ureka/ureka-content#67, PR kdt-ureka/ureka-content#68로 2026-12-09 병합)이 만드는 표다. 검색 함수 v3이 클릭 장르 점수와 클릭 국가 점수를 낼 때, 사용자의 클릭 비율과 견주는 기준 비율을 저장한다. 기준 비율은 `content_count ÷ total_count`다. 요청마다 세지 않고 세어 둔 값을 쓴다 (#153 결정 5).

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| dimension | TEXT | N | 명시 입력 | `genre` 또는 `country` |
| key | TEXT | N | 명시 입력 | 장르는 장르 키(아래 `rag.preference_genre_key`의 값, 번호를 문자로), 국가는 국가 코드 |
| content_count | INTEGER | N | 명시 입력 | 그 장르(국가)가 붙은 검색 가능한 작품 수 |
| total_count | INTEGER | N | 명시 입력 | 검색 가능한 작품 전체 수 |
| counted_at | TIMESTAMPTZ | N | 명시 입력 | 센 시각 |

**키·제약**

```sql
PRIMARY KEY (dimension, key)
CHECK (dimension IN ('genre', 'country'))
CHECK (char_length(key) > 0)
CHECK (content_count >= 1 AND content_count <= total_count)
```

**함께 만드는 함수**

| 함수 | 하는 일 |
|---|---|
| `rag.preference_genre_key(integer) → integer` | v3 정의서 4.2절의 장르 묶음 규칙. 10759 → 28, 878·10765 → 14, 10768 → 10752이고, 나머지 번호는 그대로다. 기준 비율을 셀 때와 검색 함수 v3이 같은 규칙을 쓰도록 함수 하나에 둔다. IMMUTABLE |
| `rag.refresh_preference_base_rates() → void` | 표를 비우고, 검색 가능한 작품(`catalog.contents.is_searchable`)으로 다시 채운다. 한 작품에 같은 묶음의 번호가 두 개 붙어 있어도(예: 14와 878) 한 번만 센다. 호출자 권한(SECURITY INVOKER)으로 실행하고 `search_path`를 고정한다. 표 잠금(SHARE ROW EXCLUSIVE)을 잡으므로 두 곳에서 동시에 부르면 뒤의 호출이 기다린다. 비우고 채우는 일이 한 트랜잭션 안에서 일어나므로, 검색 함수는 이전 값이나 새 값 가운데 하나만 본다 |

두 함수는 검색 함수처럼 `06_구조DDL_SQL`에 넣지 않는다. 정의는 ureka-content V28에 있다.

**처리·삭제/시행 규칙**

- 세는 범위는 검색 가능 표시가 참인 작품 전체다. 검색 함수 v2·v3의 인지도 분모와 같은 범위다. 작품이 0편인 장르(국가)는 행을 두지 않는다.
- 다시 세는 때: 마이그레이션 V28이 한 번 부른다. 작품을 넣거나 지식베이스 데이터(작품, 장르, 국가, 검색 가능 표시)를 고치는 작업은 같은 작업 안에서 `rag.refresh_preference_base_rates()`를 부른다. ureka-local은 seed를 넣은 뒤에, content의 시험은 시험 데이터를 넣은 뒤에 부른다. 정기적으로 다시 세는 일은 새 작품을 추가하게 될 때 정한다.
- 다시 세는 함수를 둔 이유: v3 정의서 4.4절의 원안은 마이그레이션만 표를 채운다. 그런데 ureka-local은 content의 Flyway가 끝난 뒤 seed로 작품을 넣고, content의 시험은 시험마다 작품을 다시 넣는다. 마이그레이션 때는 작품이 없어 표가 비므로, 작품을 넣은 뒤 다시 셀 방법이 필요하다.
- 표가 비어 있으면 검색 함수 v3은 `POLICY_VERSION_UNAVAILABLE`로 거절한다. 장르와 국가가 붙은 검색 가능한 작품이 하나도 없는 DB에서는 다시 세어도 표가 비고, v3을 쓸 수 없다.
- 권한: 세 함수 모두 PUBLIC 실행 권한을 회수한다. 검색 함수의 소유 역할(`<db>_rag_search_definer`)은 이 표의 SELECT와 `rag.preference_genre_key`의 EXECUTE만 가지고, 쓰기 권한은 없다. 호출 역할(`<db>_recommend_search`)은 `rag.search_contents_v3`의 EXECUTE만 가지고, 이 표와 두 보조 함수에는 권한이 없다. `rag.refresh_preference_base_rates`는 호출자 권한(SECURITY INVOKER)으로 실행하고 `search_path`를 `pg_catalog, pg_temp`로 고정한다. 이 함수와 `rag.preference_genre_key`, 이 표의 소유자는 마이그레이션을 실행한 계정이고, 검색 함수의 소유 역할에 넘기지 않는다. 그래서 다시 세는 함수는 표의 소유자만 부를 수 있다. 적재 계정에 실행 권한을 줄지는 적재 연동 때 정한다.
- 이 표는 content의 검색 함수 v3만 읽는다.
- 구현과 검증의 상태 (2026-12-09): V28은 PR kdt-ureka/ureka-content#68로 2026-12-09 병합되었다. dev DB에는 2026-12-10에 적용했다(CN 확인). prod DB에는 아직 적용하지 않았다. 서버 DB 덤프(2026-11-27, 검색 가능한 작품 29,940편)를 복원한 측정 전용 DB에서 다시 센 국가별 작품 수는 US 8,814편, KR 8,116편, JP 4,036편이다. v3 정의서 4.5절의 국가별 작품 수(recommend 담당이 같은 덤프로 센 값)와 같다.

### rag.content_search_documents — 콘텐츠 검색문서 버전

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| document_id | BIGINT | N | DB identity |  |
| content_id | UUID | N | 명시 입력 |  |
| document_version | INTEGER | N | 명시 입력 |  |
| situations | TEXT[] | N | '{}'::text[] |  |
| tags | TEXT[] | N | '{}'::text[] |  |
| keywords | TEXT[] | N | '{}'::text[] |  |
| title_snapshot | TEXT | N | 명시 입력 |  |
| generation_model | TEXT | Y | 명시 입력 |  |
| prompt_version | TEXT | Y | 명시 입력 |  |
| overview_hash | TEXT | N | 명시 입력 |  |
| content_hash_version | TEXT | N | 'content-hash-v1' |  |
| content_hash | TEXT | N | 명시 입력 |  |
| generation_status | TEXT | N | 'pending' |  |
| failure_reason | TEXT | Y | 명시 입력 |  |
| retry_count | SMALLINT | N | 0 |  |
| generated_at | TIMESTAMPTZ | Y | 명시 입력 |  |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각; 앱 또는 갱신 trigger 의무 |

**키·제약**

```sql
PRIMARY KEY (document_id)
UNIQUE (content_id, document_version)
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE
CHECK (document_version > 0)
CHECK (char_length(btrim(title_snapshot)) > 0)
CHECK (generation_model IS NULL OR char_length(btrim(generation_model)) > 0)
CHECK (prompt_version IS NULL OR char_length(btrim(prompt_version)) > 0)
CHECK (overview_hash ~ '^[0-9a-f]{64}$')
CHECK (content_hash ~ '^[0-9a-f]{64}$')
CHECK (content_hash_version='content-hash-v1')
CHECK (generation_status IN ('pending','processing','completed','failed','retryable','excluded'))
CHECK (retry_count >= 0)
CHECK (generation_status NOT IN ('failed','retryable','excluded') OR (failure_reason IS NOT NULL AND char_length(btrim(failure_reason)) > 0))
CHECK (generation_status <> 'completed' OR generated_at IS NOT NULL)
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 문서 content_id는생성 후불변. Phase 3 불변trigger가필수이며단순FK로대체하지않음.
- 개인 대화를 공용 문서로 적재하지 않음. 입력·해시 canonical은 v2.1의 규칙을 유지하고 TV 템플릿 변경 시 버전으로 추적.
- 임베딩 실행 시 `contents.overview + situations + tags + keywords + contents.tagline`을 버전 있는 포맷으로 동적 조합한다. 라벨·구분자·빈 값의 처리는 [실제 입력 형식](16_AI팀_v0.0.21_원본_변경목록.md#실제-입력-형식)에 있다.
- 합성 문자열 `embedding_text`/`document_input`은 DB에 중복 저장하지 않으며 원천 필드 해시와 embedding `input_hash`로 재현성을 검증한다.
- 미완성 적재를 검색 후보로 활성화하지 않음.

### rag.content_embeddings — 검색문서의 임베딩 버전

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| embedding_id | BIGINT | N | DB identity |  |
| document_id | BIGINT | N | 명시 입력 |  |
| embedding_model | TEXT | N | 명시 입력 |  |
| document_format | TEXT | N | 'title_text' |  |
| task_type | TEXT | N | 'RETRIEVAL_DOCUMENT' |  |
| embedding_version | INTEGER | N | 명시 입력 |  |
| input_hash_version | TEXT | N | 'embedding-input-hash-v1' |  |
| input_hash | TEXT | N | 명시 입력 |  |
| embedding | VECTOR(1024) | Y | 명시 입력 |  |
| is_active | BOOLEAN | N | false |  |
| status | TEXT | N | 'pending' |  |
| failure_reason | TEXT | Y | 명시 입력 |  |
| retry_count | SMALLINT | N | 0 |  |
| embedded_at | TIMESTAMPTZ | Y | 명시 입력 |  |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 생성 시각 |
| updated_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP | 변경 시각; 앱 또는 갱신 trigger 의무 |

**키·제약**

```sql
PRIMARY KEY (embedding_id)
UNIQUE (document_id, embedding_model, document_format, task_type, embedding_version)
FOREIGN KEY (document_id) REFERENCES rag.content_search_documents(document_id) ON DELETE CASCADE
CHECK (char_length(btrim(embedding_model)) > 0)
CHECK (document_format='title_text')
CHECK (task_type='RETRIEVAL_DOCUMENT')
CHECK (embedding_version > 0)
CHECK (input_hash_version='embedding-input-hash-v1')
CHECK (input_hash ~ '^[0-9a-f]{64}$')
CHECK (status IN ('pending','processing','completed','failed','retryable','excluded'))
CHECK (retry_count >= 0)
CHECK (status <> 'completed' OR (embedding IS NOT NULL AND embedded_at IS NOT NULL))
CHECK (NOT is_active OR status='completed')
CHECK (status NOT IN ('failed','retryable','excluded') OR (failure_reason IS NOT NULL AND char_length(btrim(failure_reason)) > 0))
```

**추가 인덱스**

```sql
CREATE INDEX rag_embeddings_document_idx ON rag.content_embeddings (document_id);
CREATE INDEX rag_embeddings_active_idx ON rag.content_embeddings (document_id) WHERE is_active;
```

**처리·삭제/시행 규칙**

- content UUID는 document를 통해서만 귀속. 중복 UUID컬럼 없음.
- 콘텐츠당 활성 벡터 1개 제약과 동시 활성 전환은 부모 콘텐츠 잠금·전환 함수·직접 DML 우회 검사 trigger를 Phase 3에 구현한다. 문서별 부분 유일 인덱스만으로 대체할 수 없음.
- document_id 생성 후 불변 trigger, finite/L2/프로파일 검증은 적재·전환 경로의 필수 검증.
- v2.1대로 실패 벡터를 분석용으로 보존 가능. 미완료 상태에 항상 NULL을 강제하지는 않지만, 검색에는 완료된 활성 벡터만 사용.

### ingest.ingestion_runs — 콘텐츠·문서·벡터 적재 실행

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| run_id | BIGINT | N | DB identity |  |
| source | TEXT | N | 명시 입력 |  |
| media_type | TEXT | Y | 명시 입력 | movie/tv 또는공통NULL |
| scope | TEXT | N | 명시 입력 |  |
| is_full_snapshot | BOOLEAN | N | false |  |
| status | TEXT | N | 'running' |  |
| started_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |  |
| snapshot_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |  |
| completed_at | TIMESTAMPTZ | Y | 명시 입력 |  |
| item_count | INTEGER | Y | 명시 입력 |  |
| failure_reason | TEXT | Y | 명시 입력 |  |
| created_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |  |

**키·제약**

```sql
PRIMARY KEY (run_id)
CHECK (source IN ('tmdb_movie','tmdb_tv','tmdb_ott','gemini','embedding'))
CHECK (media_type IS NULL OR media_type IN ('movie','tv'))
CHECK (char_length(btrim(scope)) > 0)
CHECK (status IN ('running','completed','failed','cancelled'))
CHECK ((status='running' AND completed_at IS NULL) OR (status<>'running' AND completed_at IS NOT NULL))
CHECK (completed_at IS NULL OR completed_at >= started_at)
CHECK (item_count IS NULL OR item_count >= 0)
CHECK (status <> 'failed' OR (failure_reason IS NOT NULL AND char_length(btrim(failure_reason)) > 0))
CHECK (NOT is_full_snapshot OR source='tmdb_ott')
```

**추가 인덱스**

```sql
CREATE INDEX ingest_runs_scope_snapshot_idx ON ingest.ingestion_runs (source, scope, snapshot_at DESC);
```

**처리·삭제/시행 규칙**

- 신규 source 이름과 구 tmdb_movies의 이행은 실제 원본을 보고 명시적으로 변환. 개인정보·운영 장애 로그와 섞지 않음.
- 동일scope의새스냅샷·완전성·순서확인은finalize경로에서검사.

### ingest.ingestion_ott_observations — 실행별 영화·TV OTT 관측

DB: `content_db` · 설계 기준선 전체 속성

| 속성 | 자료형 | NULL | 기본값/생성 | 의미 |
|---|---|---|---|---|
| run_id | BIGINT | N | 명시 입력 |  |
| content_id | UUID | N | 명시 입력 |  |
| ott_provider_id | UUID | N | 명시 입력 |  |
| region | TEXT | N | 'KR' |  |
| offer_type | TEXT | N | 'flatrate' |  |
| observed_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |  |
| external_url | TEXT | Y | 명시 입력 |  |

**키·제약**

```sql
PRIMARY KEY (run_id, content_id, ott_provider_id, region, offer_type)
FOREIGN KEY (run_id) REFERENCES ingest.ingestion_runs(run_id) ON DELETE CASCADE
FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE RESTRICT
FOREIGN KEY (ott_provider_id) REFERENCES catalog.ott_providers(ott_provider_id) ON DELETE RESTRICT
CHECK (region ~ '^[A-Z]{2}$')
CHECK (char_length(btrim(offer_type)) > 0)
CHECK (external_url IS NULL OR external_url ~ '^https://[^[:space:]]+$')
```

**추가 인덱스**

```sql
-- PK/UK 기본 인덱스 외 추가 없음
```

**처리·삭제/시행 규칙**

- 원시 관측 manifest는 전용 완전성 검증 후에만 현재 상태에 반영. 부분·failed·stale은 현 상태 보존.
- 실행 row의 source/scope/media_type과 관측 종류 일치 검사도 최종화 경로의 의무.

# v0.0.20 CSV 보완 기준

최신 staging CSV 매핑은 [12번 매핑표](12_최신CSV_테이블_컬럼_매핑표.md), 현행 v1.0→v1.1 변경은 [14번 변경 목록](14_v1.1_변경목록_및_마이그레이션.md)을 따른다. 증분 SQL은 [content_db 15번](15_v1.0_to_v1.1_migration.sql)과 [auth_db 15번](15_v1.0_to_v1.1_migration_auth.sql), 빈 검증 DB의 구조 기준은 [06_구조DDL_SQL/](06_구조DDL_SQL/README.md)이다. 과거 이행 경로는 [먼저읽기](00_먼저읽기.md)의 버전별 변경 확인을 따른다.

- `catalog.contents`: `backdrop_path TEXT NULL`, `is_adult BOOLEAN NOT NULL DEFAULT false` 추가.
- `catalog.tv_series_details`: `certification_country`, `certification_raw`, `certification_normalized` 추가.
- `catalog.people`: `profile_path TEXT NULL` 추가. `profile_url`은 중복 저장하지 않는다.
- `catalog.content_credits`: `character_name TEXT NULL`, `is_major_cast BOOLEAN NOT NULL DEFAULT false` 추가.
- `catalog.contents`: 대표 영상 `video_*` 8개 nullable 컬럼 추가. 콘텐츠당 최대 1개이고 Trailer → Teaser → Clip 순으로 선정한다.
- `catalog.content_videos`: v0.0.21에서 제거. 영화·TV 상세에도 영상 컬럼을 두지 않는다.
- `rag.content_search_documents`: 합성 `embedding_text`, `document_input` 제거. 임베딩 시 overview + situations + tags + keywords + tagline을 동적 조합한다.
- `catalog.content_ott_availability.external_url`: `url_*` 딥링크의 단일 저장 위치이며 HTTPS 형식을 검사한다.
