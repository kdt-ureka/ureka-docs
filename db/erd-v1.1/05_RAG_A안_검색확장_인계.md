# RAG A안 검색 확장 인계 (구현 전 계약)

2026-11-16 박준우(AI) 결정. [오케스트레이션](../../architecture/02-chat-AI-오케스트레이션.md)과 함께 읽는다. 현재 `rag.search_contents_v1`이 아래 기능을 구현했다는 뜻이 아니다. 소유/구현은 content 담당이지만 범위 수락·일정·함수명은 아직 미확정이며 이번 작업에서는 content 코드를 수정하지 않는다. 이 인계서는 확인 요청이며 일방적으로 content 업무를 확정하지 않는다. 미확정 상태에서도 docs 계약·chat 모의 연동 준비는 진행한다.

> **2026-11-19 content 수락 (이슈 #88)**: content 담당(MJ)이 아래 "선행 작업" 전체를 수락했다. 요청자는 곽민준(`Joonkwakk`)이다. 함수·계약 이름과 입출력은 [검색 함수 v2 인터페이스 정의서](17_검색함수_v2_인터페이스_정의서.md)에 적었고, PR #89의 리뷰에서 확정했다 (2026-11-20). 이 수락은 구현·검증 완료를 뜻하지 않는다. 구현 일정은 아직 미확정이다. 정규화 정의는 2026-11-20에 확정했다 (정의서 4절, 7.1절). 위 문단의 "범위 수락 미확정"은 이 수락 이전의 이력이다.

## 선행 작업

- 검색 전 필터: movie/tv·series/variety, 장르 포함(any/all)/제외, runtime 최소/최대, 국가·원어·공개 연도, 인물, 등급 상한·kids-safe, 시즌/회차 수, is_adult, OTT, 제외 UUID.
- runtime 결측은 시간조건 있을 때 제외. series/variety 명시 요청은 runtime을 해제하고 안내한 뒤 나머지 조건을 그대로 적용한다. 특정 회차/시즌 자체 추천은 지원하지 않음.
- 분류·장르 ID는 매핑 버전 스냅샷과 대조한다. 미지원 필터를 무시하거나 상위100을 가져온 뒤 후처리로 전체 검색과 동일하다고 주장하지 않는다.
- 관련도 검색100과 유명작 별도검색을 같은 snapshot/deadline에서 지원한다. DB 한 번 호출 내부에서 두 후보집합을 구성할 수 있으며 recommend가 원본 표를 직접 조회하지 않는다.
- 후보마다 UUID·media type·제목·줄거리·tags/situations·장르·공개연도·runtime·등급·OTT·인물·시즌/회차·collection·원어·투표수·score·필터검증 근거를 반환한다. content_key를 반환해도 HTTP contentId는 내부 UUID다.
- metadata에 실제 지원 filter capabilities, profile, mapping/policyVersion, resultCount를 반환하고 모르는 버전은 거절한다. 정상0건과 미지원·구성오류·DB실패를 구분한다.

## 확장 adapter 경계

recommend-rag-v1은 향후 확장함수(가칭 `rag.search_contents_v2(vector,jsonb)` / `rag-search-v2`)를 위한 어댑터를 격리한다. 기존 v1을 새 의미로 덮지 않는다. v2의 실제 DDL·권한·최종 JSON schema·normalization 모수는 content 담당 리뷰/구현을 거쳐 확정한다. 검증된 capabilities/후보 증거가 없는 backend는 real rag readiness를 완료로 표시하지 않는다. v1 호출이 성공했다는 이유로 v2 준비 완료가 아니다.

새 정책 이름은 `rag-rerank-v2`이며 기존 `rag-rerank-v1`을 조용히 변경하지 않는다. 매핑 `genre-map-v1`과 알고리즘 버전은 독립이다. 영화·TV별 정규화 모집단/경계·결측·동점·대표 벡터/문서 해시를 기존 평가 코드와 대조하여 고정한 뒤 API 평가한다. doc-v1/title_text canonical 입력이 다르면 ingest 데이터 이행이 별도 선행된다.

## 검증과 완료 표시

content 담당자는 미지원조건 거절·검색전 조건 적용·별도 유명작 후보·후보100 경계·순위/동점·결측·동일 snapshot·권한·기한·정상0건 테스트와 지원 버전/DDL을 제공한다. recommend 담당자는 동일 fixture로 adapter 검증, chat 담당자는 실제 카드 상세 결합·저장·SSE 경계를 검증한다.

content 구현 전에는 모의 adapter/계약 테스트만 가능하다. 실제 검색·품질평가·전환은 완료 처리하지 않는다. 제목·별칭/유사작 참조검색은 후속이다. API가 미지원 제목 요청을 정상0건으로 바꾸지 않게 한다.
