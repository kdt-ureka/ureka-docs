-- 설계용 migration 초안. 운영 적용 전 백업·잠금·데이터 프로파일·롤백 검증 필수.
BEGIN;

ALTER TABLE catalog.contents
  ADD COLUMN backdrop_path TEXT,
  ADD COLUMN is_adult BOOLEAN NOT NULL DEFAULT false,
  ADD CONSTRAINT contents_backdrop_path_nonblank CHECK (backdrop_path IS NULL OR char_length(btrim(backdrop_path)) > 0);

ALTER TABLE catalog.tv_series_details
  ADD COLUMN certification_country TEXT,
  ADD COLUMN certification_raw TEXT,
  ADD COLUMN certification_normalized TEXT,
  ADD CONSTRAINT tv_cert_country_format CHECK (certification_country IS NULL OR certification_country ~ '^[A-Z]{2}$'),
  ADD CONSTRAINT tv_cert_raw_nonblank CHECK (certification_raw IS NULL OR char_length(btrim(certification_raw)) > 0),
  ADD CONSTRAINT tv_cert_normalized_allowed CHECK (certification_normalized IS NULL OR certification_normalized IN ('ALL','12','15','19'));

ALTER TABLE catalog.people
  ADD COLUMN profile_path TEXT,
  ADD CONSTRAINT people_profile_path_nonblank CHECK (profile_path IS NULL OR char_length(btrim(profile_path)) > 0);

ALTER TABLE catalog.content_credits
  ADD COLUMN character_name TEXT,
  ADD COLUMN is_major_cast BOOLEAN NOT NULL DEFAULT false,
  ADD CONSTRAINT credits_character_nonblank CHECK (character_name IS NULL OR char_length(btrim(character_name)) > 0),
  ADD CONSTRAINT credits_character_cast_only CHECK (role = 'cast' OR character_name IS NULL),
  ADD CONSTRAINT credits_major_cast_only CHECK (role = 'cast' OR NOT is_major_cast);

CREATE TABLE catalog.content_videos (
  content_video_id UUID PRIMARY KEY,
  content_id UUID NOT NULL REFERENCES catalog.contents(content_id) ON DELETE CASCADE,
  source TEXT NOT NULL DEFAULT 'tmdb',
  external_video_id TEXT,
  site TEXT NOT NULL,
  video_key TEXT NOT NULL,
  name TEXT NOT NULL,
  video_type TEXT NOT NULL,
  language_code TEXT,
  country_code TEXT,
  size_pixels SMALLINT,
  is_official BOOLEAN NOT NULL DEFAULT false,
  published_at TIMESTAMPTZ,
  source_url TEXT,
  UNIQUE (content_id, site, video_key),
  CHECK (char_length(btrim(source)) > 0),
  CHECK (external_video_id IS NULL OR char_length(btrim(external_video_id)) > 0),
  CHECK (char_length(btrim(site)) > 0),
  CHECK (char_length(btrim(video_key)) > 0),
  CHECK (char_length(btrim(name)) > 0),
  CHECK (char_length(btrim(video_type)) > 0),
  CHECK (language_code IS NULL OR language_code ~ '^[a-z]{2}$'),
  CHECK (country_code IS NULL OR country_code ~ '^[A-Z]{2}$'),
  CHECK (size_pixels IS NULL OR size_pixels > 0),
  CHECK (source_url IS NULL OR source_url ~ '^https://[^[:space:]]+$')
);
CREATE INDEX catalog_content_videos_content_idx
  ON catalog.content_videos (content_id, video_type, is_official, published_at DESC);

-- 기존 external_url 데이터 정제 후 NOT VALID → VALIDATE 방식도 검토한다.
ALTER TABLE catalog.content_ott_availability
  ADD CONSTRAINT availability_external_url_https
  CHECK (external_url IS NULL OR external_url ~ '^https://[^[:space:]]+$') NOT VALID;

COMMIT;

