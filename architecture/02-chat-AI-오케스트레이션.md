# recommend 중심 추천 상담 A안

2026-11-16 박준우(AI) 결정. PDF 역할분담 v0.3의 A안을 채택한다. 2026-11-08의 chat 해석·답변 및 recommend 검색 전담 결정을 대체한다. 일반 대화 AI는 제거하지만 chat의 페르소나 생성 AI는 유지한다. 계약 확정은 구현·실제 검색·품질 평가·배포 완료를 뜻하지 않는다.

## 1. 책임과 실행 순서

- chat: JWT·actor 소유권·접수/차감·멱등·불변 입력 snapshot·전체 deadline·제외 목록·이전 해석 전달·최종 작품 상세 결합·저장·SSE·페르소나 생성 AI.
- recommend: 현재 문장 해석·조건 병합/검증·질의 임베딩·허용 DB 함수 검색·후보 재정렬(점수 계산 위치는 아래 주 참고)·15편 중 최대3편 선택·추천 이유·되묻기/부족 안내·코드 보충·안전 대체·실행 버전. 사용자 기록 DB는 소유하지 않는다.
- content: 작품·검색 DB 소유 및 상세/current provider projection. recommend는 허용 함수만 실행하며 원본 테이블 직접 SELECT/JOIN으로 우회하지 않는다. chat은 content_db에 직접 접근하지 않는다.
- 주 (2026-11-19, 이슈 #88, PR #89에서 박준우·나종원 동의): 확장 검색에서는 점수의 세 항(의미·인지도·취향)을 content의 검색 함수 v2 안에서 계산하고, recommend는 선호 장르·시대를 입력으로 넘긴 뒤 함수가 돌려준 순서를 사용한다. 상세는 [검색 함수 v2 인터페이스 정의서](../db/erd-v1.1/17_검색함수_v2_인터페이스_정의서.md) 2절에 있다. v2 함수는 아직 구현되지 않았다.
- recommend → content 읽기 전용 호출: recommend는 해석 입력용으로 화면 선택지 UUID(장르·상황·기분)를 이름으로 바꾸기 위해 content 공개 API `API-CONTENT-001`(GET `/api/content/v1/catalogs`, 인증 없음)을 호출한다. 사용자 정보·대화 내용은 보내지 않는다. 호출은 recommend 전용 마감 안에서만 하고 일반 HTTP 호출과 같이 자동 재시도하지 않으며, 실패하면 의존성 오류 503으로 처리한다. 응답은 recommend가 짧게 캐시할 수 있다. 이 호출은 선택지 이름 조회이며 검색 DB 접근이 아니다. 배포에서는 recommend → content 통신 허용과 recommend의 content 주소 설정이 필요하다.

2026-11-24 A안 결정. 자연어 추천 상담(CHAT)과 장르 추천(GENRE)은 회원 전용이며, 비회원 요청은 접수·한도 차감·recommend 호출 전에 403으로 거부한다. 프런트는 비회원의 추천 진입을 로그인 안내로 연결한다. 유료 호출 긴급 중단은 유지한다. 상세 오류는 [API 명세](../api/ureka_API명세서_v1.0.md#chat-유료-호출-보호)를 따른다.

추천 상담: chat 접수 → recommend 해석 → 검색 전 hard filter → 의미검색100·재정렬 → 관련도10+유명작5 → 생성·검증·필요시 보충 → chat 상세 결합·검증 → 저장 commit → result/done.
서비스 밖 요청: recommend OUT_OF_SCOPE → chat 고정 M3 → 저장/SSE. chat 자유 답변 AI는 호출하지 않는다. 입력창·메시지 API·대화 이력은 추천 상담용으로 유지한다. 시스템 장르 추천은 유지하고 GENRE 모드에서 해석을 생략한다.
API-CHAT-005에서 회원의 장르·OTT·시대·국가가 모두 비어 있으면 chat은 AI 호출 없이 기본 이름(유레카)과 설명·지침으로 CUSTOM을 저장한다. 하나라도 선택했다면 chat AI로 생성하며 실패 시 기본 정보로 대체하지 않는다. 두 경로 모두 회원당 1개와 멱등 처리를 유지한다. INT-REC-002는 구 계약이며 새 경로에서는 호출하지 않는다. 페르소나 지침을 recommend에 보내지 않고 자유 말투로 추천 사실을 바꾸지 않는다.

## 체류시간 기반 Agent (#121, 계약 초안)

탐색 7분 뒤의 새 서비스는 이번 방문 기록으로 **개입 여부와 추천 기준(인물·장르)**만 판단한다. 작품 선택·추천 이유 생성은 기존 recommend가 담당한다. chat은 회원·남은 채팅 횟수·유료 호출 긴급 중단을 확인하고 판단 요청을 새 서비스에 전달한다. 판단 실패 또는 Gemini 429에는 개입하지 않는다. 방문 기록 원본은 요청 처리 중에만 사용하며 Langfuse에는 원문을 남기지 않는다.

회원이 말풍선의 ‘같이 골라보기’를 누르면 chat의 **Agent 전용 API**가 내부 query로 기존 recommend `CHAT` 요청을 보낸다. `previousInterpretation`은 새 대화이므로 null, `targetCount`는 3이다. recommend 계약은 변경하지 않는다. 내부 query는 사용자 메시지·대화 제목·공개 이력 API에 노출하지 않으며, 새 대화에는 AI 추천 결과만 보인다. 첫 추천의 해석과 작품을 기존 추천 이력에 저장해 후속 요청의 조건을 복원하고 이전 추천 작품을 제외한다. 상세 흐름과 미결정 항목은 [체류시간 Agent 계약 초안](../api/체류시간_agent_계약_초안.md)에 둔다.

CN은 새 서비스 배포·통신·시크릿 주입 가능성을 확인했다. chat → 새 서비스 → content의 내부 통신과 Gemini 호출이 필요하다. 새 서비스의 공통 엔드포인트, 인증 헤더, 이미지·환경변수 계약은 배포 전에 확정한다. 12/14 prod 반영은 확정된 일정이 아니다.

## 2. 조건과 결과 검증

조건 우선순위는 **finalOverrides > 현재 문장의 명시 조건 > 이번 화면 선택값 > 이전 해석 조건**이다. 값의 출처를 구분해 전달한다. 선호 장르/시대는 가산점이며 hard filter가 아니다. 누락은 유지, 빈 배열은 해당 선택 해제, 명시 null은 공통 Validation에 따라 거절한다. 사용자 선택 장르 최소3 규칙은 유지하며 자연어 추출 장르에는 자동 적용하지 않는다.

해석 상태는 schemaVersion이 있는 JSON으로 chat 실행 결과에 저장하며 불변 input_snapshot을 덮지 않는다. 자기 actor/persona의 이전 상태만 사용하고 실패·OUT_OF_SCOPE가 성공 상태를 덮지 않는다. CLARIFY는 미완료 상태를 구분해 보존한다. 전체 대화 원문·JWT·계정ID·페르소나 지침은 recommend 요청에 넣지 않는다. 미지원 상태 버전은 400으로 거절하고 새 상담을 안내한다.

추천은 검증된 UUID만 0~3편 반환한다. chat은 상세를 조회해 같은 UUID와 이유를 결합하고 없는 작품은 제외·shortage로 처리한다. malformed 상세는 upstream 오류다. chat이 새 작품/이유를 AI로 만들지 않는다. 부분 상세 누락 후 AI로 보충하지 않는다.

## 3. INT-REC-001 직접 전환 계약

URL POST /internal/v1/recommendations는 유지한다. 새 contractVersion은 recommend-rag-v1이다. 새 배포는 recommend-search-v2와 병행하지 않는다. recommend의 rag-v1 모의 계약 시험을 먼저 완료한 뒤 chat 호출 전환과 해석·답변AI 제거를 같은 변경으로 적용한다. 버전 없이 응답을 추측하지 않는다. X-Request-Id와 requestId는 일치하며 X-Internal-Token은 기존 제거 조건 충족 전까지 검사한다.

요청·응답 필드의 타입·허용값·분기별 필수/null 규칙은 [공통 스키마](../api/recommend-rag-v1_공통스키마.md)를 따른다. 아래 deadlineAt은 예시이며 기본 예약시간을 뜻하지 않는다.

요청 예시:
```json
{"contractVersion":"recommend-rag-v1","requestId":"trace-id","deadlineAt":"2026-11-16T12:00:12+09:00","requestKind":"CHAT","query":"비 오는 날 잔잔한 영화","preferences":{"genreIds":[],"ottProviderIds":[],"eraIds":[]},"conditions":{},"finalOverrides":{},"previousInterpretation":null,"excludedContentIds":[],"targetCount":3}
```

| 필드 | 계약 |
|---|---|
| requestKind | CHAT 또는 GENRE. GENRE는 query=null이고 유효 genreIds 최소3; CHAT은 비어 있지 않은 NFC 문장 최대2000자 |
| conditions/finalOverrides | 현재 공개 조건 필드와 동일 검증. 누락/빈배열/명시값을 보존. GENRE 선택 장르는 conditions.genreIds로 전달 |
| previousInterpretation | null 또는 schemaVersion=interpretation-v1, intent, filters, semanticQuery, conditionSources, effectiveConditions를 가진 검증 상태. 최대32KiB UTF-8 JSON |
| previousConditionNoticeCode | 선택. 이전 해석을 가져온 메시지가 같은 대화에서 가장 최근에 완료된 assistant 응답이면서 CONDITION_NOTICE일 때만 chat이 보내는 안내 코드(enum 4개). 생략 허용, 명시 null 불허. 규칙은 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절·5.1절 |
| previousChangeNotApplied | 선택. 가장 최근에 완료된 assistant 응답이 상한 초과 안내(CONDITION_LIMIT_EXCEEDED) 또는 대상 불명 안내(CONDITION_TARGET_UNSPECIFIED)이고 그 앞의 유효한 이전 추천·수정 해석(줄거리 찾기 해석 포함, 공통 스키마 5.2절)을 복원했을 때만 chat이 보내는 JSON boolean true. `previousConditionNoticeCode`와 함께 보내지 않는다. 규칙은 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절·5.1절 |
| excludedContentIds | 중복 없는 UUID. 이미 추천한 작품 같은 확정 제외(CHAT은 같은 대화에서 추천한 작품 전체, GENRE는 직전 성공 추천 다음 1회. 범위와 상한은 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절). 시청 이력이라는 사유만으로는 추가하지 않으며 시청 작품이라도 확정 제외 사유가 있으면 유지한다. watchedContentIds와 ID가 겹쳐도 되고 합집합으로 계산한다 |
| watchedContentIds | 선택. chat 소유 시청 클릭 작품 ID(조건부 제외 후보). recommend가 최종 excludeWatched=true일 때만 적용. 두 목록의 합집합 최대1000, 전달 규칙은 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절 |
| targetCount | 3 고정 |
| preferences | 기존 genreIds/ottProviderIds/eraIds UUID 배열. 선택지 검증은 서비스 카탈로그 기준. 선택 속성 `countryCodes`(선호 국가)는 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절 |
| clickPreference | 선택. CHAT 요청에서만 chat이 보내는 회원 클릭 취향 요약. 형식·생략 규칙·배포 순서는 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절과 [클릭 취향 계약](../api/회원별_클릭_취향_계약.md) |
| person | 선택(구현 전 계약, #191). 체류시간 Agent의 인물 추천에서만 chat이 보내는 인물 ID와 이름. recommend는 해석 AI가 뽑은 이름 대신 이 이름을 쓴다. 규칙과 배포 순서는 [공통 스키마](../api/recommend-rag-v1_공통스키마.md) 2절 |
| 알 수 없는 필드/버전 | 400 COMMON_INVALID_INPUT. 응답 계약/의존성 오류는 502/503과 구분 |

응답 예시:
```json
{"contractVersion":"recommend-rag-v1","responseType":"RECOMMEND","recommendations":[{"contentId":"00000000-0000-7000-8000-000000000020","reason":"줄거리와 추천 상황을 근거로 고른 작품이에요."}],"notice":"조건에 맞는 작품이 1편뿐이에요.","messageCode":null,"aiGenerated":true,"shortage":true,"suggestedGenres":[],"interpretation":{"schemaVersion":"interpretation-v1","intent":"recommend","filters":{},"semanticQuery":"잔잔한 영화","conditionSources":{},"effectiveConditions":{}},"metadata":{"resultCount":1,"promptVersions":{"interpret":"interp-v3.2.1","generate":"gen-v4.1","backfill":null},"modelVersion":"gemini-3.1-flash-lite","mappingVersion":"genre-map-v1","policyVersion":"rag-rerank-v2","embeddingProfile":{},"mock":false,"execution":{},"ignoredConditions":[]}}
```

| responseType | recommendations | 처리 |
|---|---|---|
| RECOMMEND | 0~3개 배열 | 0건은 M1, 1~2편 shortage=true/notice, 3편 shortage=false. 후보 밖/중복 UUID·빈 이유 거절. evidence는 recommend가 보내지 않으며 chat은 선택 속성으로만 허용(공통 스키마 4.1절) |
| CLARIFY | null | notice에 짧은 되묻기, 추가 자유 답변 AI 없음 |
| OUT_OF_SCOPE | null | M3 고정 안내. TITLE_SEARCH_UNAVAILABLE은 별도 messageCode로 제목찾기 미지원 안내. 줄거리 설명으로 찾는 경우는 RECOMMEND(공통 스키마 5.2절) |
| CONDITION_NOTICE | null | 지원하지 않는 조건, 조건 상한 초과(CONDITION_LIMIT_EXCEEDED), 대상 불명 해제(CONDITION_TARGET_UNSPECIFIED) 안내(검색·선택·이유 생성 없음). 고정 문구는 chat이 messageCode로 조립. 규칙은 공통 스키마 5.1절 |
| TITLE_SEARCH | 후속 예약 | 현재 capabilities에서는 미지원. 제목·별칭 검색 실제 구현은 후속이며 정상0건으로 위장하지 않음. 줄거리 설명으로 찾기는 이 응답이 아니라 RECOMMEND + intent=title_search다(공통 스키마 5.2절, 구현 전) |

카드 위 replyText는 chat의 고정 문구 조립이며 추천 이유·부족 안내·되묻기는 recommend 소유다. M1=조건에 맞는 작품을 찾지 못했어요. M3=콘텐츠 추천을 찾아 드리는 일만 할 수 있어요. 어떤 기분이나 상황인지 알려주세요. M5=요청 조건에 가까운 작품이에요. 화면 칩용 선택지 계산이 준비되지 않았으면 suggestedGenres=[]이며 없는 선택지를 지어내지 않는다. 외부 카드/SSE schema를 바꾸지 않고 안내 텍스트로 제공한다.

metadata에 단계별 모델·프롬프트·시도 횟수·토큰/추정비용·fallback/보충 사유·실효/미적용 조건을 기록한다. 토큰 미상은 null/unknown이며 0으로 간주하지 않는다. 응답의 개수·shortage·aiGenerated·분기별 null 조합을 검증한다. 고정 대체 이유가 하나라도 섞이면 전체 aiGenerated=false, 항목별 출처는 내부 기록으로 남긴다.

## 4. 검색 정책과 보충

- hard filter는 검색 전 적용한다. is_adult=true는 항상 제외하고 19세 등급은 기본 포함한다. series/variety면 runtime 조건은 제거하고 안내 및 미적용 조건으로 기록한다. movie와 매체 미지정은 시간 조건을 유지한다(매체 미지정이면 러닝타임 정보가 없는 TV는 제외하고 그 사실을 안내한다). media=tv에 시간 조건이 있으면 검색 전에 CONDITION_NOTICE(TV_RUNTIME_UNSUPPORTED)로 안내한다(공통 스키마 5.1절). TV 회차/시즌 수 조건과 특정 회차 추천은 구분하며 후자는 지원하지 않는다.
- 의미검색 상위100 후 점수=0.85×정규화 의미+0.15×정규화 log(1+vote_count)+0.20×취향. 취향=0.7×장르일치+0.3×시대일치(v2. v3은 시대를 빼고 국가와 클릭 취향을 넣는다: [v3 정의서](../db/erd-v1.1/18_검색함수_v3_인터페이스_정의서.md) 4절, 구현 전). 해당 명시 질문 조건이 있으면 해당 취향 항목을 끄고 재정규화하지 않는다. 영화/TV 인지도는 따로 정규화한다. 정확한 정규화 모수·결측/동점 규칙은 검색 확장 인계에서 실제 채택 코드와 맞춰야 하며 미확정 구현을 운영정책으로 표시하지 않는다.
- 관련도10/유명작5에서 관련도2+유명작1을 선택한다(줄거리 찾기는 취향 가산점 없이 관련도 1~3위를 그대로 쓴다: 공통 스키마 5.2절). 영화 유명작 ko 투표>=100/기타>=1000, TV ko>=20/기타>=200. 중복 UUID·영화 동일 collection 제외. 유명작이 질문에 맞지 않으면 관련도 후보로 대체한다. 별도 관련성2점 관문·순위 컷·판정AI 호출은 도입하지 않는다.
- 생성 프롬프트는 평가 v4 채택본 gen-v4.1을 기준으로 한다. evidence 제거에 따른 새 버전과 버전 이력은 recommend 저장소의 `app/prompts/README.md`에 둔다. gen-v4.2/v4.3은 미채택 실험 이름이라 새 버전에 쓰지 않는다. 추천은 제공된 작품 사실·근거만 사용하며 스포일러·제외 조건을 검증한다. 코드 schema 검사가 의미 충실도를 증명하지 않으므로 실제 평가를 별도 수행한다.
- D54: 후처리 손실이나 빈 유명작 칸은 다음 관련도 후보로 보충한다. 코드가 점수순으로 빈 칸 수보다 2편 많은 보충 후보(남은 후보가 그보다 적으면 남은 만큼)를 정하고, 이유 생성 AI에 보충 작업을 한 번만 추가로 맡겨 후보마다 적합 여부와 이유를 받는다(호출이 실패하면 5절의 재시도는 이 작업 안에서 같은 후보로 한다). 적합한 후보를 점수순으로 빈 칸만큼 채우고, 남는 적합 후보와 거절된 후보는 쓰지 않는다. 적합한 후보가 모자라거나, 후보가 소진됐거나, 보충을 시작할 때 남은 시간이 recommend 설정 기준 이하이거나, 보충 결과가 recommend 마감보다 조금 이른 보충 마감 안에 확정되지 않으면 부족 결과를 허용한다(recommend 마감이 남아 있으면 보충 때문에 기한 초과 오류로 끝내지 않는다. recommend 마감을 넘기면 5절대로 오류다). 거절된 후보를 다시 묻거나 보충 작업을 다시 시작하거나 3편을 억지로 채우지 않는다.
- 생성 실패는 검증된 후보·조건·남은 시간이 있을 때만 고정 M5로 명시적 안전 대체 가능. 해석 실패·DB 실패·기한 초과는 오류이며 정상0건으로 바꾸지 않는다. 정상0건에는 추가 생성AI가 필요하지 않다.

## 5. 전체 기한·재시도·저장

전체15초는 chat 처리 시작부터 해석·임베딩·DB·선택·보충·상세조회·최종 저장까지다. chat은 전체 처리 마감 `processing_deadline_at`에서 상세 조회·최종 검증·저장 예약 예산을 뺀 **recommend 전용 마감**을 `deadlineAt`으로 전달한다. 예약 예산은 chat 소유 설정 `RECOMMEND_COMPLETION_RESERVE_SECONDS`이며 0보다 크고 15초보다 작은 값이어야 한다. 초기 초 수는 이번 결정에서 확정하지 않았으므로 임의의 2초를 기본값으로 문서화하지 않는다. rag-v1을 켤 때 이 설정은 필수이며 실측으로 값을 정한다. 이미 소비한 시간을 기준으로 남은 recommend 예산이 0 이하면 호출하지 않고 504로 종료한다. recommend는 전달받은 마감까지만 처리하고 chat은 별도로 원래 전체 마감 안에 상세 조회·검증·저장 commit을 완료한다. 예약 예산은 성공 보장이 아니므로 실제 통합시험에서 경계를 검증한다. 저장 commit 후 result/done을 보낸다. 브라우저 표시 완료는 별도 측정하며 p95 5초는 장기 측정 목표다. 고정 해석3초·생성5초 상한이나 서버9초 마감을 새로 채택하지 않는다.

각 외부 AI/임베딩 호출은 실패만 최초 포함 기본 최대3회, 명시 설정 최대4회 시도한다. 성공 즉시 종료, 남은 기한 없으면 새 시도 없음, SDK 포함 이중재시도 금지. recommend는 자기 해석·임베딩·생성·보충 호출만 재시도하고 chat은 페르소나 생성만 자체 재시도한다. DB/일반 HTTP에 자동 적용하거나 chat이 recommend 요청 전체를 재시도하지 않는다. 영구 인증·설정·규칙 오류는 반복하지 않는다.

입력오류400·내부인증401·외부AI/출력502·의존성/DB503·deadline504를 구분한다. 접수 후 차감은 실패에도 유지한다. 대체/정상0건/오류를 별도 계측한다. 기존 한도·멱등·JWT·actor 소유권·삭제 장벽·불변 snapshot·외부 data/meta·카드·SSE 이벤트는 유지한다. 원문·벡터·키·JWT·개인정보를 일반 로그에 복제하지 않는다.

## 6. 구현 범위와 전환

계약 영향 범위는 docs/chat/recommend/Notion이다. **chat 구현은 박준우(chat 담당), recommend 구현은 나종원(recommend 담당)**이 맡는다. 박준우 작업은 docs/chat/Notion 수정과 계약·연동 검증이며 recommend 소스는 중복 구현하지 않는다. content/frontend/local/ingest/gitops 소스는 수정하지 않는다. content 범위·일정이 확정되지 않은 상태에서도 공통 계약과 chat 모의 연동 준비는 진행한다. [검색 확장 인계](../db/erd-v1.1/05_RAG_A안_검색확장_인계.md)는 content 담당 확인이 필요한 요청이며 수락된 업무/일정이나 search_contents_v2 구현 확정을 뜻하지 않는다. 해당 준비 전 실제 검색·평가·최종 전환을 완료로 표시하지 않는다. doc-v1/title_text는 canonical 입력·해시를 비교해 대응하고 불일치하면 별도 데이터 이행이 필요하다.

recommend-rag-v1로 직접 전환한다. search-v2 병행·설정만 롤백·1스프린트 구 경로 보존은 이번 후속 결정으로 폐기한다. 순서는 recommend 담당의 rag-v1 구현·모의시험 통과 → chat 담당의 rag-v1 호출 전환과 해석·답변AI 제거를 같은 변경으로 적용 → 실제 데이터 통합·평가 → 최종 전환이다. content 미확정 중에는 모의 경로 준비까지만 수행한다. chat AI를 먼저 지워 기존 추천을 중단시키지 않는다.

롤백은 검증된 **이전 chat/recommend 이미지와 호환 설정의 묶음**으로 복귀한다. 구 이미지는 일반대화AI를 포함할 수 있으므로 일반대화 차단을 확인하지 못한 이미지는 사용자 트래픽에 다시 노출하지 않는다. 이 경우 추천 진입을 일시 중단하고 검증된 조합을 복구한다. 새 코드에 search-v2 상시 분기를 유지하는 방식으로 해결하지 않는다. 운영 전환·중단/복귀 시험은 후속이며 이 문서가 prod 배포 승인을 뜻하지 않는다.

### 후속 확인 항목

- content(Joonkwakk·송준혁): 확장 검색 지원 가능 범위·함수/권한·일정 확인. 현재 수락/일정 미확정이며 코드 수정은 이번 범위 밖이다.
- PD: CHAT-002/003에서 인사·날씨가 M3 고정 안내로 바뀌는 화면 영향 공유. 새 칩/화면을 구현한 것으로 표시하지 않는다.
- CN: recommend 생성모델의 키 주입·권한·사용 한도·모델 설정과 kind 준비 확인. 임베딩 키로 생성도 가능하다고 가정하지 않는다. gitops 변경은 후속이다.
- AI/ingest: 검색 가능한 평가 데이터·OTT 적재·초기 적재 절차 확인([ingest#16](https://github.com/kdt-ureka/ureka-ingest/issues/16)). 실제 적재 검증/평가 일정은 미확정이다.


계약 PR→리뷰/병합→Notion 현행 동기화→양 서비스 구현/모의시험→content 의존성 준비→실제 통합·평가v4 동일11개 기준 재실행 순서다. 평가 원본/루브릭/프롬프트/데이터/모델 버전 없으면 과거 수치로 합격 대체하지 않는다. Notion 수정 시 맨 아래 날짜·변경내역·docs PR 링크를 기록하며 실험 PDF 원문은 이력으로 보존한다.

## 7. DB/SQS 요청 전달과 첫 EKS 비교

적용 범위는 [chat #39](https://github.com/kdt-ureka/ureka-chat/issues/39)의 첫 EKS 비교다. 기본은 DB 폴링이다. 로컬·kind·EC2는 DB 모드를 유지하며, EKS의 API와 worker 두 workload는 같은 모드로 배포한다. GitOps의 두 values 파일은 CN 검사에서 일치 여부를 확인한다. SQS 장애가 모드를 자동 변경하지 않는다. 요청 상태, 멱등성, 사용량, 결과와 최초 접수 기준 15초 기한은 DB가 관리한다. 큐 대기와 발행 재시도도 같은 기한에 포함한다.

### 큐와 발행

- Standard 큐를 사용한다. 수신 대기 20초, visibility timeout 30초, 최대 수신 3회 후 DLQ, 본 큐 보관 1시간, DLQ 보관 4일, SSE-SQS를 초기값으로 제안한다. 큐 메시지는 `eventVersion`, `chatRequestId`, `enqueuedAt`만 담는다. 최초 이벤트 버전은 정수 `1`, 요청 ID는 canonical UUID, 발행 시각은 UTC RFC 3339로 제안한다.
- SQS 모드에서 chat 요청·차감과 전용 outbox의 발행 대기 기록을 같은 DB 트랜잭션에 저장한다. outbox는 요청 ID별 한 행을 두고 시도 횟수, 다음 시도 시각, 미발행·종료 상태를 관리한다. API의 발행 루프가 DB 점유로 경쟁을 제어하며 worker는 수신·처리한다. 기존 요청 테이블만 스캔하면 발행 실패와 아직 수신되지 않은 발행 완료를 구별하기 어려우므로 전용 outbox를 사용한다.
- 최초 발행을 포함해 최대 5회로 제한한다. 실패 후 초기 간격은 0.2·0.5·1·2초에 지터를 적용하는 안으로 검토한다. 각 시도는 최초 기한의 남은 시간 안에서만 수행하고, 횟수를 소진하면 추가 발행 없이 기한까지 유지한다. API 발행 루프가 기한이 지난 미발행 요청의 기존 만료 실패를 조건부로 확정한다. 성공한 outbox 행은 삭제하고 만료·실패 행은 1시간 보존한 뒤 maintenance가 정리한다.
- SQS 발행 성공 뒤 DB 기록 전에 API가 종료되면 같은 요청을 다시 발행할 수 있다. worker는 DB의 요청 상태·기한·lease로 중복 실행을 막는다. 종료된 요청의 메시지와 다른 worker의 유효한 lease가 있는 중복 메시지는 삭제한다. 기한이 지난 처리 중 요청은 기존 만료 상태 확정 후 삭제하며, AI를 호출하거나 다시 차감하지 않는다. 일시적인 DB 오류는 메시지를 남겨 재전달을 허용한다.
- 첫 비교에서는 기존 chat worker 복구 정책을 유지하는 것을 제안한다. **아직 점유되지 않은 요청**은 outbox가 최초 기한 안에 발행을 복구한다. **점유 후 worker가 종료된 요청**은 lease 만료 후 기존 오류로 실패 확정하고 AI를 재호출하지 않는다. AI 호출 전 종료를 기한 안에 복구하는 기능과 이를 위한 lease·호출 시작 기록은 후속 검토로 둔다. DLQ 재처리는 운영자가 수행하며 기한·차감 정책은 동일하다.

### 메시지를 받지 못한 요청의 만료 마감

SQS worker의 DB maintenance는 메시지 수신과 독립적으로 반복 실행한다. 메시지가 DLQ로 이동하거나 유실돼도 최초 기한이 지난 `PROCESSING` 요청을 기존 만료 오류인 `FAILED / AI_TIMEOUT`으로 확정한다. 원래 기한과 유효 lease를 조건으로 검사하며, 완료·실패 상태를 덮어쓰지 않는다. 요청 실패 상태와 멱등 결과를 한 트랜잭션에서 갱신한다. AI 재호출·재차감·기한 연장은 하지 않는다.

API 발행 루프는 기한이 지난 미발행 요청을 마감할 수 있다. 두 주기가 겹쳐도 DB 조건부 갱신과 행 잠금으로 요청을 한 번만 마감한다. 큐 메시지를 전달하지 않은 만료 시험에서 SSE 오류와 상태 조회가 같은 결과를 보이는지 검증한다.

### 상태 확인과 검증

- 큐 접근은 SQS 모드 시작 시 확인한다. 주기적인 readiness와 worker liveness는 SQS에 의존하지 않는다. API는 대상 큐의 SendMessage·GetQueueAttributes, worker는 ReceiveMessage·DeleteMessage·ChangeMessageVisibility·GetQueueAttributes 권한을 각각 가진다.
- chat은 발행 실패, 재전달, 큐 대기 시간, 미발행 outbox 건수와 가장 오래된 미발행 항목의 나이를 기록한다. CN은 큐 깊이·최고 대기 시간·DLQ와 outbox 지표를 알림에 연결한다. long polling은 maintenance와 종료 절차를 지연시키지 않아야 한다.
- 모의 검증에서는 발행 실패, 발행 직후 API 종료, 중복·만료, worker 종료를 재현한다. DB 상태와 SSE, 메시지 삭제·재전달, 외부 호출·차감 횟수를 각각 확인한다. 같은 부하에서 DB/SQS의 요청 발견 지연, 전체 응답 시간, 15초 초과율, 누락·중복, DB 부하와 비용을 비교한다. 비교 부하와 합격 기준은 EKS 시험 전에 정한다.

### EKS 시험 전환과 롤백

1. 사용자 없는 시간에 기존 `paid_call_control.paused`를 켠다. 신규 유료 요청은 503을 받고, 대기 중 작업의 신규 외부 호출도 차단될 수 있다. 장르 추천과 페르소나 생성에도 영향을 준다. 처리 중 0은 기존 요청이 성공 또는 실패로 마감됐음을 뜻한다.
2. 신규 접수를 막은 상태에서 DB를 기준으로 아래 두 수가 모두 0인지 확인한다. 값이 남으면 정상 전환을 중단하고 원래 모드에서 종료 또는 만료 마감을 기다린다. SQS의 근사 메시지 수는 보조 관측이다. 잔여 메시지는 대응 DB 요청이 종료됐는지 확인한다. DB → SQS 전환 전 outbox migration과 큐·IAM을 확인한다.

   ```sql
   SELECT count(*) FROM chat.chat_requests WHERE status = 'PROCESSING';
   SELECT count(*) FROM chat.chat_outbox WHERE expired_at IS NULL;
   ```

   두 번째 질의는 첫 EKS 시험의 outbox 구현에서 아직 발행되지도 만료로 정리되지도 않은 행을 센다. 마이그레이션으로 테이블을 만든 뒤 확인한다.
3. API와 worker를 같은 모드로 재시작한다. 중단 상태에서 큐 권한과 메시지 전달 경로를 확인한 뒤, 스위치를 해제하고 실제 접수·처리 스모크를 실행한다.
4. 정상 롤백도 같은 0건 기준을 적용한다. **긴급 SQS → DB 롤백에서만** SQS 장애로 정상 배수가 불가능하고 운영자가 전환을 승인한 경우, 신규 접수를 막고 SQS worker와 API 발행 루프가 모두 종료된 것을 확인한 뒤 DB worker에 남은 요청을 인계할 수 있다. 기한이 남은 미점유 요청만 기존 방식으로 실행한다. 유효 lease는 빼앗지 않으며, 이미 점유된 요청에는 기존 실패 마감 정책을 적용한다. 기한이 지난 요청은 AI 호출 없이 마감한다. 전환 전후 요청 ID와 상태를 대조하고, 미발행 outbox와 잔여 큐 메시지는 DB 최종 상태에 따라 정리한다. 최초 기한과 차감은 보존한다. 이 예외를 DB → SQS 전환에 적용하지 않는다.

관련 협의는 [CN 후속 검토](https://github.com/kdt-ureka/ureka-chat/issues/39#issuecomment-7155948001)와 [CN 추가 제안](https://github.com/kdt-ureka/ureka-chat/issues/39#issuecomment-7154369815)과 [GitOps 큐·DLQ](https://github.com/kdt-ureka/ureka-gitops/issues/53), [비교 시험](https://github.com/kdt-ureka/ureka-gitops/issues/55), [IRSA](https://github.com/kdt-ureka/ureka-gitops/issues/63)를 따른다.

## 수정내역

2026-11-16 박준우(AI) 결정·docs#48 리뷰 반영: 구현 담당 분리, recommend 전용 마감/예약 설정 정의, rag-v1 직접 전환·이미지 복귀, 공통 스키마와 content 미확정 중 진행 경계 명시.

2026-11-16 나종원(AI) recommend 해석 단계 구현(ureka-recommend PR #36) 리뷰 반영: recommend → content 카탈로그 읽기 호출 관계 명시.

2026-11-17 나종원(AI) docs#51 반영: 시청 제외 목록을 확정 제외(excludedContentIds)와 조건부 시청 목록(watchedContentIds)으로 분리, 해석 시청 제외 의도, 조회 실패·상한 규칙 명시.

2026-12-07 나종원(AI) docs#145 반영: CHAT의 확정 제외를 직전 추천 한 번분에서 같은 대화에서 추천한 작품 전체로 변경(chat 구현 뒤 적용). GENRE는 그대로.

## 회원의 여러 채팅 대화

같은 대화에서 PROCESSING은 최대 한 건이다. 같은 회원의 다른 대화는 동시에 접수할 수 있다. 이전 해석과 직전 추천·추천 제외 문맥을 대화 ID로 제한하고 일일 사용량은 회원이 공유한다. 접수·마감과 DB/SQS 운영의 나머지 조건은 기존 계약을 유지한다. [API와 컷오버 계약](../api/회원별_채팅_대화_계약.md)
