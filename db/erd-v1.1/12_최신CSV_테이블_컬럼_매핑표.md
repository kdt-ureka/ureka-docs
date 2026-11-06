# 최신 staging CSV → v0.0.21 테이블 매핑

## 01 공통 staging 57컬럼

| CSV 컬럼군 | 대상 | 방식 |
|---|---|---|
| content_id | `catalog.contents.content_id` | 내부 UUID |
| content_key/source/external_id/media_type | `catalog.content_external_ids`, `contents.media_type` | 원천 식별자 정규화 |
| title/original_title/overview/tagline/content_group | `catalog.contents` | 직접 |
| initial_release_date/original_language/status | `catalog.contents` | 직접 |
| vote_average/vote_count/popularity | `catalog.contents` | 직접 |
| poster_path/backdrop_path/is_adult | `catalog.contents` | 직접 |
| fetched_at_utc | `catalog.contents.fetched_at_utc` | 직접 |
| situations/tags/keywords | `rag.content_search_documents` | 배열 저장; 임베딩 실행 때 동적 조합 |
| genres/genre_ids | `catalog.genres`, `catalog.content_genres` | 정규화 |
| origin_country | `catalog.countries`, `catalog.content_countries` | 정규화 |
| watch_kr_flatrate/on_*/matched_platforms | `catalog.content_ott_availability` | 제공처별 상태로 정규화/파생 |
| major_cast_ids/names/original_names/profile_paths | `catalog.people`, `catalog.content_credits` | 배열 인덱스 결합 |
| major_cast_characters/orders | `catalog.content_credits.character_name/billing_order` | 배열 인덱스 결합 |
| major_cast_profile_urls | 미저장 | `profile_path`와 이미지 정책으로 파생 |
| major_cast_count/matched_count/with_profile_count | 적재 검증 통계 | catalog 미저장 |
| url_netflix/url_tving/url_watcha/url_wavve/url_disney_plus | `content_ott_availability.external_url` | provider별 행 매핑 |
| source_content_id | staging 추적 메타데이터 | 운영 적재 로그 |
| video_key/video_name/video_type/video_site | `catalog.contents` 동명 컬럼 | 대표 영상 직접 매핑 |
| video_official/video_language/video_published_at/video_url | `catalog.contents` 동명 컬럼 | 대표 영상 직접 매핑 |

`embedding_text` 컬럼은 최신 CSV에 없으며 DB에도 저장하지 않는다.

## 02 영화 상세 staging 14컬럼

| CSV 컬럼 | 대상 |
|---|---|
| content_id/content_key/media_type | 공통 작품 결합·유형 검증 |
| runtime_minutes/release_date_kr | `catalog.movie_details` |
| certification_kr_raw/certification_kr_normalized | `catalog.movie_details` |
| collection_id/collection_name | `catalog.collections`, `movie_details.collection_id` |
| director_ids/names/original_names | `catalog.people`, `content_credits(role=director)` |
| alternative_titles | `catalog.content_alternative_titles` |
| reviews | 현재 코어 ERD 제외; 필요 시 별도 정규화 설계 |

영상 관련 컬럼은 없다.

## 03 TV 상세 staging 16컬럼

| CSV 컬럼 | 대상 |
|---|---|
| content_id/content_key/media_type | 공통 작품 결합·유형 검증 |
| tv_type/number_of_seasons/number_of_episodes | `catalog.tv_series_details` |
| certification_country/raw/normalized | `catalog.tv_series_details` |
| creator_crew_names | ID 보강 후 `catalog.people`, `content_credits(role=creator)` |
| enriched_at_utc/gemini_status/gemini_processed_at_utc | ingest/운영 메타데이터 |
| extra_status/extra_error/extra_fetched_at_utc | ingest/운영 메타데이터 |

영상 관련 컬럼은 없다.

