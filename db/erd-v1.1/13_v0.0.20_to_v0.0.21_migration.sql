-- ureka ERD v0.0.21 변경 SQL (v0.0.20 구조 DDL 기준, 설계 검증용)

-- [chat_db] 일일 한도: 채팅과 장르 추천 분리, 접수 시 즉시 차감
ALTER TABLE chat.chat_requests DROP CONSTRAINT chat_requests_actor_id_usage_date_fkey;
ALTER TABLE chat.daily_message_usage DROP CONSTRAINT daily_message_usage_pkey;
ALTER TABLE chat.daily_message_usage
    ADD COLUMN usage_kind TEXT DEFAULT 'CHAT' NOT NULL
        CHECK (usage_kind IN ('CHAT','GENRE_RECOMMENDATION')),
    DROP COLUMN reserved_count,
    ADD PRIMARY KEY (actor_id, usage_date, usage_kind),
    ADD CHECK (used_count <= daily_limit);
ALTER TABLE chat.chat_requests
    ADD COLUMN usage_kind TEXT DEFAULT 'CHAT' NOT NULL CHECK (usage_kind = 'CHAT'),
    DROP COLUMN quota_status,
    ADD FOREIGN KEY (actor_id, usage_date, usage_kind)
        REFERENCES chat.daily_message_usage(actor_id, usage_date, usage_kind)
        ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED;

-- [content_db] 인기 검색어 일별 집계
CREATE TABLE catalog.search_daily_counts (
    search_date DATE NOT NULL,
    query TEXT NOT NULL,
    search_count BIGINT DEFAULT 0 NOT NULL,
    PRIMARY KEY (search_date, query),
    CHECK (char_length(btrim(query)) BETWEEN 1 AND 100),
    CHECK (search_count >= 0)
);
CREATE INDEX catalog_search_daily_counts_idx_1 ON catalog.search_daily_counts (search_date, search_count DESC);

-- [ops_db] Alertmanager 수신은 NetworkPolicy로 보호하고 토큰을 저장하지 않는다
DROP TABLE ops.service_credentials;
