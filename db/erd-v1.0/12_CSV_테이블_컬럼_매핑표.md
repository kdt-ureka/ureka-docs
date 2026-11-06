# 최종 CSV → v0.0.20 테이블·컬럼 매핑표

표기: `직접`은 단일 컬럼 매핑, `정규화`는 행/관계로 분해, `파생`은 중복 저장하지 않음, `운영`은 적재 관측/검증 메타데이터, `제외`는 현재 제품 DB에 영속하지 않음이다.

## 영화 CSV 52컬럼

| CSV 컬럼 | 대상 | 방식/비고 |
|---|---|---|
| movie_id | `content_external_ids.external_id` (`source=tmdb`, `media_type=movie`) | 직접 |
| overview | `contents.overview` | 직접 |
| situations | `rag.content_search_documents.situations` | 직접 배열; 검색 문서 속성 |
| tags | `rag.content_search_documents.tags` | 직접 배열 |
| keywords | `rag.content_search_documents.keywords` | 객체의 `name` 정규 투영; 원천 ID가 필요하면 별도 keyword 기준표 확장 |
| tagline | `contents.tagline` | 직접 |
| embedding_text | `rag.content_search_documents.embedding_text` | 직접 |
| title | `contents.title` | 직접 |
| original_title | `contents.original_title` | 직접 |
| collection_name | `collections.name` | `collection_id`와 정규화 |
| content_group | `contents.content_group` | 직접 |
| genres | `genres`, `content_genres` | 정규화 |
| runtime | `movie_details.runtime_minutes` | 0/공백은 NULL |
| release_date | `contents.initial_release_date` | 직접 |
| release_date_kr | `movie_details.release_date_kr` | 직접 |
| certification_kr | `movie_details.certification_kr_raw/normalized` | 원문+허용값 정규화 |
| original_language | `contents.original_language` | 직접 |
| origin_country | `countries`, `content_countries` | 정규화 |
| collection_id | `collections.collection_id`, `movie_details.collection_id` | 정규화 |
| watch_kr_flatrate | `ott_providers`, `content_ott_availability` | 제공처별 행으로 분해 |
| on_watcha/on_netflix/on_disney_plus/on_tving/on_wavve | `content_ott_availability.is_available` | 파생/교차검증, 별도 boolean 컬럼 없음 |
| major_cast_ids | `people.person_id`, `content_credits.person_id` | 배열 인덱스 정렬 후 정규화 |
| major_cast_names | `people.name` | 정규화 |
| major_cast_original_names | `people.original_name` | 정규화 |
| director_ids | `people.person_id`, `content_credits(role=director)` | 정규화 |
| director_names | `people.name` | 정규화 |
| director_original_names | `people.original_name` | 정규화 |
| fetched_at_utc | `contents.fetched_at_utc` 및 ingest run | 직접/운영 |
| status | `contents.status` | 직접 |
| vote_average | `contents.vote_average` | 직접 |
| vote_count | `contents.vote_count` | 직접 |
| popularity | `contents.popularity` | 직접 |
| reviews | 현재 코어 ERD 제외 | 검색/추천에 미사용; 필요 시 `content_reviews` 별도 설계, JSONB 복제 금지 |
| alternative_titles | `content_alternative_titles` | 항목별 정규화 |
| poster_path | `contents.poster_path` | 직접 |
| videos | `content_videos` | 객체별 행 정규화 |
| major_cast_characters | `content_credits.character_name` | 배열 인덱스 정렬 |
| major_cast_orders | `content_credits.billing_order` | 배열 인덱스 정렬 |
| major_cast_profile_paths | `people.profile_path` | 인물 단위 정규화 |
| major_cast_profile_urls | 미저장 | `profile_path`+이미지 정책으로 파생 |
| major_cast_count | 적재 검증 지표 | 운영 |
| major_cast_matched_count | 적재 검증 지표 | 운영 |
| major_cast_with_profile_count | 적재 검증 지표 | 운영 |
| url_netflix/url_tving/url_watcha/url_wavve/url_disney_plus | `content_ott_availability.external_url` | provider code별 행에 매핑 |

## TV CSV 66컬럼

| CSV 컬럼 | 대상 | 방식/비고 |
|---|---|---|
| content_id | 외부 staging 식별자 | `tv:{tv_id}` 검증용; 내부 `contents.content_id` UUID와 혼용 금지 |
| media_type | `contents.media_type` | `tv` 검증 |
| tv_id | `content_external_ids.external_id` (`source=tmdb`, `media_type=tv`) | 직접 |
| name | `contents.title` | 직접 |
| original_name | `contents.original_title` | 직접 |
| original_language | `contents.original_language` | 직접 |
| overview | `contents.overview` | 직접 |
| first_air_date | `contents.initial_release_date` | 직접 |
| origin_country | `countries`, `content_countries` | 정규화 |
| genre_ids | `content_genres.genre_id` | 관계 적재; `genres`와 교차검증 |
| popularity/vote_average/vote_count | `contents` 동명 컬럼 | 직접 |
| poster_path/backdrop_path/adult | `contents.poster_path/backdrop_path/is_adult` | 직접 |
| matched_platforms | `content_ott_availability` | 파생/교차검증 |
| on_netflix/on_watcha/on_disney_plus/on_tving/on_wavve | `content_ott_availability.is_available` | 파생 |
| watch_kr_flatrate | `ott_providers`, `content_ott_availability` | 제공처별 행 정규화 |
| fetched_at_utc | `contents.fetched_at_utc` 및 ingest run | 직접/운영 |
| genres | `genres.name` 검증 | `genre_ids`와 함께 기준정보 upsert |
| keywords | `rag.content_search_documents.keywords` | 직접 배열 |
| tagline | `contents.tagline` | 직접 |
| tv_type | `tv_series_details.tv_type` | 직접 |
| status | `contents.status` | 직접 |
| number_of_seasons/number_of_episodes | `tv_series_details` 동명 컬럼 | 직접; 정수성 검증 |
| major_cast_names | `people.name` | 배열 정규화 |
| creator_crew_names | `people.name`, `content_credits(role=creator)` | ID 부재로 확정 person 결합 금지; 별도 ID 보강 또는 격리 필요 |
| enriched_at_utc/gemini_processed_at_utc/extra_fetched_at_utc | ingest run/운영 메타데이터 | 운영 |
| situations/tags | `rag.content_search_documents` 동명 배열 | 직접 |
| gemini_status/extra_status/extra_error | ingest run 상태·실패 기록 | 운영, catalog 컬럼 아님 |
| video_key/name/type/site/official/language/published_at/url | `content_videos` | 한 묶음을 한 행으로 정규화 |
| certification_raw/certification_country/certification | `tv_series_details.certification_raw/country/normalized` | 직접+정규화 |
| major_cast_ids | `people.person_id`, `content_credits.person_id` | 배열 정규화 |
| major_cast_original_names | `people.original_name` | 정규화 |
| major_cast_characters | `content_credits.character_name` | 정규화 |
| major_cast_orders | `content_credits.billing_order` | 정규화 |
| major_cast_profile_paths | `people.profile_path` | 정규화 |
| major_cast_profile_urls | 미저장 | 파생 |
| major_cast_count/matched_count/with_profile_count | 적재 검증 지표 | 운영 |
| url_netflix/url_tving/url_watcha/url_wavve/url_disney_plus | `content_ott_availability.external_url` | provider code별 행에 매핑 |

## 배열 결합 검증

- 영화 cast 6개 배열과 TV cast 6개 배열은 행별 길이가 같아야 한다. profile path만 NULL 원소를 허용한다.
- `major_cast_count`는 ID 배열 길이, `matched_count`는 관계 생성 성공 수, `with_profile_count`는 비NULL profile 수와 대조한다.
- 서로 다른 배열 길이, 중복 cast order, ID 없는 creator는 정상 적재로 가장하지 않고 quarantine 사유를 남긴다.

