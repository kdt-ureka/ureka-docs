-- 오늘한편 통합 ERD v0.0.21 / auth_db / 빈 격리 검증 DB용 구조 DDL
-- 운영 migration/검색함수/권한/활성전환 구현 파일이 아님. 실제 엔진 검증 미실행.
-- 03_Phase3_구현및검증_인계.md의 교차행 불변/상태전이 의무를 구현하기 전 서비스 연결 금지.
BEGIN;
DO $$ BEGIN IF current_setting('todaymovie.bootstrap_target_db', true) IS DISTINCT FROM current_database() THEN RAISE EXCEPTION 'explicit verification DB guard required'; END IF; END $$;
CREATE SCHEMA IF NOT EXISTS auth;

-- 일반·구글·네이버 계정 및 가입 상태
CREATE TABLE auth.accounts (
    user_id UUID NOT NULL,
    provider TEXT NOT NULL,
    provider_subject TEXT NOT NULL,
    username TEXT,
    email TEXT,
    password_hash TEXT,
    nickname TEXT,
    email_verified_at TIMESTAMPTZ,
    status TEXT DEFAULT 'PENDING_SIGNUP' NOT NULL,
    auth_version BIGINT DEFAULT 1 NOT NULL,
    kind TEXT DEFAULT 'MEMBER' NOT NULL,
    name TEXT,
    password_change_required BOOLEAN DEFAULT FALSE NOT NULL,
    last_login_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (user_id),
    UNIQUE (provider, provider_subject),
    CHECK (provider IN ('LOCAL','GOOGLE','NAVER')),
    CHECK (status IN ('PENDING_SIGNUP','ACTIVE','WITHDRAWING','DISABLED')),
    CHECK (auth_version > 0),
    CHECK (provider <> 'LOCAL' OR (username IS NOT NULL AND password_hash IS NOT NULL AND (kind = 'ADMIN' OR email IS NOT NULL))),
    CHECK (provider = 'LOCAL' OR (username IS NULL AND password_hash IS NULL)),
    CHECK (provider <> 'LOCAL' OR (username ~ '^[a-z0-9]{4,20}$' AND provider_subject = username)),
    CHECK (nickname IS NULL OR (char_length(nickname) BETWEEN 2 AND 10 AND nickname ~ '^[A-Za-z0-9가-힣]+$')),
    CHECK (status <> 'ACTIVE' OR kind = 'ADMIN' OR nickname IS NOT NULL),
    CHECK (status <> 'ACTIVE' OR provider <> 'LOCAL' OR kind = 'ADMIN' OR email_verified_at IS NOT NULL),
    CHECK (char_length(btrim(provider_subject)) > 0),
    CHECK (kind IN ('MEMBER','ADMIN')),
    CHECK (kind <> 'MEMBER' OR (name IS NULL AND password_change_required = FALSE AND last_login_at IS NULL AND status <> 'DISABLED')),
    CHECK (kind <> 'ADMIN' OR (provider = 'LOCAL' AND email IS NULL AND nickname IS NULL AND email_verified_at IS NULL AND name IS NOT NULL AND char_length(name) BETWEEN 1 AND 30 AND status IN ('ACTIVE','DISABLED'))),
    CHECK (updated_at >= created_at)
);
COMMENT ON COLUMN auth.accounts.user_id IS '로그인 수단별 별도 계정 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.provider IS 'LOCAL / GOOGLE / NAVER / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.provider_subject IS 'LOCAL은 정규 username, 소셜은 제공자의 불변 사용자 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.username IS 'LOCAL 전용 로그인 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.email IS 'trim·소문자. 소셜은 제공되지 않으면 NULL 허용하는 상세 설계안 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.password_hash IS 'LOCAL 전용 해시. 소셜은 NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.nickname IS 'NFC·2~10자. 소셜 가입 진행 중 NULL 허용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.email_verified_at IS '실제 확인한 시각만 저장. 소셜 여부로 임의 채우지 않음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.status IS 'PENDING_SIGNUP / ACTIVE / WITHDRAWING / DISABLED(관리자 계정 꺼짐) / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.auth_version IS '계정 전체 차단/권한 상태의 단조 증가 버전, Redis 재구성 및 갱신 검증 기준 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.kind IS 'MEMBER(회원) / ADMIN(관리자 전용 계정). 회원 기능은 MEMBER만 본다 / 관리자 전용 계정 (ADMIN-004~006)';
COMMENT ON COLUMN auth.accounts.name IS '관리자 이름 1~30자. 회원은 NULL / 관리자 전용 계정 (ADMIN-004~006)';
COMMENT ON COLUMN auth.accounts.password_change_required IS '임시 비밀번호로 만든 관리자 계정이면 TRUE. 비밀번호를 바꾸면 FALSE / 관리자 전용 계정 (ADMIN-004~006)';
COMMENT ON COLUMN auth.accounts.last_login_at IS '관리자 로그인에 성공한 마지막 시각. 회원은 NULL / 관리자 전용 계정 (ADMIN-004~006)';
COMMENT ON COLUMN auth.accounts.created_at IS '생성 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.accounts.updated_at IS '변경 시 서버 갱신 / 일반 ERD v0.0.18 계승';

-- 회원·비회원의 서비스 이용 주체
CREATE TABLE auth.actors (
    actor_id UUID NOT NULL,
    kind TEXT NOT NULL,
    user_id UUID DEFAULT NULL,
    guest_token_hash TEXT DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ DEFAULT NULL,
    PRIMARY KEY (actor_id),
    UNIQUE (user_id),
    UNIQUE (guest_token_hash),
    CHECK ((kind='MEMBER' AND user_id IS NOT NULL AND guest_token_hash IS NULL AND expires_at IS NULL) OR (kind='GUEST' AND user_id IS NULL AND guest_token_hash IS NOT NULL AND expires_at IS NOT NULL)),
    CHECK (expires_at IS NULL OR expires_at > created_at)
);
COMMENT ON COLUMN auth.actors.actor_id IS '대화·한도·요청의 공통 소유 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.actors.kind IS 'MEMBER / GUEST / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.actors.user_id IS 'MEMBER의 회원 FK; GUEST는 NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.actors.guest_token_hash IS 'guestToken Bearer 원문의 해시; MEMBER는 NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.actors.created_at IS '회원 주체 또는 비회원 최초 발급 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.actors.expires_at IS 'GUEST 최초 발급+7일; MEMBER는 NULL / 일반 ERD v0.0.18 계승';

-- 가입 전 이메일 인증·일회성 가입 증명
CREATE TABLE auth.email_verifications (
    verification_id UUID NOT NULL,
    email TEXT NOT NULL,
    code_digest TEXT NOT NULL,
    proof_token_hash TEXT DEFAULT NULL,
    status TEXT DEFAULT 'PENDING' NOT NULL,
    failed_attempts SMALLINT DEFAULT 0 NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    verified_at TIMESTAMPTZ DEFAULT NULL,
    consumed_at TIMESTAMPTZ DEFAULT NULL,
    consumed_user_id UUID DEFAULT NULL,
    PRIMARY KEY (verification_id),
    UNIQUE (proof_token_hash),
    CHECK (status IN ('PENDING','VERIFIED','INVALIDATED','FAILED')),
    CHECK (failed_attempts BETWEEN 0 AND 5),
    CHECK (expires_at > created_at),
    CHECK ((consumed_at IS NULL) = (consumed_user_id IS NULL))
);
COMMENT ON COLUMN auth.email_verifications.verification_id IS 'API verificationId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.email IS '인증 대상 이메일; 발송·재발송 직렬화 키 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.code_digest IS '6자리 코드의 서버 비밀키 기반 HMAC 등; 원문 미보관 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.proof_token_hash IS '인증 성공 후 발급한 가입 증명 토큰의 해시 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.status IS 'PENDING / VERIFIED / INVALIDATED / FAILED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.failed_attempts IS '코드 실패 횟수; 5회 도달 시 무효 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.created_at IS '코드 발급 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.expires_at IS '코드 및 가입 증명의 유효 종료 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.verified_at IS '코드 확인 성공 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.consumed_at IS '가입에서 증명을 한 번 사용한 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.email_verifications.consumed_user_id IS '증명을 소비한 가입 완료 회원 / 일반 ERD v0.0.18 계승';

-- 개인정보처리시스템 접근권한 변경 이력
CREATE TABLE auth.permission_change_events (
    event_id UUID NOT NULL,
    subject_ref TEXT NOT NULL,
    operator_ref TEXT NOT NULL,
    permission TEXT NOT NULL,
    action TEXT NOT NULL,
    occurred_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    request_id TEXT NOT NULL,
    retain_until TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (event_id),
    UNIQUE (request_id,subject_ref,permission,action),
    CHECK (action IN ('GRANT','REVOKE')),
    CHECK (retain_until > occurred_at)
);
COMMENT ON COLUMN auth.permission_change_events.event_id IS '이력 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.subject_ref IS '권한 대상의 통제된 감사 식별자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.operator_ref IS '변경 수행자 또는 운영 작업 식별자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.permission IS '권한 코드 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.action IS 'GRANT / REVOKE / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.occurred_at IS '서버 기록 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.request_id IS '중복 기록/추적 키 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.permission_change_events.retain_until IS 'occurred_at에서 달력3년 이상, 명시 산출 / 일반 ERD v0.0.18 계승';

-- 현재·과거 약관의 변경 불가능한 버전
CREATE TABLE auth.term_versions (
    term_version_id UUID NOT NULL,
    term_code TEXT NOT NULL,
    version TEXT NOT NULL,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    required BOOLEAN NOT NULL,
    effective_at TIMESTAMPTZ NOT NULL,
    change_summary TEXT DEFAULT NULL,
    PRIMARY KEY (term_version_id),
    UNIQUE (term_code, version),
    UNIQUE (term_code, effective_at)
);
COMMENT ON COLUMN auth.term_versions.term_version_id IS '약관 버전 내부 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.term_code IS '약관 종류; API termId와 대응하는 안정 코드 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.version IS '해당 약관 종류의 버전 문자열 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.title IS '팝업 제목 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.body IS '그 버전의 약관 본문; URL만 바뀌어 과거 내용이 달라지지 않음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.required IS '해당 버전 필수 동의 여부 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.effective_at IS '효력 시작 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.term_versions.change_summary IS '변경 안내 요약; 최초 버전은 NULL 가능 / 일반 ERD v0.0.18 계승';

-- 회원의 버전별 약관 동의 이력
CREATE TABLE auth.user_consents (
    consent_id UUID NOT NULL,
    event_order BIGINT GENERATED BY DEFAULT AS IDENTITY NOT NULL,
    user_id UUID NOT NULL,
    term_version_id UUID NOT NULL,
    agreed BOOLEAN NOT NULL,
    recorded_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (consent_id),
    UNIQUE (event_order)
);
COMMENT ON COLUMN auth.user_consents.consent_id IS '동의 기록 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_consents.event_order IS '동일 시각에도 순서를 정하는 증가값 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_consents.user_id IS '동의 회원 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_consents.term_version_id IS '실제 동의 대상 버전 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_consents.agreed IS '해당 동의 값 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_consents.recorded_at IS '기록 시각 / 일반 ERD v0.0.18 계승';

-- 서버가 관리하는 현재 회원 역할
CREATE TABLE auth.user_roles (
    user_id UUID NOT NULL,
    role TEXT NOT NULL,
    PRIMARY KEY (user_id, role),
    CHECK (role IN ('USER','ADMIN','SUPER_ADMIN'))
);
COMMENT ON COLUMN auth.user_roles.user_id IS '역할을 가진 회원 FK / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.user_roles.role IS 'USER / ADMIN / SUPER_ADMIN / 일반 ERD v0.0.18 계승';

-- 탈퇴 전체 진행 원장
CREATE TABLE auth.withdrawal_requests (
    request_id UUID NOT NULL,
    user_id UUID,
    status TEXT DEFAULT 'PROCESSING' NOT NULL,
    requested_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ,
    purge_after TIMESTAMPTZ,
    PRIMARY KEY (request_id),
    CHECK (status IN ('PROCESSING','COMPLETED')),
    CHECK ((status='PROCESSING' AND user_id IS NOT NULL AND completed_at IS NULL) OR (status='COMPLETED' AND completed_at IS NOT NULL)),
    CHECK (completed_at IS NULL OR completed_at >= requested_at),
    CHECK ((status='PROCESSING' AND purge_after IS NULL) OR (status='COMPLETED' AND user_id IS NULL AND purge_after IS NOT NULL AND purge_after=completed_at))
);
COMMENT ON COLUMN auth.withdrawal_requests.request_id IS '탈퇴 작업 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_requests.user_id IS '처리 중 계정 ID 논리 연결. 계정 삭제 후 NULL로 정리 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_requests.status IS 'PROCESSING / COMPLETED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_requests.requested_at IS '접수 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_requests.completed_at IS '전체 삭제·필요 자격 차단 확인 후 완료 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_requests.purge_after IS '전체 완료 즉시 삭제 대상 시각(=completed_at). 처리 중 NULL / 일반 ERD v0.0.18 계승';

-- 서비스별 탈퇴 정리·재시도
CREATE TABLE auth.withdrawal_targets (
    request_id UUID NOT NULL,
    target_service TEXT NOT NULL,
    status TEXT DEFAULT 'PENDING' NOT NULL,
    attempt_count INTEGER DEFAULT 0 NOT NULL,
    next_attempt_at TIMESTAMPTZ,
    last_attempted_at TIMESTAMPTZ,
    lease_until TIMESTAMPTZ,
    last_error_code TEXT,
    completed_at TIMESTAMPTZ,
    PRIMARY KEY (request_id, target_service),
    CHECK (target_service IN ('AUTH_REDIS','CHAT','CONTENT','OPS')),
    CHECK (status IN ('PENDING','PROCESSING','RETRY_WAIT','COMPLETED')),
    CHECK (attempt_count >= 0),
    CHECK ((status='COMPLETED') = (completed_at IS NOT NULL))
);
COMMENT ON COLUMN auth.withdrawal_targets.request_id IS '탈퇴 원장 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.target_service IS 'AUTH_REDIS / CHAT / CONTENT / OPS / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.status IS 'PENDING / PROCESSING / RETRY_WAIT / COMPLETED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.attempt_count IS '전송 시 증가 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.next_attempt_at IS '재시도 예정 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.last_attempted_at IS '최근 시도 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.lease_until IS '중단 worker의 작업 회수 기준 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.last_error_code IS '정제된 오류 코드, 민감 원문 없음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN auth.withdrawal_targets.completed_at IS '정리 완료 응답을 받은 시각 / 일반 ERD v0.0.18 계승';
ALTER TABLE auth.actors ADD FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE;
ALTER TABLE auth.email_verifications ADD FOREIGN KEY (consumed_user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE;
ALTER TABLE auth.user_consents ADD FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE;
ALTER TABLE auth.user_consents ADD FOREIGN KEY (term_version_id) REFERENCES auth.term_versions(term_version_id) ON DELETE RESTRICT;
ALTER TABLE auth.user_roles ADD FOREIGN KEY (user_id) REFERENCES auth.accounts(user_id) ON DELETE CASCADE;
ALTER TABLE auth.withdrawal_targets ADD FOREIGN KEY (request_id) REFERENCES auth.withdrawal_requests(request_id) ON DELETE CASCADE;
CREATE UNIQUE INDEX accounts_local_username_uk ON auth.accounts(username) WHERE provider='LOCAL';
CREATE UNIQUE INDEX accounts_local_email_uk ON auth.accounts(email) WHERE provider='LOCAL';
CREATE UNIQUE INDEX accounts_nickname_uk ON auth.accounts(lower(nickname)) WHERE nickname IS NOT NULL;
CREATE INDEX app_actors_idx_1 ON auth.actors (expires_at);
CREATE INDEX auth_email_verifications_idx_1 ON auth.email_verifications (email, created_at DESC);
CREATE INDEX auth_email_verifications_idx_2 ON auth.email_verifications (expires_at);
CREATE INDEX permission_events_subject_idx ON auth.permission_change_events(subject_ref,occurred_at);
CREATE INDEX auth_user_consents_idx_1 ON auth.user_consents (user_id, term_version_id, event_order DESC);
CREATE UNIQUE INDEX withdrawals_one_open ON auth.withdrawal_requests(user_id) WHERE status='PROCESSING';
CREATE INDEX withdrawal_retry_idx ON auth.withdrawal_targets(status,next_attempt_at);
CREATE FUNCTION auth.touch_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := CURRENT_TIMESTAMP; RETURN NEW; END;
$$;
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON auth.accounts FOR EACH ROW EXECUTE FUNCTION auth.touch_updated_at();
COMMIT;
-- 이 파일은 구조만 생성. 실제 검색/활성화/최종화 함수와 권한은 Phase3에서 별도 구현/검증.
