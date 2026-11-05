-- 오늘한편 통합 ERD v0.0.19 / ops_db / 빈 격리 검증 DB용 구조 DDL
-- 운영 migration/검색함수/권한/활성전환 구현 파일이 아님. 실제 엔진 검증 미실행.
-- 03_Phase3_구현및검증_인계.md의 교차행 불변/상태전이 의무를 구현하기 전 서비스 연결 금지.
BEGIN;
DO $$ BEGIN IF current_setting('todaymovie.bootstrap_target_db', true) IS DISTINCT FROM current_database() THEN RAISE EXCEPTION 'explicit verification DB guard required'; END IF; END $$;
CREATE SCHEMA IF NOT EXISTS ops;

-- 자동 감지 상태와 운영자 확인
CREATE TABLE ops.alerts (
    alert_id UUID NOT NULL,
    fingerprint TEXT NOT NULL,
    title TEXT NOT NULL,
    feature TEXT NOT NULL,
    environment TEXT NOT NULL,
    evidence_summary TEXT NOT NULL,
    detection_status TEXT NOT NULL,
    review_status TEXT DEFAULT 'UNREVIEWED' NOT NULL,
    first_detected_at TIMESTAMPTZ NOT NULL,
    last_updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    signal_starts_at TIMESTAMPTZ NOT NULL,
    signal_ends_at TIMESTAMPTZ DEFAULT NULL,
    reviewer_user_id UUID DEFAULT NULL,
    reviewer_ref TEXT DEFAULT NULL,
    review_started_at TIMESTAMPTZ DEFAULT NULL,
    review_note TEXT DEFAULT NULL,
    incident_id UUID DEFAULT NULL,
    review_completed_at TIMESTAMPTZ,
    retain_until TIMESTAMPTZ,
    PRIMARY KEY (alert_id),
    UNIQUE (fingerprint),
    CHECK (feature IN ('SYSTEM_REC','CUSTOM_REC_CHAT','CUSTOM_PERSONA_CREATE','CHAT_HISTORY','SEARCH','SYSTEM_CHAT','AUTH') AND feature <> 'AUTH'),
    CHECK (char_length(btrim(fingerprint))>0 AND char_length(btrim(title))>0 AND char_length(btrim(environment))>0 AND char_length(btrim(evidence_summary))>0),
    CHECK (detection_status IN ('FIRING','RESOLVED','UNKNOWN')),
    CHECK (review_status IN ('UNREVIEWED','IN_REVIEW','REVIEWED')),
    CHECK (review_status <> 'IN_REVIEW' OR (reviewer_ref IS NOT NULL AND review_started_at IS NOT NULL)),
    CHECK (review_status <> 'REVIEWED' OR (reviewer_ref IS NOT NULL AND review_note IS NOT NULL AND char_length(btrim(review_note))>0)),
    CHECK ((review_status='REVIEWED') = (review_completed_at IS NOT NULL))
);
COMMENT ON COLUMN ops.alerts.alert_id IS 'API alertId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.fingerprint IS 'Alertmanager 중복 수신 식별자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.title IS '검증·정제한 alertname/요약 제목 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.feature IS '자동 감지 대상 Feature; AUTH 제외 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.environment IS '배포 환경 label / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.evidence_summary IS '검증한 요약만 저장; 내부 오류 원문 없음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.detection_status IS 'FIRING / RESOLVED / UNKNOWN / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.review_status IS 'UNREVIEWED / IN_REVIEW / REVIEWED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.first_detected_at IS '첫 감지 시각; 반복 수신 시 불변 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.last_updated_at IS '최신 감지·확인·연결 변경 시 서버 갱신 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.signal_starts_at IS '현재 감지 회차 시작; 역순 판별용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.signal_ends_at IS 'resolved 신호 종료; firing은NULL 정규화 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.reviewer_user_id IS '확인 담당자의 계정 논리 참조 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.reviewer_ref IS 'API reviewer 표시 식별자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.review_started_at IS '확인 시작; 바로 종료한 경우NULL 허용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.review_note IS '확인 종료 사유 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.incident_id IS '연결된 장애는 최대1개 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.review_completed_at IS '확인 종료 서버 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.alerts.retain_until IS '확인 완료/마지막 변경 및 연결 장애 보존을 고려한 삭제 하한 / 일반 ERD v0.0.18 계승';

-- 운영 장애 등록 요청 중복 방지
CREATE TABLE ops.idempotency_keys (
    idempotency_id UUID NOT NULL,
    admin_user_id UUID NOT NULL,
    endpoint_key TEXT NOT NULL,
    key_hash TEXT NOT NULL,
    request_hash TEXT NOT NULL,
    status TEXT DEFAULT 'PROCESSING' NOT NULL,
    result_ref JSONB DEFAULT '{}'::jsonb NOT NULL,
    http_status SMALLINT DEFAULT NULL,
    response_snapshot JSONB DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (idempotency_id),
    UNIQUE (admin_user_id,endpoint_key,key_hash),
    CHECK (status IN ('PROCESSING','COMPLETED','FAILED','INVALIDATED')),
    CHECK (expires_at > created_at),
    CHECK (jsonb_typeof(result_ref)='object'),
    CHECK (response_snapshot IS NULL OR jsonb_typeof(response_snapshot)='object')
);
COMMENT ON COLUMN ops.idempotency_keys.idempotency_id IS '중복 관리 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.admin_user_id IS '인증 관리자 계정 ID 논리 참조 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.endpoint_key IS '메서드+라우트 템플릿; 예 POST /personas/{personaId}/chat-requests / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.key_hash IS 'Idempotency-Key 해시 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.request_hash IS '실제 경로 인자+정규화 본문의 지문 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.status IS 'PROCESSING / COMPLETED / FAILED / INVALIDATED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.result_ref IS 'chatRequestId·recommendationId 등 복구 참조; 민감 본문 중복 저장 최소화 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.http_status IS '재사용할 최종 HTTP 상태 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.response_snapshot IS '빠른 생성·클릭 등 재사용할 최소 JSON 응답 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.created_at IS '최초 접수 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.idempotency_keys.expires_at IS '중복 보장 종료 / 일반 ERD v0.0.18 계승';

-- 장애 영향 기능
CREATE TABLE ops.incident_features (
    incident_id UUID NOT NULL,
    feature TEXT NOT NULL,
    PRIMARY KEY (incident_id, feature),
    CHECK (feature IN ('SYSTEM_REC','CUSTOM_REC_CHAT','CUSTOM_PERSONA_CREATE','CHAT_HISTORY','SEARCH','SYSTEM_CHAT','AUTH'))
);
COMMENT ON COLUMN ops.incident_features.incident_id IS '장애 FK / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_features.feature IS 'API Feature enum / 일반 ERD v0.0.18 계승';

-- 조치 메모와 불변 변경 이력
CREATE TABLE ops.incident_timeline (
    entry_id UUID NOT NULL,
    incident_id UUID NOT NULL,
    type TEXT NOT NULL,
    author_user_id UUID DEFAULT NULL,
    author_ref TEXT NOT NULL,
    text TEXT NOT NULL,
    details JSONB DEFAULT '{}'::jsonb NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (entry_id),
    CHECK (type IN ('NOTE','STATUS','EDIT','LINK')),
    CHECK (char_length(btrim(author_ref))>0 AND char_length(btrim(text))>0),
    CHECK (jsonb_typeof(details)='object')
);
COMMENT ON COLUMN ops.incident_timeline.entry_id IS '내부 timeline 순서 ID; NOTE의 API noteId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.incident_id IS '장애 FK / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.type IS 'NOTE / STATUS / EDIT / LINK / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.author_user_id IS '서버의 현재 관리자 논리 참조; 탈퇴 시NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.author_ref IS 'API author용 표시 식별자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.text IS '정제된 메모 또는 서버 생성 변경 요약 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.details IS '정제된 변경 필드·알림 ID 등 기계 판독용; 민감 원문 금지 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incident_timeline.created_at IS '서버 기록 시각 / 일반 ERD v0.0.18 계승';

-- 장애 대응·복구 확인
CREATE TABLE ops.incidents (
    incident_id UUID NOT NULL,
    title TEXT NOT NULL,
    status TEXT DEFAULT 'CHECKING' NOT NULL,
    impact TEXT NOT NULL,
    occurred_at TIMESTAMPTZ DEFAULT NULL,
    expected_recovery_at TIMESTAMPTZ DEFAULT NULL,
    notice_status TEXT DEFAULT 'UNKNOWN' NOT NULL,
    notice_message TEXT DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    recovered_at TIMESTAMPTZ DEFAULT NULL,
    recovery_note TEXT DEFAULT NULL,
    confirmed_by_user_id UUID DEFAULT NULL,
    confirmed_by_ref TEXT DEFAULT NULL,
    closed_recorded_at TIMESTAMPTZ,
    retain_until TIMESTAMPTZ,
    PRIMARY KEY (incident_id),
    CHECK (status IN ('CHECKING','RESPONDING','RECOVERED')),
    CHECK (char_length(btrim(title)) > 0 AND char_length(btrim(impact)) > 0),
    CHECK (notice_status IN ('UNKNOWN','NONE','ACTIVE','ENDED')),
    CHECK (notice_status <> 'ACTIVE' OR (notice_message IS NOT NULL AND char_length(btrim(notice_message))>0)),
    CHECK ((status='RECOVERED' AND recovered_at IS NOT NULL AND recovery_note IS NOT NULL AND char_length(btrim(recovery_note))>0 AND confirmed_by_ref IS NOT NULL) OR (status<>'RECOVERED' AND recovered_at IS NULL AND recovery_note IS NULL AND confirmed_by_user_id IS NULL AND confirmed_by_ref IS NULL)),
    CHECK (updated_at >= created_at),
    CHECK ((status='RECOVERED') = (closed_recorded_at IS NOT NULL)),
    CHECK (retain_until IS NULL OR closed_recorded_at IS NOT NULL)
);
COMMENT ON COLUMN ops.incidents.incident_id IS 'API incidentId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.title IS '장애 제목·trim 후 비빈값 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.status IS 'CHECKING / RESPONDING / RECOVERED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.impact IS '영향 요약 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.occurred_at IS '발생 시각 미확인 허용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.expected_recovery_at IS '복구 예정 미정 허용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.notice_status IS 'UNKNOWN / NONE / ACTIVE / ENDED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.notice_message IS '실제 공지 게시 동작이 아닌 안내 기록 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.created_at IS '등록 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.updated_at IS '내용·상태·연결·메모 변경 시 서버 갱신 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.recovered_at IS '요청의 실제 복구 확인 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.recovery_note IS '복구 확인 내용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.confirmed_by_user_id IS '복구 확인자의 계정 논리 참조; 일반 표시 정리 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.confirmed_by_ref IS 'API confirmedBy용 운영자 표시 식별 문자열 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.closed_recorded_at IS '서버가 복구 종료를 커밋한 시각, 사용자 입력 recovered_at과 구분 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.incidents.retain_until IS '종료/추가 기록을 고려한 내부1년 삭제 가능 하한 / 일반 ERD v0.0.18 계승';

-- 내부 알림 수신 전용 토큰
CREATE TABLE ops.service_credentials (
    service_token_id UUID NOT NULL,
    name TEXT NOT NULL,
    token_hash TEXT NOT NULL,
    scopes TEXT[] NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ DEFAULT NULL,
    PRIMARY KEY (service_token_id),
    UNIQUE (token_hash),
    CHECK (char_length(btrim(name)) > 0),
    CHECK (scopes = ARRAY['alerts:write']::text[]),
    CHECK (expires_at > created_at),
    CHECK (revoked_at IS NULL OR revoked_at >= created_at)
);
COMMENT ON COLUMN ops.service_credentials.service_token_id IS '내부 토큰 관리 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.name IS '운영 설정의 발신 시스템 식별명 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.token_hash IS 'SERVICE 전용 난수 토큰 해시 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.scopes IS '현재 API는 alerts:write만 지원 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.created_at IS '발급 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.expires_at IS '만료 필수; 수명·회전 주기는 CN 결정 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.service_credentials.revoked_at IS '운영 폐기 시각 / 일반 ERD v0.0.18 계승';

-- 탈퇴·비회원 만료의 로컬 쓰기 차단 및 정리 확인
CREATE TABLE ops.subject_cleanup_receipts (
    subject_id UUID NOT NULL,
    subject_kind TEXT NOT NULL,
    cleanup_request_id UUID NOT NULL,
    status TEXT DEFAULT 'BLOCKED' NOT NULL,
    blocked_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ,
    purge_after TIMESTAMPTZ,
    replay_safe_after TIMESTAMPTZ,
    PRIMARY KEY (subject_kind,subject_id),
    UNIQUE (cleanup_request_id),
    CHECK (subject_kind IN ('MEMBER','GUEST')),
    CHECK (status IN ('BLOCKED','COMPLETED')),
    CHECK ((status='COMPLETED') = (completed_at IS NOT NULL)),
    CHECK (completed_at IS NULL OR completed_at >= blocked_at),
    CHECK ((status='BLOCKED' AND purge_after IS NULL) OR (status='COMPLETED' AND (purge_after IS NULL OR (replay_safe_after IS NOT NULL AND purge_after >= completed_at AND purge_after >= replay_safe_after))))
);
COMMENT ON COLUMN ops.subject_cleanup_receipts.subject_id IS 'MEMBER는 user_id, GUEST는 actor_id / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.subject_kind IS 'MEMBER / GUEST / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.cleanup_request_id IS '인증 발급 정리 요청 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.status IS 'BLOCKED / COMPLETED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.blocked_at IS '로컬 쓰기 금지 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.completed_at IS '로컬 정리 커밋 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.purge_after IS '안전 조건 확인 후 삭제 대상 시각. 미확인 시 NULL, 추가 유예일 없음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN ops.subject_cleanup_receipts.replay_safe_after IS '기존 자격/진행작업/재시도의 유효 재생 상한. 근거 확인 없이 임의 시각 입력 금지 / 일반 ERD v0.0.18 계승';
ALTER TABLE ops.alerts ADD FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE RESTRICT;
ALTER TABLE ops.incident_features ADD FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE CASCADE;
ALTER TABLE ops.incident_timeline ADD FOREIGN KEY (incident_id) REFERENCES ops.incidents(incident_id) ON DELETE RESTRICT;
CREATE INDEX ops_alerts_list_idx ON ops.alerts (review_status, last_updated_at DESC, alert_id);
CREATE INDEX ops_alerts_incident_idx ON ops.alerts (incident_id);
CREATE INDEX ops_alerts_filter_idx ON ops.alerts (feature, detection_status);
CREATE INDEX ops_idempotency_expiry_idx ON ops.idempotency_keys(expires_at);
CREATE INDEX ops_incident_timeline_order_idx ON ops.incident_timeline (incident_id, created_at, entry_id);
CREATE INDEX ops_incidents_status_idx ON ops.incidents (status, updated_at DESC, incident_id);
CREATE FUNCTION ops.touch_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := CURRENT_TIMESTAMP; RETURN NEW; END;
$$;
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON ops.incidents FOR EACH ROW EXECUTE FUNCTION ops.touch_updated_at();
COMMIT;
-- 이 파일은 구조만 생성. 실제 검색/활성화/최종화 함수와 권한은 Phase3에서 별도 구현/검증.
