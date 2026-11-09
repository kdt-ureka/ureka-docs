# chat 중심 AI 호출 및 recommend 검색 계약

2026-11-08 박준우(AI) 결정. 이 문서는 기존 recommend의 해석·답변·페르소나 생성 책임과 질문당 추가 재시도 1회/전체 10초 기준을 대체한다. 코드·실제 연동 완료를 뜻하지 않는다.

## 1. 책임과 실행 순서

- chat: 인증·한도·접수·멱등·불변 입력 사본·소유권·삭제 장벽·대화/결과 저장, 해석AI·답변AI·페르소나 생성AI 호출, 전체 기한·재시도 예산 관리.
- recommend: 검색용 질의 임베딩, 전용 역할로 `rag.search_contents_v1` 호출, 후보 재정렬·0~3편 선정·검색 근거와 실행 버전 반환. 일반 대화 분류·최종 답변·사용자용 추천 이유·페르소나 생성은 담당하지 않는다. 사용자 기록 DB를 소유하지 않는다.
- content: 공용 작품 데이터·검색 저장소 소유, 후보 확정 후 상세·현재 제공처·평점 projection 제공. chat이 content_db를 직접 읽거나 JOIN하지 않는다.

일반 채팅: chat 접수 → 해석AI(CHAT) → chat의 답변AI → 검증·저장 → SSE 완료.
RAG 채팅: chat 접수 → 해석AI(RAG) → recommend(임베딩·DB 검색·재정렬) → chat의 작품 상세 조회 → chat의 답변AI → 검증·저장 → SSE 완료.
시스템 장르 추천 API는 추천 의도가 명시되어 있으므로 해석AI 분기를 생략하고 검색·답변 생성 경로를 실행한다. 커스텀 페르소나 생성은 chat이 외부 AI를 직접 호출한다. 시스템 자유 채팅의 기존 Should 우선순위는 변경하지 않는다.

## 2. AI 경계와 검증

해석AI는 일반 대화/검색 의도, 검색용 질의, 구조화 조건을 반환한다. 외부 AI 출력은 신뢰하지 않으며 chat이 JSON schema·카탈로그 ID·조건 범위를 검증한다. 사용자 명시 입력과 finalOverrides가 추출 조건보다 우선하고, 누락 조건 유지·빈 배열 해제·직전 추천 제외 규칙을 유지한다. 모호한 입력은 확인 질문으로 응답할 수 있으나 해석 장애를 일반 대화나 검색 0건으로 위장하지 않는다.

recommend가 반환하는 근거는 검색·선정 설명 자료이며 사용자에게 표시할 완성 답변이 아니다. chat은 실제 조회된 작품 ID만 답변AI에 제공한다. 답변AI는 해당 ID의 추천 이유와 최종 답변을 생성한다. 반환 ID의 집합·중복·최대3편·필수 문구/형식을 검증하고 검색 결과 밖의 작품을 새 카드로 추가하지 않는다. 답변AI가 임의로 생성한 작품 상세·링크를 사용하지 않는다.

정상 후보 0건은 오류가 아니며 chat이 조건 변경 안내를 생성한다. 해석·검색·답변 생성 실패와 전체 기한 초과는 실패로 기록하고 접수 후 차감은 유지한다. 유효 후보·조건·시간이 확보된 명시적 안전 대체 결과만 대체 추천으로 허용한다.

## 3. 내부 API 변경

`INT-REC-001 POST /internal/v1/recommendations`는 검색 전용 계약으로 바뀐다. 구 계약의 `responseType`, `replyText`, `recommendations: null`, 사용자용 `reason`을 반환하지 않는다. 일반 대화에서는 이 API를 호출하지 않는다. 서비스 동시 전환 또는 명시적 계약 버전 검증 없이 구 응답을 새 응답으로 간주하지 않는다.

배포된 적 없는 계약이므로 URL은 `/internal/v1/recommendations`의 v1을 유지한다. 요청·응답 형식의 구분은 `contractVersion`으로 하며, 이번 검색 전용 계약의 값은 `recommend-search-v2`다.

요청 예시:
```json
{"contractVersion":"recommend-search-v2","requestId":"trace-id","deadlineAt":"2026-11-08T18:00:15+09:00","query":"검색용 질의","preferences":{},"conditions":{},"excludedContentIds":[],"targetCount":3}
```
응답 예시:
```json
{"contractVersion":"recommend-search-v2","candidates":[{"contentId":"uuid","evidence":["검색 조건과 후보의 일치 근거"]}],"metadata":{"resultCount":1,"mappingVersion":"version","policyVersion":"version","embeddingProfile":{}}}
```

- query는 chat이 확정한 비어 있지 않은 검색용 질의다. preferences/conditions는 기존 선택지와 조건 의미를 유지한다. recommend가 분류 그룹·공개일·OTT를 DB 함수 입력으로 매핑하고 검증한다. DB 함수의 `rag-search-v1`과 HTTP 계약 버전은 별개다.
- candidates는 중복 없는 contentId와 근거이며 최대 targetCount(3)개다. 정상 0건은 빈 배열이고 metadata도 반드시 반환한다. 존재하지 않는 ID는 상세 조회에서 제외하고 shortage를 표시한다.
- 원문 전체 대화·페르소나 지침·계정 ID·JWT는 검색에 불필요하므로 새 요청에 보내지 않는다. requestId는 X-Request-Id와 같고, X-Internal-Token은 기존 제거 조건 충족 전까지 검사한다.
- deadlineAt은 chat의 남은 전체 기한이다. 수신자는 이미 지난 기한을 거절하고 외부 호출·DB timeout에 남은 시간을 적용한다. 성공 응답도 chat에서 전체 기한과 삭제 장벽을 다시 확인한다.
- `INT-REC-002 /internal/v1/persona-profiles`는 새 구조에서 호출하지 않는 구 계약으로 남긴다. 신규 페르소나 생성은 외부 공개 POST /api/chat/v1/personas를 유지하며 chat 내부 AI 어댑터에서 처리한다.

## 4. 전체 15초 및 시도 횟수

전체 기한은 chat의 요청 접수 후 처리 시작을 기준으로 15초이며 해석·임베딩·검색·상세 조회·답변 생성·재시도·최종 저장을 포함한다. accepted 도착으로 완료를 판단하지 않는다. 서버 결과는 기한 내 저장하고 commit 후 result/done을 보낸다. 네트워크와 브라우저 표시 완료 시간은 서버 기한 보장에 포함하지 않고 별도 측정한다. p95 5초는 장기 측정 목표이며 이번 기능 구현의 성능 합격 조건은 아니다.

각 외부 AI/임베딩 호출은 성공하면 즉시 종료한다. 실패한 호출만 기본 최대 3회 시도(최초 1회+재시도 최대2회)하며 설정상 절대 상한은 최대4회(최초 포함)다. 네 번째 시도는 maxAttempts를 명시적으로 4로 설정한 경우에만 허용한다. 성공해도 3회 호출하는 정책이 아니며 파이프라인의 단계 수를 세는 숫자도 아니다.

각 서비스는 자신이 호출한 외부 AI만 재시도한다. SDK 자동 재시도도 시도 횟수에 포함하며 이중 재시도를 금지한다. chat이 recommend HTTP 요청 전체를 재시도하거나 이미 성공한 단계를 다시 실행하지 않는다. DB 검색·일반 내부 HTTP에 AI의 3/4회 규칙을 자동 적용하지 않는다. 일시 오류와 출력 형식 오류를 구분하고 인증·설정·규칙 위반은 무조건 재시도하지 않는다. 남은 전체 기한이 없으면 횟수가 남아도 새 시도를 시작하지 않는다.

## 5. 비밀값·버전·저장·검증 범위

chat에는 해석·답변·페르소나 생성 제공자 자격을, recommend에는 임베딩 등 자신이 호출하는 제공자 자격을 주입한다. 실제 키를 Git이나 로그에 저장하지 않는다. 모델·프롬프트는 단계별로 설정하고 버전을 기록한다. 기존 기술선정의 모델명은 기준이며 이 문서만으로 새 제공자나 모델 구매·운영 키 설정을 완료한 것으로 표시하지 않는다.

불변 input_snapshot과 실행 결과 메타데이터를 구분한다. 해석 결과·확정 검색 조건·검색 매핑/정책·단계별 모델/프롬프트·시도 횟수를 해당 단계의 실행 결과로 기록하고 최초 입력 snapshot을 사후에 덮어쓰지 않는다. 기존 JSONB에 저장할 수 있으며 이 책임 변경만으로 DDL을 바꾸지 않는다. 일반 로그에 원문·벡터·토큰·개인 데이터를 복제하지 않는다.

외부 응답 data/meta, 추천 카드 {content,reason,watchProviders,externalRating}, SSE accepted/delta/result/done/error, 멱등 재사용·접수시 차감·분리 한도·저장 후 done·삭제 장벽은 유지한다.

이번 작업 저장소는 docs와 chat이다. recommend는 새 계약의 후속 구현 대상이며 수정하지 않는다. chat의 계약 테스트는 새 계약의 모의 recommend를 사용하고 실제 recommend 연동 완료로 표시하지 않는다.
