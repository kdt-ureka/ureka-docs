-- 오늘한편 통합 ERD v1.0 → v1.1 증분 migration 초안 (2026-11-06)
-- AI팀 v0.0.21의 변경(대표 영상 contents.video_* 8개, 합성 임베딩 문자열 미저장)을 v1.0에 반영한다.
-- content_db에서 실행한다. auth_db 변경(닉네임 규칙)은 15_v1.0_to_v1.1_migration_auth.sql.
-- 운영 적용 전 백업, 잠금, 의존 객체, 백필 결과, rollback을 격리 DB에서 검증한다.
BEGIN;

ALTER TABLE catalog.contents
  ADD COLUMN video_key TEXT,
  ADD COLUMN video_name TEXT,
  ADD COLUMN video_type TEXT,
  ADD COLUMN video_site TEXT,
  ADD COLUMN video_official BOOLEAN,
  ADD COLUMN video_language TEXT,
  ADD COLUMN video_published_at TIMESTAMPTZ,
  ADD COLUMN video_url TEXT,
  ADD CONSTRAINT contents_video_key_nonblank CHECK (video_key IS NULL OR char_length(btrim(video_key)) > 0),
  ADD CONSTRAINT contents_video_name_nonblank CHECK (video_name IS NULL OR char_length(btrim(video_name)) > 0),
  ADD CONSTRAINT contents_video_type_allowed CHECK (video_type IS NULL OR video_type IN ('Trailer','Teaser','Clip')),
  ADD CONSTRAINT contents_video_site_nonblank CHECK (video_site IS NULL OR char_length(btrim(video_site)) > 0),
  ADD CONSTRAINT contents_video_language_format CHECK (video_language IS NULL OR video_language ~ '^[a-z]{2}$'),
  ADD CONSTRAINT contents_video_url_https CHECK (video_url IS NULL OR video_url ~ '^https://[^[:space:]]+$'),
  ADD CONSTRAINT contents_video_all_or_none CHECK (
    (video_key IS NULL AND video_name IS NULL AND video_type IS NULL AND video_site IS NULL
      AND video_official IS NULL AND video_language IS NULL AND video_published_at IS NULL AND video_url IS NULL)
    OR
    (video_key IS NOT NULL AND video_name IS NOT NULL AND video_type IS NOT NULL AND video_site IS NOT NULL
      AND video_official IS NOT NULL AND video_language IS NOT NULL AND video_published_at IS NOT NULL AND video_url IS NOT NULL)
  );

-- 백필은 최신 공통 staging 또는 기존 content_videos에서 수행한다.
-- 기존 content_videos 사용 시 우선순위: Trailer(1) → Teaser(2) → Clip(3).
-- 같은 유형의 동점 규칙은 파이프라인의 결정적 규칙을 사용하고 결과를 별도 검증한다.

ALTER TABLE rag.content_search_documents
  DROP COLUMN IF EXISTS embedding_text,
  DROP COLUMN IF EXISTS document_input;

-- 다음 DROP은 API·배치·뷰·함수 참조 0건과 백필/rollback 검증 후에만 실행한다.
DROP TABLE IF EXISTS catalog.content_videos;

COMMIT;


