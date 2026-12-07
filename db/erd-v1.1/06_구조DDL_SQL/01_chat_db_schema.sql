-- 오늘한편 통합 ERD v1.1 / chat_db / 빈 격리 검증 DB용 구조 DDL
-- 운영 migration/검색함수/권한/활성전환 구현 파일이 아님. 실제 엔진 검증 미실행.
-- 03_Phase3_구현및검증_인계.md의 교차행 불변/상태전이 의무를 구현하기 전 서비스 연결 금지.
BEGIN;
DO $$ BEGIN IF current_setting('todaymovie.bootstrap_target_db', true) IS DISTINCT FROM current_database() THEN RAISE EXCEPTION 'explicit verification DB guard required'; END IF; END $$;
CREATE SCHEMA IF NOT EXISTS chat;

-- 추천과 독립적인 채팅 접수·실패·복구 기록
CREATE TABLE chat.chat_requests (
    chat_request_id UUID NOT NULL,
    actor_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    persona_id UUID NOT NULL,
    user_message_id UUID NOT NULL,
    assistant_message_id UUID DEFAULT NULL,
    status TEXT DEFAULT 'PROCESSING' NOT NULL,
    input_snapshot JSONB NOT NULL,
    usage_date DATE NOT NULL,
    usage_kind TEXT DEFAULT 'CHAT' NOT NULL,
    error_code TEXT DEFAULT NULL,
    error_message TEXT DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ DEFAULT NULL,
    processing_deadline_at TIMESTAMPTZ NOT NULL,
    lease_owner TEXT,
    lease_until TIMESTAMPTZ,
    PRIMARY KEY (chat_request_id),
    UNIQUE (user_message_id),
    UNIQUE (assistant_message_id),
    UNIQUE (chat_request_id, conversation_id, actor_id, persona_id),
    CHECK (status IN ('PROCESSING','COMPLETED','FAILED')),
    CHECK (jsonb_typeof(input_snapshot)='object'),
    CHECK (status <> 'COMPLETED' OR assistant_message_id IS NOT NULL),
    CHECK (status <> 'FAILED' OR error_code IS NOT NULL),
    CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL)),
    CHECK (usage_kind = 'CHAT'),
    CHECK (processing_deadline_at > created_at)
);
COMMENT ON COLUMN chat.chat_requests.chat_request_id IS 'API chatRequestId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.actor_id IS '인증·식별된 소유자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.conversation_id IS '메시지를 누적할 대화 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.persona_id IS '대화의 페르소나 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.user_message_id IS '해당 사용자 메시지 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.assistant_message_id IS '처리 중·완료·실패 답변 메시지 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.status IS 'PROCESSING / COMPLETED / FAILED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.usage_kind IS '한도 종류. 채팅 요청은 CHAT 고정 / v0.0.21 제품 결정';
COMMENT ON COLUMN chat.chat_requests.input_snapshot IS '취향·OTT·최종조건·문맥 참조·제외목록의 불변 입력 사본; API 응답 미노출 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.usage_date IS '차감한 KST 날짜; 요청 후 자정 경과에도 변경하지 않음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.error_code IS '실패 시 API 오류 코드 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.error_message IS '사용자 안내용 오류; 제공자 비밀정보 제외 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.created_at IS '접수 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.completed_at IS '완료·실패 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.processing_deadline_at IS '접수 시 timeout 설정으로 산출, 복구 worker 회수 기준 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.lease_owner IS '현재 처리 worker ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.chat_requests.lease_until IS '작업 임대 종료 / 일반 ERD v0.0.18 계승';

-- 이용 주체·페르소나별 단일 누적 대화
CREATE TABLE chat.conversations (
    conversation_id UUID NOT NULL,
    actor_id UUID NOT NULL,
    persona_id UUID NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (conversation_id),
    UNIQUE (actor_id, persona_id),
    UNIQUE (conversation_id, actor_id, persona_id)
);
COMMENT ON COLUMN chat.conversations.conversation_id IS 'API conversationId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.conversations.actor_id IS '회원 또는 비회원 소유자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.conversations.persona_id IS '현재 페르소나 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.conversations.created_at IS '첫 메시지 접수 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.conversations.updated_at IS '마지막 메시지·상태 갱신 / 일반 ERD v0.0.18 계승';

-- KST 날짜·사용 종류별 일일 사용량
CREATE TABLE chat.daily_message_usage (
    actor_id UUID NOT NULL,
    usage_date DATE NOT NULL,
    usage_kind TEXT DEFAULT 'CHAT' NOT NULL,
    daily_limit INTEGER NOT NULL,
    used_count INTEGER DEFAULT 0 NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (actor_id, usage_date, usage_kind),
    CHECK (usage_kind IN ('CHAT','GENRE_RECOMMENDATION')),
    CHECK (daily_limit >= 0 AND used_count >= 0),
    CHECK (used_count <= daily_limit)
);
COMMENT ON COLUMN chat.daily_message_usage.actor_id IS '한도 적용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.daily_message_usage.usage_date IS '접수 시각을 Asia/Seoul로 변환한 날짜 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.daily_message_usage.daily_limit IS '생성 시 운영값 사본. CHAT GUEST3/MEMBER30, GENRE_RECOMMENDATION GUEST3/MEMBER10 / v0.0.21 제품 결정';
COMMENT ON COLUMN chat.daily_message_usage.usage_kind IS 'CHAT / GENRE_RECOMMENDATION / v0.0.21 제품 결정';
COMMENT ON COLUMN chat.daily_message_usage.used_count IS '접수한 요청 수. 실패해도 줄이지 않음 / v0.0.21 제품 결정';
COMMENT ON COLUMN chat.daily_message_usage.updated_at IS '마지막 차감 시각 / 일반 ERD v0.0.18 계승';

-- 사용자·엔드포인트별 24시간 중복 요청 방지
CREATE TABLE chat.idempotency_keys (
    idempotency_id UUID NOT NULL,
    actor_id UUID NOT NULL,
    endpoint_key TEXT NOT NULL,
    key_hash TEXT NOT NULL,
    request_hash TEXT NOT NULL,
    scope_persona_id UUID DEFAULT NULL,
    status TEXT DEFAULT 'PROCESSING' NOT NULL,
    result_ref JSONB DEFAULT '{}'::jsonb NOT NULL,
    http_status SMALLINT DEFAULT NULL,
    response_snapshot JSONB DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (idempotency_id),
    UNIQUE (actor_id, endpoint_key, key_hash),
    CHECK (status IN ('PROCESSING','COMPLETED','FAILED','INVALIDATED')),
    CHECK (expires_at > created_at),
    CHECK (jsonb_typeof(result_ref)='object'),
    CHECK (response_snapshot IS NULL OR jsonb_typeof(response_snapshot)='object')
);
COMMENT ON COLUMN chat.idempotency_keys.idempotency_id IS '중복 관리 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.actor_id IS '키 소유 이용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.endpoint_key IS '메서드+라우트 템플릿; 예 POST /personas/{personaId}/chat-requests / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.key_hash IS 'Idempotency-Key 해시 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.request_hash IS '실제 경로 인자+정규화 본문의 지문 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.scope_persona_id IS '페르소나 관련 결과의 정리 범위 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.status IS 'PROCESSING / COMPLETED / FAILED / INVALIDATED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.result_ref IS 'chatRequestId·recommendationId 등 복구 참조; 민감 본문 중복 저장 최소화 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.http_status IS '재사용할 최종 HTTP 상태 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.response_snapshot IS '빠른 생성·클릭 등 재사용할 최소 JSON 응답 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.created_at IS '최초 접수 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.idempotency_keys.expires_at IS '중복 보장 종료 / 일반 ERD v0.0.18 계승';

-- 회원별 관심 없음 3개월 제외
CREATE TABLE chat.ignored_contents (
    actor_id UUID NOT NULL,
    user_id UUID NOT NULL,
    content_id UUID NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, content_id),
    CHECK (expires_at > created_at)
);
COMMENT ON COLUMN chat.ignored_contents.actor_id IS '해당 MEMBER의 채팅 이용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.ignored_contents.user_id IS '등록 회원 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.ignored_contents.content_id IS '제외 작품 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.ignored_contents.created_at IS '해당 유효 제외 기간의 등록 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.ignored_contents.expires_at IS '제외 종료 시각 / 일반 ERD v0.0.18 계승';

-- 추천 유무와 무관한 사용자·답변 메시지
CREATE TABLE chat.messages (
    message_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    sequence_no BIGINT NOT NULL,
    role TEXT NOT NULL,
    content TEXT NOT NULL,
    payload JSONB DEFAULT '{}'::jsonb NOT NULL,
    status TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ DEFAULT NULL,
    PRIMARY KEY (message_id),
    UNIQUE (conversation_id, sequence_no),
    UNIQUE (message_id, conversation_id),
    CHECK (sequence_no > 0),
    CHECK (role IN ('USER','ASSISTANT')),
    CHECK (status IN ('PROCESSING','COMPLETED','FAILED')),
    CHECK (jsonb_typeof(payload)='object'),
    CHECK (completed_at IS NULL OR completed_at >= created_at),
    CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL))
);
COMMENT ON COLUMN chat.messages.message_id IS 'API messageId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.conversation_id IS '소속 대화 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.sequence_no IS '대화 안에서 증가하는 표시 순번 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.role IS 'USER / ASSISTANT / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.content IS '사용자 원문 또는 답변; 처리 중 빈 답변 허용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.payload IS 'conditions·finalOverrides 등 부가 구조화 입력 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.status IS 'PROCESSING / COMPLETED / FAILED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.created_at IS '생성 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.messages.completed_at IS '최종 완료·실패 시각 / 일반 ERD v0.0.18 계승';

-- 채팅 로컬 이용 주체
CREATE TABLE chat.participants (
    actor_id UUID NOT NULL,
    kind TEXT NOT NULL,
    user_id UUID,
    status TEXT DEFAULT 'ACTIVE' NOT NULL,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (actor_id),
    UNIQUE (actor_id,user_id),
    UNIQUE (user_id),
    CHECK (kind IN ('MEMBER','GUEST')),
    CHECK (status IN ('ACTIVE','BLOCKED')),
    CHECK ((kind='MEMBER' AND user_id IS NOT NULL AND expires_at IS NULL) OR (kind='GUEST' AND user_id IS NULL AND expires_at IS NOT NULL))
);
COMMENT ON COLUMN chat.participants.actor_id IS '인증 발급 actor ID 그대로 사용 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.kind IS 'MEMBER / GUEST / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.user_id IS 'MEMBER의 인증 계정 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.status IS 'ACTIVE / BLOCKED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.expires_at IS 'GUEST의 인증 발급 고정 만료 사본 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.created_at IS '로컬 생성 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.participants.updated_at IS '로컬 상태 변경 / 일반 ERD v0.0.18 계승';

-- 시스템·회원 커스텀 페르소나와 현재 취향
CREATE TABLE chat.personas (
    persona_id UUID NOT NULL,
    owner_actor_id UUID,
    owner_user_id UUID DEFAULT NULL,
    kind TEXT NOT NULL,
    display_name TEXT NOT NULL,
    definition JSONB NOT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (persona_id),
    UNIQUE (owner_user_id),
    CHECK ((kind='SYSTEM' AND owner_user_id IS NULL) OR (kind='CUSTOM' AND owner_user_id IS NOT NULL)),
    CHECK (char_length(btrim(display_name)) > 0),
    CHECK (kind <> 'CUSTOM' OR (char_length(display_name) BETWEEN 1 AND 20 AND display_name !~ E'[\n\r]')),
    CHECK (jsonb_typeof(definition)='object'),
    CHECK ((kind='SYSTEM' AND owner_actor_id IS NULL) OR (kind='CUSTOM' AND owner_actor_id IS NOT NULL))
);
COMMENT ON COLUMN chat.personas.persona_id IS 'API personaId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.owner_actor_id IS 'CUSTOM 소유 MEMBER actor, SYSTEM은 NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.owner_user_id IS 'CUSTOM 소유 회원; SYSTEM은 NULL / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.kind IS 'SYSTEM / CUSTOM / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.display_name IS '페르소나 표시 이름; 회원 닉네임 검증 규칙과 별개 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.definition IS '현재 장르 option_id, 시대 option_id, 설명, 지침 설정 / v0.0.21 제품 결정';
COMMENT ON COLUMN chat.personas.created_at IS '생성 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.personas.updated_at IS '이름·취향 변경 시각 / 일반 ERD v0.0.18 계승';

-- 추천 작품 카드와 이유
CREATE TABLE chat.recommendation_items (
    item_id UUID NOT NULL,
    run_id UUID NOT NULL,
    rank SMALLINT NOT NULL,
    content_id UUID NOT NULL,
    display_snapshot JSONB NOT NULL,
    reason TEXT NOT NULL,
    PRIMARY KEY (item_id),
    UNIQUE (run_id, rank),
    UNIQUE (run_id, content_id),
    CHECK (rank BETWEEN 1 AND 3),
    CHECK (char_length(btrim(reason)) > 0),
    CHECK (jsonb_typeof(display_snapshot)='object')
);
COMMENT ON COLUMN chat.recommendation_items.item_id IS '추천 카드 행 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_items.run_id IS '소속 추천 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_items.rank IS '1~3 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_items.content_id IS '카탈로그 내부 작품 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_items.display_snapshot IS '당시 제목·러닝타임·장르·설명·포스터·시청처 등의 카드 정보 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_items.reason IS '추천 이유 / 일반 ERD v0.0.18 계승';

-- 메시지 또는 장르 버튼에 의한 추천 실행
CREATE TABLE chat.recommendation_runs (
    run_id UUID NOT NULL,
    actor_id UUID NOT NULL,
    persona_id UUID NOT NULL,
    conversation_id UUID DEFAULT NULL,
    chat_request_id UUID DEFAULT NULL,
    input_snapshot JSONB NOT NULL,
    execution_versions JSONB DEFAULT '{}'::jsonb NOT NULL,
    status TEXT DEFAULT 'PROCESSING' NOT NULL,
    result_count SMALLINT DEFAULT 0 NOT NULL,
    notice TEXT DEFAULT NULL,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    completed_at TIMESTAMPTZ DEFAULT NULL,
    PRIMARY KEY (run_id),
    UNIQUE (chat_request_id),
    CHECK (chat_request_id IS NULL OR conversation_id IS NOT NULL),
    CHECK (jsonb_typeof(input_snapshot)='object'),
    CHECK (jsonb_typeof(execution_versions)='object'),
    CHECK (status IN ('PROCESSING','COMPLETED','FAILED')),
    CHECK (result_count BETWEEN 0 AND 3),
    CHECK ((status='PROCESSING' AND completed_at IS NULL) OR (status IN ('COMPLETED','FAILED') AND completed_at IS NOT NULL)),
    CHECK ((chat_request_id IS NULL AND conversation_id IS NULL) OR (chat_request_id IS NOT NULL AND conversation_id IS NOT NULL))
);
COMMENT ON COLUMN chat.recommendation_runs.run_id IS 'API recommendationId / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.actor_id IS '결과 소유자 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.persona_id IS '추천 페르소나 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.conversation_id IS '채팅 추천의 대화; 비메시지 추천은 NULL 가능 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.chat_request_id IS '채팅으로 발생한 경우의 요청 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.input_snapshot IS '실제 적용 취향·OTT·최종 조건·문맥·추천 제외 ID(채팅은 같은 대화에서 추천한 작품, 장르 추천은 직전 추천) / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.execution_versions IS '확인 가능한 모델·프롬프트 등 버전 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.status IS 'PROCESSING / COMPLETED / FAILED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.result_count IS '최종 추천 작품 수; 처리 중0 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.notice IS '부족·0편·실패 관련 사용자 안내 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.created_at IS '시작 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.recommendation_runs.completed_at IS '종료 시각 / 일반 ERD v0.0.18 계승';

-- 탈퇴·비회원 만료의 로컬 쓰기 차단 및 정리 확인
CREATE TABLE chat.subject_cleanup_receipts (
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
COMMENT ON COLUMN chat.subject_cleanup_receipts.subject_id IS 'MEMBER는 user_id, GUEST는 actor_id / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.subject_kind IS 'MEMBER / GUEST / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.cleanup_request_id IS '인증 발급 정리 요청 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.status IS 'BLOCKED / COMPLETED / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.blocked_at IS '로컬 쓰기 금지 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.completed_at IS '로컬 정리 커밋 시각 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.purge_after IS '안전 조건 확인 후 삭제 대상 시각. 미확인 시 NULL, 추가 유예일 없음 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.subject_cleanup_receipts.replay_safe_after IS '기존 자격/진행작업/재시도의 유효 재생 상한. 근거 확인 없이 임의 시각 입력 금지 / 일반 ERD v0.0.18 계승';

-- 회원의 찜·직접 봤어요
CREATE TABLE chat.user_content_states (
    actor_id UUID NOT NULL,
    user_id UUID NOT NULL,
    content_id UUID NOT NULL,
    is_bookmarked BOOLEAN DEFAULT false NOT NULL,
    is_watched BOOLEAN DEFAULT false NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (user_id,content_id)
);
COMMENT ON COLUMN chat.user_content_states.actor_id IS '회원의 로컬 이용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_content_states.user_id IS '인증 회원 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_content_states.content_id IS '작품 내부 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_content_states.is_bookmarked IS '찜 여부 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_content_states.is_watched IS '직접 표시한 봤어요 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_content_states.updated_at IS '변경 시각 / 일반 ERD v0.0.18 계승';

-- 회원 이용 OTT 설정의 단일 원본
CREATE TABLE chat.user_ott_providers (
    actor_id UUID NOT NULL,
    user_id UUID NOT NULL,
    ott_provider_id UUID NOT NULL,
    is_active BOOLEAN DEFAULT true NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (user_id, ott_provider_id)
);
COMMENT ON COLUMN chat.user_ott_providers.actor_id IS '해당 MEMBER의 채팅 이용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_ott_providers.user_id IS '설정 회원 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_ott_providers.ott_provider_id IS '이용 OTT; catalog.ott_providers의 공통UUID 논리참조(다른DB 물리FK 없음) / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_ott_providers.is_active IS '추천 필터에 적용할 선택 상태 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.user_ott_providers.updated_at IS '선택 변경 시각 / 일반 ERD v0.0.18 계승';

-- 유효 시청처 클릭의 최초·최근 요약
CREATE TABLE chat.watch_click_summaries (
    actor_id UUID NOT NULL,
    content_id UUID NOT NULL,
    first_clicked_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    last_clicked_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    last_ott_provider_id UUID NOT NULL,
    PRIMARY KEY (actor_id,content_id),
    CHECK (last_clicked_at >= first_clicked_at)
);
COMMENT ON COLUMN chat.watch_click_summaries.actor_id IS '회원/비회원 로컬 이용 주체 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.watch_click_summaries.content_id IS '작품 내부 ID / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.watch_click_summaries.first_clicked_at IS '첫 유효 클릭 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.watch_click_summaries.last_clicked_at IS '가장 최근 새 클릭 / 일반 ERD v0.0.18 계승';
COMMENT ON COLUMN chat.watch_click_summaries.last_ott_provider_id IS '최근 검증된 시청처 ID; catalog.ott_providers의 공통UUID 논리참조(다른DB 물리FK 없음) / 일반 ERD v0.0.18 계승';
CREATE TABLE chat.recommendation_watch_clicks (
    actor_id UUID NOT NULL,
    content_id UUID NOT NULL,
    first_clicked_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    PRIMARY KEY (actor_id, content_id)
);

ALTER TABLE chat.chat_requests ADD FOREIGN KEY (conversation_id, actor_id, persona_id) REFERENCES chat.conversations(conversation_id, actor_id, persona_id) ON DELETE CASCADE;
ALTER TABLE chat.chat_requests ADD FOREIGN KEY (user_message_id, conversation_id) REFERENCES chat.messages(message_id, conversation_id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE chat.chat_requests ADD FOREIGN KEY (assistant_message_id, conversation_id) REFERENCES chat.messages(message_id, conversation_id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE chat.chat_requests ADD FOREIGN KEY (actor_id, usage_date, usage_kind) REFERENCES chat.daily_message_usage(actor_id, usage_date, usage_kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE chat.conversations ADD FOREIGN KEY (persona_id) REFERENCES chat.personas(persona_id) ON DELETE CASCADE;
ALTER TABLE chat.conversations ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
ALTER TABLE chat.daily_message_usage ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
ALTER TABLE chat.idempotency_keys ADD FOREIGN KEY (scope_persona_id) REFERENCES chat.personas(persona_id) ON DELETE SET NULL;
ALTER TABLE chat.idempotency_keys ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
ALTER TABLE chat.ignored_contents ADD FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE;
ALTER TABLE chat.messages ADD FOREIGN KEY (conversation_id) REFERENCES chat.conversations(conversation_id) ON DELETE CASCADE;
ALTER TABLE chat.personas ADD FOREIGN KEY (owner_actor_id,owner_user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE;
ALTER TABLE chat.recommendation_items ADD FOREIGN KEY (run_id) REFERENCES chat.recommendation_runs(run_id) ON DELETE CASCADE;
ALTER TABLE chat.recommendation_runs ADD FOREIGN KEY (persona_id) REFERENCES chat.personas(persona_id) ON DELETE CASCADE;
ALTER TABLE chat.recommendation_runs ADD FOREIGN KEY (conversation_id, actor_id, persona_id) REFERENCES chat.conversations(conversation_id, actor_id, persona_id) ON DELETE CASCADE;
ALTER TABLE chat.recommendation_runs ADD FOREIGN KEY (chat_request_id, conversation_id, actor_id, persona_id) REFERENCES chat.chat_requests(chat_request_id, conversation_id, actor_id, persona_id) ON DELETE CASCADE;
ALTER TABLE chat.recommendation_runs ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
ALTER TABLE chat.user_content_states ADD FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE;
ALTER TABLE chat.user_ott_providers ADD FOREIGN KEY (actor_id,user_id) REFERENCES chat.participants(actor_id,user_id) ON DELETE CASCADE;
ALTER TABLE chat.watch_click_summaries ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
CREATE UNIQUE INDEX app_chat_requests_idx_1 ON chat.chat_requests (conversation_id) WHERE status='PROCESSING';
CREATE INDEX app_chat_requests_idx_2 ON chat.chat_requests (actor_id, created_at DESC);
CREATE INDEX app_chat_requests_idx_3 ON chat.chat_requests (conversation_id);
CREATE INDEX app_conversations_idx_1 ON chat.conversations (persona_id);
CREATE INDEX app_conversations_idx_2 ON chat.conversations (actor_id, updated_at DESC);
CREATE INDEX app_idempotency_keys_idx_1 ON chat.idempotency_keys (expires_at);
CREATE INDEX app_idempotency_keys_idx_2 ON chat.idempotency_keys (scope_persona_id);
CREATE INDEX app_ignored_contents_idx_1 ON chat.ignored_contents (expires_at);
CREATE INDEX participants_expiry_idx ON chat.participants(expires_at);
CREATE INDEX app_recommendation_items_idx_1 ON chat.recommendation_items (content_id);
CREATE INDEX app_recommendation_runs_idx_1 ON chat.recommendation_runs (actor_id, persona_id, created_at DESC);
CREATE INDEX app_recommendation_runs_idx_2 ON chat.recommendation_runs (conversation_id);
CREATE INDEX content_states_actor_idx ON chat.user_content_states(actor_id);
CREATE INDEX app_user_ott_providers_idx_1 ON chat.user_ott_providers (ott_provider_id);
CREATE FUNCTION chat.touch_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := CURRENT_TIMESTAMP; RETURN NEW; END;
$$;
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.conversations FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.daily_message_usage FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.participants FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.personas FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.user_content_states FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
CREATE TRIGGER touch_updated_at BEFORE UPDATE ON chat.user_ott_providers FOR EACH ROW EXECUTE FUNCTION chat.touch_updated_at();
ALTER TABLE chat.recommendation_watch_clicks ADD FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE;
CREATE INDEX recommendation_watch_clicks_page_idx ON chat.recommendation_watch_clicks (actor_id, first_clicked_at DESC, content_id ASC);

COMMIT;
-- 이 파일은 구조만 생성. 실제 검색/활성화/최종화 함수와 권한은 Phase3에서 별도 구현/검증.
