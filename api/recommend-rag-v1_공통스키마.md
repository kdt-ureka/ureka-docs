# recommend-rag-v1 공통 스키마

2026-11-16 박준우(AI) 결정. docs#48 리뷰 반영. chat/recommend가 같은 검증기를 구현하기 위한 HTTP 계약이다. 프롬프트 내부 snake_case를 HTTP camelCase로 변환하는 책임은 recommend에 있다. [책임·기한·전환](../architecture/02-chat-AI-오케스트레이션.md), [공개 조건 검증](Validation기준문서_v1.0.md)을 함께 따른다.

## 1. 공통 타입

- object는 명시된 속성만 허용한다(additionalProperties=false). JSON boolean과 정수/문자열을 강제 변환하지 않는다. 선택 필드는 생략 가능하며 nullable로 명시한 필드만 null 허용한다.
- UUID는 하이픈 있는 소문자 canonical UUID 문자열. ID 배열은 중복 금지이며 각 배열 최대100개(제외작품 배열 excludedContentIds와 시청 작품 배열 watchedContentIds만 합집합 1000개, 2절).
- nonempty string은 trim 후 빈 문자열 금지. query/semanticQuery는 NFC·최대2000자, reason/notice는 nonempty string이다. requestId는 `[A-Za-z0-9._:-]{1,128}`이며 X-Request-Id와 같아야 한다.
- deadlineAt은 timezone 있는 ISO8601 문자열이며 **chat 예약시간을 뺀 recommend 마감**이다. 과거 마감은504, 형식 오류는400이다. 전체15초 마감 자체를 의미하지 않는다.
- 입력오류는400 COMMON_INVALID_INPUT, 잘못된 recommend 응답은 chat에서502 AI_UPSTREAM_ERROR. 정상0건과 장애를 구분한다.

## 2. 요청

`watchedContentIds`, `clickPreference`, `person`, `previousConditionNoticeCode`, `previousChangeNotApplied`를 제외한 아래 필드는 모두 필수다. `watchedContentIds`는 선택이며 생략하면 빈 배열과 같고 명시 null은 허용하지 않는다. `clickPreference`는 선택이며 생략하면 클릭 취향이 없는 것으로 보고 명시 null은 허용하지 않는다(표 아래 설명). `person`은 선택이며 생략하면 지금처럼 query에서 인물을 해석하고 명시 null은 허용하지 않는다(아래 "정해진 인물 전달"). `previousConditionNoticeCode`와 `previousChangeNotApplied`는 생략을 허용하고 명시 null을 허용하지 않으며 규칙은 아래와 5.1절이다. 이 선택 필드들만 생략한 요청도 유효하다. 조건 객체 안의 개별 속성은 선택이다.

| 필드 | 타입·허용값 |
|---|---|
| contractVersion | literal recommend-rag-v1 |
| requestId | requestId 문자열 |
| deadlineAt | 위 마감 문자열 |
| requestKind | enum CHAT, GENRE |
| query | CHAT: nonempty string; GENRE: null |
| preferences | {genreIds: UUID[], ottProviderIds: UUID[], eraIds: UUID[], countryCodes?: string[]}; 앞의 세 속성 필수. `countryCodes`(2026-12-08, #157)는 선호 국가이며 **선택**이다: ISO 3166-1 대문자 2자, 0~100개, 중복 없음. 생략하면 `[]`와 같고 명시 null은 허용하지 않는다. recommend는 변환하지 않고 검색 함수 v3의 `preference.country_codes`로 넘긴다. `eraIds`는 검색 함수 v3이 쓰지 않지만, v2로 되돌아갈 때를 위해 chat은 저장된 값이나 `[]`를 계속 보낸다. 제외 국가는 `preferences`에 없다(질문으로만 받음). **배포 순서**: ① recommend가 이 필드를 받도록 배포하고, content의 API-CONTENT-001이 `countries`를 돌려주는지 환경마다 확인 → ② chat이 보내기 시작 (상세는 API 명세의 "선호 국가" 절). recommend는 모르는 필드를 거절하므로 이 순서를 바꾸지 않는다 |
| conditions | PublicConditions |
| finalOverrides | PublicConditions |
| previousInterpretation | Interpretation 또는 null |
| previousConditionNoticeCode | **선택**. 이전 해석을 가져온 메시지가 같은 대화에서 가장 최근에 완료된 assistant 응답이면서 `CONDITION_NOTICE`일 때만 chat이 보내는 안내 코드. enum `REFERENCE_TITLE_UNSUPPORTED`, `EXCLUDE_TITLE_UNSUPPORTED`, `EPISODE_TARGET_UNSUPPORTED`, `TV_RUNTIME_UNSUPPORTED`. 생략을 허용하고 명시 null은 허용하지 않는다. 규칙은 아래와 5.1절 |
| previousChangeNotApplied | **선택**. 같은 대화에서 가장 최근에 완료된 assistant 응답이 `CONDITION_LIMIT_EXCEEDED` 또는 `CONDITION_TARGET_UNSPECIFIED`(5.1절)이고 그 앞의 적용된 해석을 `previousInterpretation`으로 복원했을 때만 chat이 보내는 JSON boolean `true`. `false`·명시 null·`true`가 아닌 값(`1`, `1.0`, 문자열 `"true"`)은 허용하지 않는다. `previousConditionNoticeCode`와 함께 보내지 않는다. 규칙은 아래와 5.1절 |
| excludedContentIds | UUID[]; 이번 요청에서 제외가 **확정**된 작품(CHAT은 같은 대화에서 이미 추천한 작품, GENRE는 직전 성공 추천 등). 시청 이력이라는 사유만으로는 추가하지 않는다. 합집합 상한은 아래 절 |
| watchedContentIds | UUID[]; **선택**, 생략하면 빈 배열과 같다. chat이 소유한 본인 시청 클릭 작품 ID(조건부 제외 후보). 합집합 상한은 아래 절 |
| clickPreference | **선택**. CHAT 요청에서만 chat이 보내는 클릭 취향 요약이며, INT-CONTENT-005 응답을 그대로 담는다: `{version: literal click-pref-v1, clicks: [{contentId: UUID, weight: 1 이상 100 이하의 정수}] (0~30개, contentId 중복 없음), ignoredContentIds: UUID[] (0~200개, 중복 없음, `clicks`의 contentId와 겹치지 않음), computedAt: UTC 시각 문자열 `YYYY-MM-DDTHH:MM:SSZ`}`. 생략하면 클릭 취향이 없는 것으로 본다. 명시 null은 허용하지 않는다. chat은 `clicks`와 `ignoredContentIds`가 모두 비었을 때 생략한다. recommend는 두 목록이 모두 빈 요약을 받아도 거절하지 않고 생략과 같게 본다(검색 함수에는 어느 쪽이든 두 목록을 빈 배열로 넘기므로 결과가 같다, ureka-recommend#92). GENRE 요청에 있으면 400 `COMMON_INVALID_INPUT`이다. recommend는 값을 고치지 않고 검색 함수에 넘긴다(`version`과 `computedAt`은 함수 입력에 없으므로 넘기지 않는다). 검색 함수 v3([정의서](../db/erd-v1.1/18_검색함수_v3_인터페이스_정의서.md), ureka-docs#153)이 적용되기 전에는 받기만 하고 쓰지 않는다. recommend는 이 값을 저장하거나 로그에 남기지 않는다. **배포 순서**: ① content의 검색 함수 v3 → ② recommend가 이 필드를 받도록 배포하고 세 환경에서 확인 → ③ chat이 보내기 시작. recommend는 모르는 필드를 거절하므로, chat이 먼저 보내면 채팅 추천이 모두 실패한다. 이 순서를 바꾸지 않는다. 상세는 [클릭 취향 계약](회원별_클릭_취향_계약.md) |
| person | **선택** (2026-12-14, #191, 구현 전 계약). 체류시간 Agent의 인물 추천에서만 chat이 보내는 정해진 인물 한 명: `{personId: string, name: string}`. 두 속성 모두 필수다. `personId`는 content의 인물 ID로, 양의 정수를 글자로 적은 값이다(`^[1-9][0-9]{0,17}$`). `name`은 content가 돌려준 인물 이름이며 nonempty·최대100자이고 앞뒤에 공백이 없어야 한다. 선택 속성 `role`(2026-12-15, #191, 구현 전 계약)은 감독 제안일 때만 담으며 허용 값은 `DIRECTOR` 하나다. 명시 null과 다른 값은 허용하지 않는다. 규칙은 아래 "정해진 인물 전달" |
| targetCount | 정수 literal 3 |

chat은 기존 복원 규칙으로 `previousInterpretation`을 가져올 메시지를 선택한다. 선택한 메시지가 같은 대화에서 가장 최근에 완료된 assistant 응답이면서 `CONDITION_NOTICE`일 때만 그 메시지에서 함께 조회한 `previousConditionNoticeCode`를 보낸다. 가장 최근 완료 응답을 판단할 때는 `OUT_OF_SCOPE`처럼 이전 해석 복원 후보에서 제외하는 응답도 포함한다. 선택한 메시지 이후에 다른 assistant 응답이 완료됐다면 이전 해석은 그대로 전달하고 코드를 생략한다. 일반 추천·되묻기·`GENRE`·이전 해석 없음·코드가 없는 기존 이력에서도 코드를 생략하며, 다른 메시지의 코드를 찾아 결합하지 않는다.

recommend는 이 필드가 있을 때 `requestKind=GENRE`, `previousInterpretation=null`, 명시 null, 알 수 없는 값, 코드가 이전 해석과 맞지 않는 경우를 `400 COMMON_INVALID_INPUT`으로 거절한다. 맞는지는 저장된 **정책 적용 후의 이전 해석**만으로 판정한다: 이전 해석의 intent가 recommend 또는 refine(줄거리 찾기 해석 포함, 5.2절)이고, 5.1절 우선순위로 고른 첫 안내 코드가 필드 값과 같아야 한다(기준 작품과 제목 제외의 전환 기간에는 5.1절의 ①·② 중 하나와 같으면 된다). `TV_RUNTIME_UNSUPPORTED`는 `filters.media=tv`이고 `filters.runtimeMin/Max` 또는 `effectiveConditions.minRuntimeMinutes/maxRuntimeMinutes` 중 하나라도 값이 있을 때 성립한다(0도 값이다). series/variety에서 제거되어 `ignoredConditions`에만 남은 시간 조건은 근거가 되지 않는다. 필드가 없다는 사실로 직전 응답이 안내였는지 추정해 조건을 풀지 않는다.

chat은 `CONDITION_LIMIT_EXCEEDED`와 `CONDITION_TARGET_UNSPECIFIED` 응답을 `OUT_OF_SCOPE`처럼 이전 해석 복원 후보에서 제외하고 그 앞의 적용된 해석(S)을 복원한다. 두 새 안내도 가장 최근에 완료된 assistant 응답(R) 판단에 포함하며, 최신 응답이 두 새 안내 중 하나면 과거 `previousConditionNoticeCode`를 생략한다. 같은 시점의 대화 이력으로 다음처럼 판단한다.

| R과 S | chat이 보내는 것 |
|---|---|
| R이 두 새 안내 중 하나이고 S가 유효한 recommend/refine 해석(줄거리 찾기 해석 포함, 5.2절) | `previousChangeNotApplied: true`만. `previousConditionNoticeCode`는 생략 |
| R이 S와 같은 행이고 기존 네 안내 중 하나 | `previousConditionNoticeCode`만 |
| R이 두 새 안내인데 유효한 S가 없음(S 없음·S가 `clarify`), 또는 일반 추천·되묻기·`OUT_OF_SCOPE` 등 그 밖의 응답이 R | 둘 다 생략 |

recommend는 `previousChangeNotApplied`가 있을 때 `requestKind=GENRE`, `previousInterpretation=null`, intent가 recommend 또는 refine이 아닌 이전 해석(줄거리 찾기 해석은 받는다, 5.2절), 명시 null·`false`·`true`가 아닌 값, `previousConditionNoticeCode`와의 동시 전송을 `400 COMMON_INVALID_INPUT`으로 거절한다. 값이 JSON boolean `true`인지는 입력 원문 기준으로 확인한다(숫자 `1`·`1.0`을 불린으로 변환해 받지 않는다). 이 필드가 있으면 이전 해석의 조건을 모두 보존하는 규칙은 5.1절이다.

PublicConditions의 허용 속성은 genreIds/situationIds/moodIds(UUID[]), minRuntimeMinutes/maxRuntimeMinutes(정수0~600), excludeWatched(boolean)뿐이다. 이 객체의 속성에 명시 null은 허용하지 않는다. 최소/최대가 둘 다 있으면 min<=max. 누락은 유지·빈배열은 해제다. GENRE는 conditions.genreIds에 유효한 장르 UUID3개 이상을 포함한다. 최소 개수는 카탈로그/중복 검증 이후 센다. GENRE의 최종 유효 장르는 `finalOverrides.genreIds`가 있으면 그 목록, 생략하면 `conditions.genreIds`를 유지한 값이다(상황·기분만 최종 수정해도 장르는 유지한다). 이 개수가 3개 미만이면(빈 배열 포함) 실제 검색 경로에서 해석·임베딩·검색을 부르기 전에 400 `COMMON_INVALID_INPUT`으로 끝낸다. 화면 선택 목록의 3개 이상 규칙과 UUID·카탈로그 검증은 따로 적용하며, 중복·미등록 ID는 조용히 빼고 세지 않고 거절한다. 장르 조건 없이 검색으로 넘기지 않기 위해서다(recommend #55, 박준우 님 동의). 상황·기분은 조건 필터가 아니라 검색 문장에 쓰고, 응답의 `effectiveConditions`에도 남는다.

### 정해진 인물 전달 (2026-12-14, #191, 구현 전 계약)

해석 AI가 query에 적힌 한글이 아닌 인물 이름을 한글로 바꿔 검색이 0편이 되는 일을 막는다. DB에 한글 이름이 없는 인물에서 생기는 문제다. 일반 채팅에는 적용하지 않는다. 두 단계로 나누며, 이 절은 1단계의 계약이다.

| 단계 | 하는 일 | 바뀌는 곳 |
|---|---|---|
| 1단계 | 받은 이름을 그대로 검색 조건에 쓴다. ID는 해석에 담아 보관만 한다 | recommend, chat |
| 2단계 (시점 미정) | ID로 검색해 이름이 같은 다른 사람의 작품을 섞지 않는다 | content 검색 함수, recommend |

2단계의 첫 적용은 [Agent 감독 제안과 연출작 추천](체류시간_agent_계약_초안.md#agent-감독-제안과-연출작-추천-검토용-초안)이다. 기존 `person`과 `filters.personRefs`에 선택 속성 `role: "DIRECTOR"`를 더하며, recommend가 지키는 규칙은 아래 "감독 역할 `role`"에 있다. 역할 없는 Agent 인물 추천의 ID 검색은 #191의 2단계 후속에서 검증을 마친 환경부터 활성화한다.

**보내는 조건**
- chat은 Agent 제안의 키워드가 `PERSON`이고 제안에 `personId`가 저장돼 있을 때만 보낸다. query는 지금의 문장 틀 그대로 함께 보낸다.
- `personId`가 없는 기존 제안, 장르 제안, 일반 채팅에서는 생략한다.
- recommend는 `requestKind=GENRE`이거나 `previousInterpretation`이 null이 아닌 요청에 `person`이 있으면 `400 COMMON_INVALID_INPUT`으로 거절한다. 명시 null과 형식이 틀린 값도 같다.

**recommend의 처리**
- 해석의 intent가 recommend 또는 refine이면 `filters.people`을 `[person.name]`으로 정한다. 해석 AI가 뽑은 인물 이름은 쓰지 않는다.
- `person.name`은 번역, 글자 정규화(NFC), 공백 정리 없이 받은 그대로 `people`·`personRefs`·검색 입력에 쓴다. DB에 NFC가 아닌 이름이 있고 검색 함수는 글자를 정규화하지 않으므로, 바꾸면 0편이 된다. 앞뒤에 공백이 있는 `name`은 `400 COMMON_INVALID_INPUT`으로 거절한다. chat도 이름을 바꾸지 않고 저장해 보낸다.
- `semanticQuery`는 해석 AI가 쓴 문장이라 바뀐 이름이 들어갈 수 있다. 1단계에서는 고치지 않는다. 인물 검색 조건에는 영향이 없다.
- 같은 해석의 `filters.personRefs`에 받은 ID와 이름을 담는다(3절).
- 되묻기나 범위 밖으로 해석되면 지금처럼 그 응답을 돌려준다.
- 1단계의 검색은 지금처럼 이름으로 찾는다. 이름이 같은 다른 사람의 작품이 섞일 수 있다.
- 0편이면 인물 조건으로 검색한 0편의 기존 규칙(5.1절)을 따른다.

**감독 역할 `role`** (2026-12-15, #191, 구현 전 계약)

Agent가 감독으로 제안한 인물은 그 인물이 연출한 영화만 추천한다. 검색 함수의 입력과 근거는 [검색 함수 v3 정의서 3.5절](../db/erd-v1.1/18_검색함수_v3_인터페이스_정의서.md)을 따른다.

- chat은 저장한 제안에 감독 역할이 있을 때만 `person.role`을 담는다. 역할이 없는 인물 제안에서는 속성을 생략한다. query는 감독용 문장 틀로 보낸다([Agent 계약](체류시간_agent_계약_초안.md#agent-감독-제안과-연출작-추천-검토용-초안)).
- recommend는 `role`이 없는 요청과 같이 `filters.people`을 `[person.name]`으로 정하고, `filters.personRefs`의 짝에 `role`을 함께 담는다(3절).
- 검색 입력을 만들 때만 다르게 한다. `role`이 있는 짝의 이름은 검색 입력의 `people`에서 빼고, `person_credits`에 `{"person_id": personId, "role": "director"}`로 보낸다. 이름도 함께 보내면 그 인물이 출연만 한 작품과 이름이 같은 다른 사람의 작품이 섞인다. 이름을 빼고 남는 이름이 없으면 검색 입력의 `people`을 생략한다(검색 함수는 빈 배열을 거절한다). `role`이 없는 짝과 ID를 모르는 인물은 지금처럼 이름으로 찾는다. 둘이 함께 있으면 어느 한쪽이라도 맞는 작품이 후보가 된다.
- 작품 선택·보충·안전 대체는 이 검색 결과 안에서만 한다. 0편이면 인물 조건으로 검색한 0편의 기존 규칙(5.1절)을 따른다. 안내 문구의 인물 이름은 해석의 `people`에서 읽는다.
- **지원하지 않는 환경:** 그 환경의 검색 함수가 `person_credits`를 지원한다고 확인되지 않았으면(검색 함수가 v3이 아니거나 준비 점검에서 이 조건 이름을 받지 못함), recommend는 감독 조건만 빼고 검색하거나 이름 검색으로 바꾸지 않는다. 감독이 연출하지 않은 작품이 추천될 수 있기 때문이다. `503 COMMON_SERVICE_UNAVAILABLE`로 끝낸다. 요청에 `person.role`이 있으면 해석 AI를 부르기 전에 끝내고, 후속 요청은 해석을 마친 뒤 `role`이 있는 짝이 남아 있을 때 검색 없이 끝낸다. chat은 기존 503 실패·차감 규칙을 따른다. 그래서 감독 제안은 이 조건을 지원하는 환경에서만 켠다.
- 배포 순서는 위와 같다: recommend가 `role`을 받도록 먼저 배포하고 환경마다 확인한 뒤에 chat이 보낸다. `role`이 없는 요청과 해석은 이 변경 전과 같다.

**배포 순서**: ① recommend가 요청의 `person`과 해석의 `personRefs`를 받도록 배포하고 환경마다 확인 → ② chat이 `personRefs`를 검증·저장하고 `person`을 보내도록 배포. 두 서비스는 모르는 필드를 거절하므로 이 순서를 바꾸지 않는다. recommend는 요청에 `person`이 있거나 이전 해석에 `personRefs`가 있을 때만 `personRefs`를 돌려준다. 그래서 ①만 배포된 동안 기존 chat의 요청은 영향을 받지 않는다. **되돌릴 때**는 chat이 `person`을 보내는 것부터 멈춘다. `personRefs`가 저장된 대화가 남아 있으므로, 두 서비스를 이 칸을 모르는 버전으로 되돌리면 그 대화의 다음 요청이 실패한다.

### 시청 제외와 시청 목록 전달

이 절의 필드 이름(`watchedContentIds`, 해석 내부 `exclude_watched`)은 이 문서 리뷰에서 확정한다.

**두 목록의 의미**
- `excludedContentIds`는 이번 요청에서 제외가 확정된 작품이다. 대표적으로 이미 추천한 작품이며, 사용자가 "본 것도 포함해줘"라고 해도 계속 제외한다.
- **이미 추천한 작품의 범위(2026-12-07 다시 정함, docs#145).** CHAT은 선택한 대화에서 성공한 추천이 보여 준 작품 전체다. 대화가 이어지는 동안 유지하고 시간이 지났다고 풀지 않는다. 새 대화는 빈 목록에서 시작한다. GENRE는 지금처럼 직전 성공 추천 한 번분이다. recommend는 받은 목록을 그대로 제외하며 동작이 바뀌지 않는다. 제외한 뒤 조건에 맞는 새 작품이 3편보다 적으면 예전 작품으로 채우지 않고 기존 1~2편·0편 응답과 안내 문구를 그대로 쓴다.
  - **적용 시점.** chat이 구현해 배포한 뒤부터 적용한다. 그 전까지 chat은 CHAT에서도 직전 성공 추천 한 번분만 보낸다.
- `watchedContentIds`는 시청 이력 때문에 **조건부로** 제외할 작품이다(줄거리 찾기에서는 적용하지 않는다, 5.2절). recommend가 조건을 합친 최종 `effectiveConditions.excludeWatched`가 true일 때만 적용하고, false이거나 없으면 이 목록은 무시한다. 새 chat부터 시청 ID는 `finalOverrides.excludeWatched=true`일 때도 `excludedContentIds`가 아니라 `watchedContentIds`로 전달한다(docs#50의 합쳐 보내기 규칙을 대체하며, 전환 중 호환은 아래 "적용 순서와 호환"을 따른다).
- 적용하는 경우 recommend는 두 목록을 중복 없이 합쳐 최초 검색과 부족분 보충(D54)에 같은 목록으로 쓴다. 이미 선택한 작품의 중복 제거까지 이 목록으로 대신하지 않는다.
- 두 목록은 **제외 사유**로 나눈다. 시청한 작품이라도 직전 추천 같은 독립적인 확정 제외 사유가 있으면 `excludedContentIds`에 유지한다. 두 목록 사이의 ID 중복은 허용하며 합집합으로 계산한다(각 배열 내부의 중복은 금지). 예: 직전 추천 작품 A가 시청 클릭 기록에도 있고 사용자가 "본 것도 포함해줘"라고 해서 최종 값이 false여도 A는 계속 제외한다.
- actor ID/JWT/시청 시각은 전달하지 않는다. 작품 ID만 전달한다.

**최종 값의 결정**
- CHAT: 최종 수정 > 현재 문장 > 화면 선택 > 이전 해석 순서다. 해석 내부 출력 `exclude_watched`는 true(시청 제외 명시), false(포함 명시), null(현재 문장에서 언급 없음, 화면·이전 조건을 따름)이다. true/false이면 출처는 CURRENT_TEXT이고 최종 수정이 있으면 FINAL_OVERRIDE가 덮는다. `null`은 해석 내부에서만 쓰며 PublicConditions에 명시 null을 허용하는 규칙은 바뀌지 않는다. 공개 결과의 effectiveConditions.excludeWatched는 boolean이다.
- GENRE: 해석과 현재 문장이 없으므로 최종 수정 > 화면 선택 순서의 값으로 정하고 이전 해석은 사용하지 않는다(이 규칙은 리뷰에서 확인한다). 내부 해석 필드를 요구하지 않는다.

**chat의 전달 규칙**
- `finalOverrides.excludeWatched=false`로 확정된 요청에서는 시청 목록 조회와 전달을 생략한다(watchedContentIds 생략 또는 빈 배열).
- 그 밖의 요청은 문장으로 값이 바뀔 수 있으므로 recommend 호출 전에 본인 actor의 시청 목록을 조회해 전달한다. GENRE는 최종 값이 true일 때만 전달한다.
- 시청 목록이 없는 것(빈 배열·생략)과 조회 실패는 다르다. 조회 실패나 마감 초과를 빈 목록으로 대체해 요청하지 않고, 기존 의존성 오류(503)·마감 오류(504)로 처리한다. 조회 시간도 기존 마감 예산을 소모한다. 사용량 환불 정책은 바꾸지 않는다.

**상한과 오류**
- 두 목록을 중복 제거한 합집합이1000개를 넘으면 일부를 조용히 누락하거나 여러 검색으로 우회하지 않고 400 COMMON_INVALID_INPUT으로 거절한다. 최근 일부만 보내지 않는다.
- **CHAT의 이미 추천한 작품만 예외다(docs#145, chat 구현 뒤 적용).** 대화가 길어져 합집합이 1000개를 넘게 되면 chat은 이 대화에서 추천한 작품을 아래 순서로 담고 나머지 오래된 추천을 뺀다. 오래전에 본 작품이 다시 추천될 수 있지만 요청은 거절하지 않는다. 시청 목록은 줄이지 않는다. 시청 목록만으로 1000개를 넘는 요청은 위 규칙대로 400이다.
  1. 시청 목록에도 있는 추천 작품은 모두 `excludedContentIds`에 남긴다. 같은 ID는 합집합에서 한 번만 세므로 자리를 더 쓰지 않는다. 시청 목록이 이미 1000개여도 남긴다. 그래야 사용자가 "본 것도 포함해 줘"라고 해서 시청 목록이 적용되지 않아도, 같은 대화에서 이미 추천한 작품은 계속 제외된다.
  2. 합집합에 새로 더할 수 있는 자리(1000 − 시청 목록 수)는 시청 목록에 없는 추천 작품을 최근 추천부터 채운다.
- 검사는 chat이 전달하기 전에 계산하고, recommend도 요청 검증 때 같은 방식으로 검사한다. 따라서 전송 시점의 합집합이 상한을 넘으면 해석 결과가 false가 되었을 요청도 거절된다. 이 한계는 의도적으로 수용하며, 문제가 확인되면 별도 설계(예: 초과 표시)로 다룬다.

**적용 순서와 호환**
1. recommend가 새 필드 수용과 최종 조건에 따른 실제 제외 적용(필드 검증, 합집합 상한, 조건 병합, 최초 검색과 D54 제외)을 준비·검증한다.
2. 그다음 chat이 시청 ID를 `watchedContentIds`로 옮겨 전송을 전환한다. 전환 중 구 chat이 `finalOverrides.excludeWatched=true`일 때 시청 ID를 합쳐 보내는 기존 `excludedContentIds` 요청은 확정 제외로 계속 처리한다.
3. 지원하는 조합은 (구 chat, 새 recommend)와 (새 chat, 새 recommend)다. (새 chat, 구 recommend)는 구 recommend가 새 필드를 거절하므로 지원하지 않는다.
4. 해석 프롬프트에 `exclude_watched`를 추가하는 변경은 새 프롬프트 버전과 재평가 뒤에 적용한다. 그 전까지 recommend는 문장으로 시청 제외를 바꾸지 않고 이전 해석 < 화면 선택 < 최종 수정 순서로만 적용한다.
5. 검색이 구현되기 전에는 이 의미 적용 준비를 완료로 표시하지 않는다.

**계약 시험에 포함할 사례**: 시청 제외 켜기·끄기·언급 없음과 우선순위, 시청 작품을 포함해도 직전 추천 작품은 계속 제외(교집합과 최종 false), 최초 검색과 D54 보충의 동일 제외 목록, 빈 목록·각 배열 내부 중복·합집합 999/1000/1001 경계, 조회 실패·마감 초과, 구/신 chat과 새 recommend 조합. 같은 대화 누적 제외(docs#145, chat 구현 뒤): 같은 대화의 두 번째 재추천 요청에 첫 추천과 직전 추천의 작품이 모두 들어감, 다른 대화의 추천은 들어가지 않음, 새 대화의 첫 요청은 빈 목록, 실패했거나 0편인 추천은 목록을 바꾸지 않음, GENRE는 직전 성공 추천 한 번분, 추천 이력과 시청 목록의 합집합이 1000개를 넘으면 시청 목록에 없는 추천은 최근 것부터 자리만큼만 들어가고 시청 목록은 그대로 전달, 시청 목록과 겹치는 추천 작품은 시청 목록이 1000개여도 `excludedContentIds`에 남고 최종 excludeWatched가 false여도 제외됨, 시청 목록만으로 1000개를 넘으면 400.

## 3. Interpretation

객체 자체와 다음6개 속성은 필수다. null은 허용하지 않는다. compact UTF-8 JSON 직렬화 크기 최대32768바이트. 이전 해석과 이번 해석은 같은 타입이다.

| 속성 | 타입·허용값 |
|---|---|
| schemaVersion | literal interpretation-v1 |
| intent | enum recommend, refine, clarify, title_search, out_of_scope |
| filters | Filters (아래 표; {} 가능) |
| semanticQuery | string 최대2000자; recommend/refine과 줄거리 찾기(`RECOMMEND`의 title_search, 5.2절)에서는 nonempty, clarify/out_of_scope와 그 밖의 title_search는 빈 문자열 허용 |
| effectiveConditions | PublicConditions; {} 가능, 이번 요청에 확정 적용한 공개 조건 |
| conditionSources | SourceMap; {} 가능 |

Filters는 다음 속성만 허용한다. 생략된 속성은 조건 없음이다. 명시 null 대신 생략한다. 각 배열은 중복 금지/최대100개다. UUID와 TMDB장르 번호는 서로 다른 타입이다.

| 속성 | 타입·범위 |
|---|---|
| media | enum movie, series, variety, tv; 미지정은 속성 생략 |
| genresAny, genresAll, genresNone | 정수 TMDB genre ID 배열(양수). 실제 지원 ID·화면 매핑은 버전 있는 카탈로그/검색 backend와 대조 |
| runtimeMin, runtimeMax | 정수0~600. 둘 다 있으면 min<=max |
| kidsSafe | boolean |
| ratingMax | enum ALL, 12, 15, 19 (문자열) |
| countries | 대문자 ISO3166-1 alpha-2 코드 문자열 배열; backend 지원 목록 대조 |
| languages | 소문자 2자 원어 코드 문자열 배열(작품 표의 원어 코드 그대로. 대부분 ISO639-1이며 광둥어는 `cn`); backend 지원 목록 대조 |
| countriesNone | (2026-12-08, #160, 구현 전 계약) 질문에서 뺀 나라. `countries`와 같은 형식. 검색 함수 v3의 `filters.countries_none`으로 넘긴다 |
| languagesNone | (2026-12-08, #160, 구현 전 계약) 질문에서 뺀 원어. `languages`와 같은 형식. 검색 함수 v3의 `filters.languages_none`으로 넘긴다 |
| releaseYearMin, releaseYearMax | 정수1~9999; min<=max |
| seasonsMin, seasonsMax, episodesMin, episodesMax | 0 이상 정수; 같은 단위 min<=max |
| people, referenceTitles, excludeTitles | nonempty string 배열; 실제 인물·제목 매칭은 지원 backend에서만 수행. 기준 작품과 제외 제목은 검색 함수가 작품으로 정한다(검색 함수 v2 정의서 3.5절, 2026-12-01). 정한 작품의 UUID는 Interpretation에 넣지 않는다 |
| personRefs | (2026-12-14, #191, 구현 전 계약) `people` 가운데 ID를 아는 인물. `{personId: string, name: string, role?: "DIRECTOR"}` 배열, 1~100개. 속성의 형식은 2절의 `person`과 같다. `role`(2026-12-15, #191, 구현 전 계약)은 감독으로 제안된 인물에만 있다. 아래 규칙을 따른다 |
| scopeNote | enum episode (시즌/회차 자체 추천 미지원); 해당없음은 생략 |

인물 ID 칸 `personRefs` (2026-12-14, #191, 구현 전 계약):

- recommend만 만든다. chat은 값을 고치지 않고 저장했다가 다음 요청의 `previousInterpretation`으로 돌려준다.
- 각 `name`은 같은 해석의 `people`에 같은 글자로 있어야 한다. `personId`와 `name`은 각각 중복하지 않는다. 담을 인물이 없으면 빈 배열 대신 속성을 생략하고 `conditionSources`의 그 키도 지운다.
- 후속 요청에서 유지할지 풀지는 recommend가 정한다.
  - 인물 조건을 유지하면("다른 거 보여줘") 이전 해석의 이름과 ID를 글자 그대로 유지한다. 해석 AI가 이름을 다시 바꿔 써도 이전 값을 쓴다.
  - 인물 조건을 풀면("배우 조건은 빼줘") 이름과 ID를 함께 지운다.
  - 다른 인물로 바꾸면("송강호로 바꿔줘") 이전 ID를 지우고 새 인물은 이름으로만 찾는다.
  - 인물을 더하면 이전 인물의 ID는 유지하고, 더한 인물은 `people`에만 담는다.
- 유지·교체·추가를 가르는 판단은 그 환경의 후속 해석을 따른다. recommend의 `FOLLOWUP_MARKS_ENABLED`가 켜진 환경에서는 이번 질문이 건드리지 않은 인물을 코드가 이전 값 그대로 이어받아 위 네 규칙을 지킨다. 꺼진 환경에서는 해석 AI가 조건 전체를 다시 쓰고 그 결과를 따른다(기존 한계). 인물 조건을 유지하는 질문에서 AI가 이름을 빠뜨리거나 다르게 쓰면 이전 이름과 ID가 함께 사라진다. 미지원 조건 안내나 상한 초과·대상 불명 안내(5.1절) 바로 뒤의 질문에서만 이전 인물을 되돌리는데, 이때는 AI가 다르게 쓴 이름이 `people`에 덧붙고 교체도 추가로 처리되어 이전 인물과 ID가 남는다. 그래서 dev와 prod에서 Agent의 실제 판단을 켜기(`MOCK_MODE=false`) 전에 이 스위치를 켠다. 정해진 응답으로 연결만 확인하는 시험 모드(`MOCK_MODE=true`)는 이 스위치를 기다리지 않는다. 시험 모드는 dev에서만 쓴다.
- 감독 역할 `role`(2026-12-15, #191, 구현 전 계약)은 짝의 일부다. 따로 유지하거나 풀지 않는다.
  - 인물 조건을 유지하면 이름·ID와 함께 `role`도 그대로 유지하고, 다음 검색도 그 인물이 연출한 영화로 좁힌다.
  - 인물 조건을 풀거나 다른 인물로 바꾸거나 새 추천을 시작하면 짝과 함께 `role`도 지운다.
  - 인물을 더하면 감독은 ID와 역할로, 더한 인물은 이름으로 찾고, 어느 한쪽이라도 맞는 작품이 후보가 된다(2절).
  - 인물은 그대로 두고 역할만 바꾸는 요청("출연작도 보여줘")은 지원하지 않는다(알려진 한계). 해석은 역할을 조건으로 다루지 않으므로 감독 조건을 그대로 유지하고, 따로 안내하지 않는다. 출연작을 보려면 새 추천을 시작해야 한다.
  - 위 유지 규칙도 `FOLLOWUP_MARKS_ENABLED`가 켜진 환경에서만 보장한다.
- `conditionSources`의 `filters.personRefs` 값은 `filters.people`과 같은 규칙을 따른다. 이번 요청의 `person`에서 받았으면 `CURRENT_TEXT`, 이전 값을 그대로 유지했으면 `PREVIOUS_INTERPRETATION`이다.

제외 칸 `countriesNone`·`languagesNone` (2026-12-08, #160, 구현 전 계약):

- 사용자가 "일본 건 빼고", "일본어로 된 건 빼 줘"처럼 나라·원어를 빼 달라고 할 때 쓴다. 선호 국가와 달리 사용자 취향으로 따로 저장하지 않는다(#157). 다른 필터처럼 대화의 해석에 담겨 chat이 저장·복원하고, 다음 질문에 `previousInterpretation`으로 이어진다. "일본 건 이제 괜찮아"처럼 풀면 지운다.
- 같은 코드가 포함 칸과 제외 칸에 함께 있으면 안 된다(`countries`와 `countriesNone`, `languages`와 `languagesNone`). 이번 질문이 말한 쪽을 남기고 다른 쪽에서 뺀다. 예: 이전 해석이 `countries: ["JP"]`인데 "일본 건 빼고"라고 하면 `countries`에서 JP를 빼고 `countriesNone: ["JP"]`. 한 질문 안에서 같은 코드가 양쪽에 나오면(예: "일본과 한국 영화 중 일본 건 빼고") 제외 쪽을 따른다: `countries: ["KR"]`, `countriesNone: ["JP"]`. 빼 달라는 말은 포함 목록을 좁히는 정정으로 본다. 이 규칙은 이전 조건 합치기(5.1절 포함)가 모두 끝난 **최종 해석**에 적용하며 recommend가 지킨다. 겹침 해소와 아래의 빈 속성 정리는 5.1절 처리 순서 ②에서 하며, ③ 상한 검사와 검색 호출보다 먼저다.
- 빼고 나서 목록이 비면 그 속성을 생략하고, `conditionSources`의 그 키도 지운다(위의 "명시 null 대신 생략"과 같다). 빈 배열로 남기지 않는다.
- (2026-12-09, recommend#90 후속) `previousChangeNotApplied` 요청(5.1절)에서 모델이 **지금 제외 칸에 하나도 없는** 나라·원어를 풀라고 표시하면(칸이 비어 있는데 칸 전체를 푸는 표시도 같다), 대상 불명으로 보류하지 않고 그 해제만 없던 것으로 본다. 함께 온 다른 변경은 평소대로 판정한다. 풀 대상이 없어 조건은 바뀌지 않으며, 이 해제를 짧은 동의 등 다른 변경의 근거로 세지 않는다. 실제 모델이 포함 나라의 해제를 제외 칸에 잘못 적는 일이 있어서다("독일 작품 말고 튀르키예 작품으로 바꿔줘"에서 제외 칸의 독일 해제, 평가 3회 모두). 고른 코드 가운데 **일부만** 지금 제외 칸에 있으면 무엇을 가리킨 것인지 정할 수 없으므로 5.1절대로 이번 변경 전체를 보류한다. 같은 코드를 풀면서 더하는 표시도 보류한다.
- 원어 값은 작품 표의 원어 코드를 그대로 쓴다(`languages`와 같음). 광둥어는 `cn`이다(검색 가능 작품 434편, 나종원 님 실측, 11/27 복원본). 그래서 "중국어 빼 줘"를 `zh`만으로 옮기면 광둥어 작품이 남는다. 어떤 코드를 넣을지는 recommend의 해석이 정한다.
- 검색 함수가 이 필터를 지원하지 않는 환경(v2, 또는 `capabilities.filters`에 이름이 없는 v3)에서는 recommend가 제외를 검색에 넘기지 않고 검색하며, 안내하지 않는다. 해석의 제외 칸은 그대로 두어 다음 질문에 이어진다. 이 경우 그 요청의 결과에는 제외가 반영되지 않는다(알려진 한계). 정상 배포 순서(아래 ③)에서는 필터가 지원된 뒤에 넘기므로 전환 중이나 되돌렸을 때만 생긴다. 안내가 필요해지면 docs PR을 먼저 올린다.
- **배포 순서**: ① chat이 해석의 두 칸을 받고 저장·복원하도록 배포 → ② recommend가 두 칸을 받고(`previousInterpretation`) 담는 버전을 함께 배포 → ③ 그 환경의 검색 함수가 필터를 지원하면 recommend가 검색에 넘긴다. chat과 recommend는 해석의 모르는 칸을 거절하므로, 받는 쪽이 먼저 배포되지 않으면 채팅 추천이 실패한다. 이 순서를 바꾸지 않는다. **되돌릴 때**: 두 칸이 대화에 저장되기 시작한 뒤에는 chat·recommend를 두 칸을 받는 버전 아래로 내리지 않는다. 내리면 그 대화의 다음 요청이 거절된다.

SourceMap은 위 Filters 및 PublicConditions의 각 필드에 대해 출처를 기록하는 object다. 키는 `filters.<허용 속성>` 또는 `effectiveConditions.<허용 속성>`만 가능하며 실제 결과에 존재하는 속성만 기록한다. 값은 enum FINAL_OVERRIDE, CURRENT_TEXT, SCREEN_SELECTION, PREVIOUS_INTERPRETATION, POLICY다. 조건 충돌 우선순위는 FINAL_OVERRIDE > CURRENT_TEXT > SCREEN_SELECTION > PREVIOUS_INTERPRETATION. POLICY는 우선순위 경쟁 값이 아니라 항상 성인물 제외·TV runtime 예외 같은 코드 정책에만 사용한다. 해제한 조건의 출처는 실행 metadata에 별도 보존한다.

series/variety이면 runtimeMin/runtimeMax 및 effectiveConditions의 시간 속성을 제거하고 metadata.ignoredConditions에 제거한 필드 이름과 TV_RUNTIME_UNAVAILABLE 사유를 기록한다. 삭제하지 않은 것처럼 SourceMap을 남기지 않는다. 이 예외가 나머지 조건을 해제하지 않는다.

작품 종류가 TV(series·variety·tv)이면 recommend는 장르 필터(`genresAny`·`genresAll`)에서 TMDB TV 장르 번호에 없는 번호를 빼고 검색 함수에 넘긴다(2026-12-17, #219). TV 장르 체계에는 스릴러·공포·로맨스·역사·음악·TV 영화가 없어서, 영화 번호로 거르면 맞는 작품이 거의 없거나 0편이다(예: "범죄 스릴러" 드라마). 사용자가 말한 장르는 검색 문장(`semanticQuery`)에 남아 의미로 찾는다. 해석의 필터와 `conditionSources`는 바꾸지 않으므로 다음 질문에 그대로 이어지고, 영화로 바꾸면 다시 장르로 거른다. 빼고 나서 목록이 비면 그 필터 없이 검색한다. 안내하지 않으며 `ignoredConditions`에도 남기지 않는다. `genresNone`은 그대로 넘긴다(TV에 없는 장르를 빼는 조건은 결과를 바꾸지 않는다). 작품 종류가 정해지지 않은 요청은 영화·TV를 함께 찾으므로 그대로 넘기며, 이때 TV 작품은 그 장르 조건에서 빠진다(알려진 한계).

## 4. 결과 item

RecommendationItem은 contentId(UUID), reason(nonempty string) 두 속성을 가지며 모두 필수다. 반환 item은 최대3개, contentId는 서로 달라야 한다. 외부 ID(content_key)/영화번호를 UUID contentId로 반환하지 않는다. reason은 제공된 작품 사실만 쓰며, 형식 검사는 사실 충실도 검증을 대체하지 않는다.

### 4.1 evidence 제거와 전환

예전 item에는 evidence(추천 이유에 쓴 정보 이름의 enum 배열)가 필수로 있었다. 화면과 chat 어디에도 쓰이지 않아 제거한다. 화면의 "AI 추천 근거" 칸은 지금처럼 reason을 보여 준다(화면 변경 없음).

- recommend는 evidence를 보내지 않는다. recommend가 만드는 item에는 이 속성이 없어야 하며, recommend의 응답 검증은 예전 형식이라도 evidence가 있으면 실패로 본다.
- chat은 전환 중에도, 전환 뒤에도 evidence를 **선택 속성**으로 허용한다. 생략할 수 있고, 있으면 예전 형식(허용값 `overview`·`tags`·`situations`·`genres`·`runtime`·`cast`, 1~6개, 중복 금지)이어야 하며 값은 카드·저장에 쓰지 않고 버린다. 1절의 "명시된 속성만 허용"은 그대로이므로 선택 속성으로 남겨 두어야 예전 recommend 응답을 거절하지 않는다.
- 적용 순서: ① chat이 evidence 생략을 허용하는 버전을 배포한다. ② **세 환경(EKS·EC2 dev·kind) 모두에서** 트래픽을 받는 chat 인스턴스가 전부 ①로 바뀌었고, evidence가 있는 응답과 없는 응답을 모두 처리하는 것을 확인한다. ③ 세 환경 확인이 끝난 뒤에만 recommend의 evidence 제거 버전을 병합·배포한다(병합하면 이미지가 게시되므로 병합도 이 조건을 따른다). 환경 하나만 확인된 상태에서 그 환경부터 바꾸지 않는다.
- 되돌리기: recommend는 언제든 이전 이미지로 되돌려도 된다(chat이 둘 다 허용). chat을 ① 이전으로 되돌려야 하면, 그 환경에서 recommend를 먼저 evidence를 보내는 이전 이미지로 되돌리고, evidence를 빼는 recommend 인스턴스가 더 이상 트래픽을 받지 않으며 예전 형식 응답이 검증을 통과하는 것을 확인한 뒤에 chat을 되돌린다. 롤링 교체 중에는 두 버전이 함께 트래픽을 받으므로 이미지 순서만으로는 충분하지 않다.
- chat에서 선택 속성 자체를 지우는 것은 별도 계약 변경으로 한다.

## 5. 응답 종류별 필수/null

아래10개 필드는 **모든 응답에서 반드시 존재**한다. interpretation은 해석 성공 결과를 뜻하며 해석 자체 실패는 성공 응답을 반환하지 않는다.

| 필드 | RECOMMEND | CLARIFY | OUT_OF_SCOPE | CONDITION_NOTICE |
|---|---|---|---|---|
| contractVersion | literal recommend-rag-v1 | 동일 | 동일 | 동일 |
| responseType | literal RECOMMEND | literal CLARIFY | literal OUT_OF_SCOPE | literal CONDITION_NOTICE |
| recommendations | item 배열0~3개, null 금지 | null | null | null |
| notice | 0~2편 nonempty; 3편 null 또는 정책 안내 nonempty | nonempty 되묻기 | null (chat 고정안내) | null (chat이 messageCode로 고정 문구 조립) |
| messageCode | 0편 M1; 1~3편 null 또는 안전대체 M5 | null | M3 또는 TITLE_SEARCH_UNAVAILABLE | 5.1절의 코드 중 하나(미지원 조건 네 코드, `CONDITION_LIMIT_EXCEEDED`, `CONDITION_TARGET_UNSPECIFIED`), 필수 |
| aiGenerated | boolean; 고정대체 이유 하나라도 있으면 false | true (해석AI 되묻기) | false | false |
| shortage | item<3이면 true, 3이면 false | false | false | false |
| suggestedGenres | UUID[]; 계산 안 됐으면 []; null 금지 | [] | [] | [] |
| interpretation | Interpretation, intent recommend/refine, 또는 줄거리 찾기의 title_search(5.2절) | Interpretation, intent clarify | Interpretation, intent out_of_scope 또는 title_search | Interpretation, intent recommend/refine 또는 줄거리 찾기의 title_search(5.2절). 조건 병합과 기존 정책 적용이 끝난 해석을 담고, 적용하지 않은 사유는 metadata.ignoredConditions에 둔다. 남아 있는 미지원 조건은 해석에 보존한다. `CONDITION_LIMIT_EXCEEDED`·`CONDITION_TARGET_UNSPECIFIED`는 이번 변경을 적용하지 않으므로 요청의 `previousInterpretation`과 같은 해석을 담고 `metadata.ignoredConditions`는 빈 배열이다(5.1절) |
| metadata | Metadata | Metadata | Metadata | Metadata |

CONDITION_NOTICE는 지원하지 않는 조건, 조건 개수·크기 상한 초과, 대상이 분명하지 않은 해제 요청 때문에 검색·작품 선택·이유 생성 없이 안내로 끝낸 정상 응답이다(HTTP 200). 검색을 거친 0건(RECOMMEND 0편, M1)과 다르며, requestKind=GENRE에서는 나오지 않는다. 자세한 규칙은 5.1절이다.

TITLE_SEARCH responseType은 후속 예약이며 현행 응답에는 허용하지 않는다. intent=title_search는 OUT_OF_SCOPE + TITLE_SEARCH_UNAVAILABLE로 구분하며 검색0건(M1)으로 바꾸지 않는다. 예외는 줄거리 설명으로 찾는 경우이며(5.2절, 스위치), 이때는 검색을 거친 RECOMMEND다. 0편도 정상 검색을 거친 RECOMMEND이며 해석 실패와 다르다.

Metadata는 resultCount(정수0~3, RECOMMEND item 수와 일치/그외0), promptVersions(object: interpret/generate/backfill 각 nonempty string 또는 null), modelVersion(nonempty string), mappingVersion/policyVersion(nonempty string 또는 null), embeddingProfile(object 또는 null), mock(boolean), execution(object), ignoredConditions(array)를 필수로 가진다. 실행하지 않은 단계의 promptVersions는 null. 검색하지 않은 CLARIFY/OUT_OF_SCOPE/CONDITION_NOTICE의 mapping/policy/profile은 null이며, CONDITION_NOTICE의 execution에는 실행한 interpret만 넣는다(실행하지 않은 단계를 null 값으로 넣지 않는다).

execution은 단계별 운영 계측을 위한 확장 metadata이며 추천 판단 입력으로 재전달하지 않는다. 허용 단계 이름은 interpret/embedding/search/generate/backfill 다섯 개뿐이며 다른 이름은 허용하지 않는다. 재정렬·유명작 검색은 search에 포함한다. 새 단계 추가는 공통 계약 변경과 chat/recommend 검증기 동기화 후 적용한다. 각 단계의 attempts는0~4 정수, latencyMs는0 이상 수 또는 null, inputTokens/outputTokens/estimatedCostUsd는0 이상 수 또는 null이다. 응답·프롬프트 원문/키/계정ID는 담지 않는다. ignoredConditions의 각 항목은 {field: nonempty string, reason: literal TV_RUNTIME_UNAVAILABLE}이다. embeddingProfile은 기존 DB 검색 profile 계약과 일치해야 하며 임의의 {}를 준비 완료로 해석하지 않는다.

## 5.1 미지원 조건 안내 (CONDITION_NOTICE)

**적용 범위:** CHAT 요청에서 해석 intent가 recommend 또는 refine일 때 검색 직전에만 적용한다. CLARIFY·OUT_OF_SCOPE·title_search는 기존 분기를 먼저 따르며(title_search는 referenceTitles가 있어도 TITLE_SEARCH_UNAVAILABLE. 줄거리 찾기로 검색하는 title_search는 5.2절이며 이 절의 검색 전 판정을 recommend·refine과 같이 받는다), 정상 비검색 응답으로 끝나므로 이 절의 새 상한·미지원 안내 판정을 하지 않는다. 다만 기존 해석 검증(예: 고유 제목 101개나 해석 크기 초과 시 502)은 그대로 먼저 적용되고, 아래 `previousChangeNotApplied`의 대상 불명 예외도 유지한다. 유효한 `previousConditionNoticeCode`가 있는 후속 요청에서, 직전 CONDITION_NOTICE를 이어가는 조건 변경 없는 응답(예: "응", "다른 3편 추천해 줘")은 이전 조건을 유지한 refine으로 본다. 코드가 없으면 이 특수 처리를 하지 않고 기존 해석 분기를 따른다. `previousChangeNotApplied`가 있는 요청은 아래 "상한 초과와 대상 불명 안내"를 따르며, 이 요청에서는 짧은 동의나 대상이 분명하지 않은 해제에 한해 해석 intent가 `clarify`여도 `CONDITION_TARGET_UNSPECIFIED`가 먼저다. 해제 표현이 없는 일반 조건 추가는 대상 불명 응답만 내지 않고 아래의 보존·병합 규칙을 따른다. 명시적 재시작·제목 찾기·서비스 밖 요청은 기존 분기를 따른다.

**처리 순서:** ① 조건 병합 → ② 기존 정책 적용(series/variety의 시간 조건 제거, SourceMap 정리, ignoredConditions 기록)과 중복 제거 → ③ 상한 검사(아래 "상한 초과와 대상 불명 안내") → ④ 미지원 조건 판정 → ⑤ 해당하면 CONDITION_NOTICE로 종료, 아니면 검색한다. 조건을 임의로 빼고 검색하지 않는다. 예외는 제외 칸 `countriesNone`·`languagesNone`뿐이다: 그 환경의 검색 함수가 해당 필터를 지원하지 않으면 ④의 미지원 조건으로 보지 않고, 해석과 `conditionSources`에는 그대로 둔 채 검색 입력에서만 뺀다(안내 없음, 3절). 같은 요청에 다른 미지원 조건이 남아 있으면 그 조건의 기존 안내를 그대로 따른다. 병합·정리 단계에서 목록을 100개로 자르거나 새 값을 덜어내지 않으며, 값을 잃지 않은 최종 조건으로 ③을 판정한다. 상한 검사와 값 보존은 이전 해석이 없거나 `clarify`인 경우에도 적용한다. 다만 `CONDITION_LIMIT_EXCEEDED` 안내는 유효한 recommend/refine 이전 해석이 있는 CHAT에서 현재 최종 intent가 recommend 또는 refine일 때만 반환한다. `previousChangeNotApplied`가 있는 요청의 대상 불명 판정은 새 조건 적용과 ③ 상한 검사보다 먼저 한다.

**코드와 고정 문구:** 문구는 chat이 messageCode로 조립한다. recommend는 notice 필드를 null로 보낸다.

| messageCode | 언제 | 고정 문구 |
|---|---|---|
| `REFERENCE_TITLE_UNSUPPORTED` | 기준 작품(referenceTitles)이 최종 조건에 남았고, 그 환경에서 기준 작품 검색을 쓸 수 없음(아래 "기준 작품과 제목 제외의 전환") | 지금은 특정 작품과 비슷한 작품을 찾기 어려워요. 비슷한 작품을 찾는 조건을 빼고, 원하는 장르나 분위기를 알려 주세요. |
| `EXCLUDE_TITLE_UNSUPPORTED` | 제목으로 지정한 제외 작품(excludeTitles)이 남았고, 그 환경에서 제목 제외를 쓸 수 없음(아래 "기준 작품과 제목 제외의 전환") | 지금은 작품 제목으로 제외할 수 없어요. 제목으로 제외하는 조건을 빼고 다시 요청해 주세요. |
| `EPISODE_TARGET_UNSUPPORTED` | 특정 회차 지정(scopeNote=episode) | 지금은 특정 회차를 골라 추천할 수 없어요. 회차 조건을 빼고 시리즈나 예능 프로그램 단위로 다시 요청해 주세요. |
| `TV_RUNTIME_UNSUPPORTED` | media=tv이고 시간 조건이 있음 | TV는 러닝타임을 확인할 수 없어요. 시간 조건을 빼고 다시 요청해 주세요. |

- 한 요청에 여러 조건이 걸리면 하나만 안내한다. 우선순위는 특정 회차 > 기준 작품 > 제목 제외 > TV 시간 조건이다. 기준 작품 검색과 제목 제외를 쓰는 환경에서는 두 조건이 미지원 조건이 아니므로 건너뛰고 특정 회차 > TV 시간 조건으로 판정한다(아래 "기준 작품과 제목 제외의 전환"). 나머지 조건은 interpretation에 저장하고, 후속 요청의 조건 복원은 아래 이전 해석 복원 규칙을 따른다.
- 모든 문구는 사용자가 조건을 바꿔 다시 요청하게 안내한다. 응답은 "응" 같은 짧은 동의를 기다리지 않으며, 짧은 동의로 시간 조건만 해제하는 흐름은 이 계약에 포함하지 않는다.
- ignoredConditions에 항목이 있으면(예: series/variety의 시간 조건 제거) chat은 코드별 고정 문구 뒤에 적용된 정책 안내를 덧붙인다(정본 오케스트레이션 4절의 기존 안내 의무). notice 필수 검사("ignoredConditions가 있으면 notice 필수")는 CONDITION_NOTICE에는 적용하지 않고, RECOMMEND·CLARIFY의 검사는 그대로다.
- **이전 해석 복원:** CONDITION_NOTICE의 전체 해석과 messageCode를 저장한다(저장 위치는 구현 PR에서 정한다). 후속 요청에서 chat은 기존 복원 규칙으로 선택한 메시지의 해석을 `previousInterpretation`으로 전달한다. 선택한 메시지가 같은 대화에서 가장 최근에 완료된 assistant 응답이고 `CONDITION_NOTICE`일 때만 같은 메시지에서 조회한 `previousConditionNoticeCode`도 전달한다(2절). 복원할 때 안내한 조건도 그대로 이어받으며, 사용자가 해제하라고 **명시한 조건만** 제거한다. 코드가 있어야 직전 응답이 안내였고 어떤 조건을 안내했는지 알 수 있으므로, 해석만으로 안내 여부를 추정하지 않는다(미지원 조건이 든 해석이 `CLARIFY` 등 안내가 아닌 응답에도 남을 수 있다). 아래 후속 요청 규칙은 **유효한 `previousConditionNoticeCode`가 있는 요청**에만 적용하며, 코드가 없으면 기존 해석 분기를 따른다. 현재 요청의 최종 recommend/refine 판정에서 미지원 조건이 남으면 일반 규칙(처리 순서)으로 새 안내를 낼 수 있다.
  - **조건 변경이 없는 후속 요청**("다른 3편 추천해 줘", "응" 등)은 이전 조건을 유지한다. 미지원 조건이 남아 있으면 검색 없이 해당 코드의 같은 안내를 다시 보낸다. 사용자가 제외하려던 작품이 의사와 다르게 후보에 들어오는 일을 막기 위해서다.
  - **사용자가 조건을 빼겠다고 명시한 경우**(예: "제목으로 제외하는 조건은 빼줘"), recommend가 조건을 병합할 때 **해당 조건과 대응하는 conditionSources, 이전 semanticQuery에 남은 같은 표현만** 제거한 뒤 남은 조건을 다시 판정한다. 남은 미지원 조건이 있으면 다음 조건을 안내하고(우선순위는 위와 같다), 없으면 검색을 진행한다.
  - **"그 조건은 빼줘"처럼 대상을 말하지 않은 경우**, `previousConditionNoticeCode`가 가리키는 조건 유형만 해제한다. 예를 들어 제목 제외와 TV 시간 조건이 함께 남고 직전 안내가 제목 제외였다면 제목 제외만 풀고 TV 시간 조건은 유지해 다시 판정한다. 대상을 특정할 수 없으면 조건을 임의로 풀지 않고 유지한다. 이때 미지원 조건이 남아 있으면 현재 남은 조건에 대한 코드별 고정 안내를 표시해 사용자가 요청을 구체화하게 하며, 이 안내는 어느 조건을 뺄지 묻는 질문이 아니다(고정 문구이고 notice는 null). 사용자가 종류나 값을 직접 말하면 그 범위만 해제한다.
  - 지원 조건과 확정 제외 목록(`excludedContentIds`)은 기존 규칙대로 유지한다. 사용자가 해제한 조건을 새 요청에서 다시 명시하면 다시 판정한다.
  - **현재 요청의 병합·정책 적용 뒤 미지원 조건이 하나도 남지 않으면** 직전 코드는 쓰지 않고 일반 규칙(처리 순서)으로 검색을 진행한다. 예를 들어 직전에 `TV_RUNTIME_UNSUPPORTED`를 안내한 뒤 사용자가 매체를 드라마로 바꿔 시간 조건이 정책으로 제거되면, 정책 안내를 붙여 검색한다. 직전 코드로 안내를 다시 보내는 것은 그 코드의 조건이 현재 최종 조건에 남아 있을 때만이다(그렇지 않은 안내는 chat 검증에서 거절된다). 해제 의사가 없는 요청("응")은 조건이 그대로 남아 같은 안내가 반복된다.
  - `TV_RUNTIME_UNSUPPORTED`의 시간 조건도 같은 규칙이다. media=tv와 시간 조건을 유지하고, 사용자가 시간 조건을 빼겠다고 명시하면 이전 시간 경계와 대응 conditionSources를 다시 쓰지 않는다. 짧은 동의("응")만으로는 해제하지 않으며 검색 없이 같은 안내를 다시 표시한다. 새 요청에서 시간을 다시 정하면 그 값으로 다시 판정하고, 현재 요청의 finalOverrides에 시간이 있으면 기존 우선순위대로 적용한다.
- 두 새 안내(`CONDITION_LIMIT_EXCEEDED`, `CONDITION_TARGET_UNSPECIFIED`)도 해석과 messageCode를 저장하고, 다음 요청에서는 위 2절의 S·R 규칙으로 복원한다. 후속 요청에서 "응"은 `CONDITION_TARGET_UNSPECIFIED`, 대상을 명시한 해제는 그 조건만 제거, 상한을 계속 넘기는 요청은 매번 `CONDITION_LIMIT_EXCEEDED`다.
- 안내 응답의 저장: 추천 객체는 만들지 않으며(cards=null) assistant 메시지·executionVersions·대화 완료는 저장한다. 새 SSE 이벤트는 추가하지 않는다. 직전에 비어 있지 않은 추천이 있었다면 그 제외 목록을 이 응답이 덮어쓰지 않는다.

**상한 초과와 대상 불명 안내:** 아래 두 코드는 미지원 조건이 아니므로 `previousConditionNoticeCode`의 enum에 넣지 않는다. 응답 형태는 같다: 검색·작품 선택·이유 생성 없이 HTTP 200, `notice`는 null(chat이 messageCode로 고정 문구 조립), `ignoredConditions`는 빈 배열, `interpretation`은 요청의 `previousInterpretation`과 같다(5절의 "이번 요청의 성공한 최종 해석"에 대한 예외). 실행 기록에는 모델 해석을 한 번 실행한 `interpret`가 필수이고 이 단계 검사는 다른 CONDITION_NOTICE와 같다.

| messageCode | 언제 | 고정 문구 |
|---|---|---|
| `CONDITION_LIMIT_EXCEEDED` | 유효한 recommend/refine 이전 해석(줄거리 찾기 해석 포함, 5.2절)이 있는 CHAT에서 현재 요청의 최종 intent가 recommend 또는 refine(줄거리 찾기 포함)이고, 병합·정책 적용·중복 제거를 마친 최종 조건이 해석 안 목록 각각 100개 또는 해석 전체 32,768바이트(compact UTF-8 JSON)를 넘음 | 조건이 너무 많거나 길어서 이번 요청을 적용하지 못했어요. 조건을 줄이거나 짧게 적어 다시 요청해 주세요. |
| `CONDITION_TARGET_UNSPECIFIED` | 요청에 `previousChangeNotApplied=true`가 있고, 요청이 짧은 동의("응")이거나 해제를 요청했으나 대상이 분명하지 않음("그 조건은 빼줘", "그 조건은 빼고 코미디로 추천해 줘") | 줄이거나 빼려는 조건을 구체적으로 알려 주세요. |

- `CONDITION_LIMIT_EXCEEDED`가 나오면 이번 조건 변경을 적용하지 않고 마지막으로 적용된 상태를 유지한다. 네 미지원 코드보다 앞선다. 요청 본문 자체의 상한 위반(요청의 `previousInterpretation`이 32,768바이트 초과, 제외·시청 UUID 합집합 1,000개 초과 등)은 이 안내가 아니라 `400 COMMON_INVALID_INPUT`이다. 모델의 형식 오류와 상한과 무관한 해석 검증 오류는 기존 분기를 따른다.
- `CONDITION_TARGET_UNSPECIFIED`는 이번 변경 전체를 보류한다. 대상이 분명하지 않은 해제와 새 조건이 함께 와도 새 조건을 적용하지 않고 병합 결과의 상한도 검사하지 않는다. 대상을 가리키는지의 판정은 위 후속 요청 규칙과 같다.
- `previousChangeNotApplied`가 있는 요청은 이전 해석의 조건을 미지원 조건뿐 아니라 지원 조건과 확정 제외 목록(`excludedContentIds`)까지 모두 보존한다. 사용자가 명시적으로 지정한 조건만 대응 conditionSources·이전 semanticQuery의 같은 표현과 함께 제거하며, 모델이 지원 조건을 누락해도 이전 값을 유지한다. 해제와 새 조건이 함께 있고 대상이 분명하면 둘을 적용한 뒤 상한과 미지원 조건을 다시 판정한다. 조건 추가만 있으면 병합 뒤 다시 판정한다. 모든 미지원 조건이 사라지면 일반 규칙으로 검색한다.
- **`previousChangeNotApplied` 요청의 해제·변경 판정(2026-12-07 다시 정함, docs#144).** recommend#53에서 문장 해석을 프롬프트가 "바뀐 조건"만 표시하는 방식으로 정했으므로(recommend#85), recommend#56 구현 때 좁게 둔 동작을 위 원칙으로 되돌린다.
  - **대상이 분명한 해제는 조건의 종류와 관계없이 적용한다.** 미지원 조건 종류(제목 제외·기준 작품·특정 회차 등)와 장르 이름·저장된 인물 이름에 더해, **지원 조건을 이름으로 푸는 말**("연도·국가·등급 조건은 빼줘", "시간 제한은 빼줘")도 그 조건만 푼다. TV 시간 조건을 푸는 말도 `previousConditionNoticeCode` 요청과 같이 시간만 푼다.
  - **대상이 분명한 해제와 새 조건이 함께 오면 둘 다 적용한다**("시간 제한은 빼고 코미디로"). 그 뒤 상한과 미지원 조건을 다시 판정한다.
  - **사용자가 값을 바꾸겠다고 말한 조건은 새 값으로 바꾼다**("2010년 이후를 2020년 이후로 바꿔줘", "한국 말고 미국으로"). 말하지 않은 조건은 모델이 다르게 내도 이전 값을 유지한다.
  - **결과에서 빼 달라는 말은 조건 해제가 아니다.** 뺄 대상을 말했으면 제외 조건을 더한다. 조건을 풀라는 말인지 결과에서 빼라는 말인지, 또는 무엇을 가리키는지 정할 수 없으면 이번 변경 전체를 보류한다.
  - **바꾸지 않는 것.** 짧은 동의("응")와 지시어만 있는 해제("그 조건은 빼줘", "그 조건은 빼고 코미디로 추천해 줘")는 지금처럼 `CONDITION_TARGET_UNSPECIFIED`로 이번 변경 전체를 보류한다. 이 요청의 직전 응답은 특정 조건을 지목한 안내가 아니어서 지시어가 가리키는 대상을 정할 수 없다.
  - **확실하지 않으면 풀지 않는다.** 해제 대상과 바꿀 값을 판정하는 방법은 구현에 맡긴다. 판정이 서지 않거나 서로 어긋나면 조건을 임의로 풀거나 바꾸지 않고 이번 변경 전체를 보류한다. 예외: 지금 제외 칸에 하나도 없는 나라·원어의 해제는 보류하지 않고 그 해제만 없던 것으로 본다(3절 제외 칸).
  - **적용 시점.** 위 판정은 recommend가 구현해 배포한 뒤부터 적용한다. 그 전까지 recommend는 아래 "구현 전 동작"으로 답한다. 요청·응답의 필드와 안내 코드는 바뀌지 않는다.
- **구현 전 동작(recommend#56 구현, 위 판정을 recommend가 구현할 때까지).** 구현은 문장을 낱말 규칙으로 읽어 해제 대상을 판정하므로 `previousChangeNotApplied`가 있는 요청에서 아래처럼 좁게 동작한다. 위 판정을 구현하면 이 항목을 지운다.
  - **인정하는 해제 대상:** 이전 해석에 남아 있는 미지원 조건 종류(제목 제외·기준 작품·특정 회차 등)와 장르 이름·저장된 인물 이름. 이 밖의 말, 곧 **지원 조건을 이름으로 푸는 말**(예: "시간 제한은 빼고 코미디로", "연도·국가·등급 조건은 빼줘")과 지시어("그 조건은 빼줘")는 대상이 분명해 보여도 이번 변경 전체를 `CONDITION_TARGET_UNSPECIFIED`로 보류한다. TV 시간 조건을 푸는 말도 이 요청에서는 보류한다(`previousConditionNoticeCode` 요청의 TV 시간 해제는 기존대로 시간만 풀고 검색한다).
  - **이미 있던 매체·등급·연도 같은 조건의 값은 모델이 바꿔도 이전 값을 유지한다.** 사용자가 값을 바꾸려는 말인지 모델의 임의 변경인지 conditionSources로 가를 수 없어서다. 국가·언어 목록은 이전 값에 새 값을 합치고(이번 질문이 제외 칸 `countriesNone`·`languagesNone`에 넣은 코드는 다시 합치지 않는다, 3절), 새로 더한 조건은 적용한다. 시간 경계만 모델이 낸 값을 받는다(화면 선택·최종 수정의 시간이 이전 값보다 우선).
  - **알려진 한계:** 해제 동사 하나에 대상이 여럿이면 대상 위치로 판정해 일부가 빠질 수 있다. 값을 바꾸겠다는 말("2010년 이후를 2020년 이후로 바꿔줘", "한국 말고 미국으로")은 적용되지 않거나 이전 값이 남는다. "두 편 더 빼줘"처럼 제외를 더하는 뜻의 "빼줘"도 해제어로 읽어 대상 불명 안내가 나간다. 러닝타임 보존과 해제한 장르가 의미 검색 문장에 남는 사례도 여기에 든다.
- 응답이 이전 해석과 같지 않거나 이전 해석이 없거나, 요청에 필드가 없는데 `CONDITION_TARGET_UNSPECIFIED`가 오는 등 요청과 맞지 않으면 chat과 recommend 모두 적용 상태를 저장하기 전에 거절한다. 두 코드의 검증은 위 네 코드의 "해석에서 계산한 최우선 코드와 같아야 한다" 검사와 별도 분기이며, 해석 동등성은 필드 순서와 무관하게 비교하되 누락과 명시한 빈 배열을 구분한다.
- 유효한 이전 추천·수정 해석이 없는 경우(예: 이전 해석 없음, 이전 intent가 `clarify`)에 이번 요청의 해석 자체가 상한을 넘으면 값을 자르거나 검색을 호출하지 않고 검색 전에 `502`로 종료한다. 이 경우의 사용자 안내 계약은 아직 정하지 않았으며 정해질 때까지 이 동작을 유지한다. 요청 본문 자체의 상한 위반은 기존 `400 COMMON_INVALID_INPUT`을 유지한다.

**기준 작품과 제목 제외의 전환 (2026-12-01, 구현 전):** 검색 함수가 기준 작품과 제목 제외를 받게 된다(검색 함수 v2 정의서 3.5절, ureka-content 이슈 #56). 응답 종류, 필드, 코드, 문구는 바꾸지 않는다. 바뀌는 것은 두 코드가 나오는 조건과 chat의 코드 대조다.

- recommend는 스위치(기본 꺼짐)로 켠다. 꺼져 있거나 그 환경의 DB가 3.5절을 지원하지 않으면 지금처럼 `REFERENCE_TITLE_UNSUPPORTED`·`EXCLUDE_TITLE_UNSUPPORTED`로 끝낸다. 켜져 있으면 두 조건을 검색 함수에 넘기고 이 두 코드를 내지 않는다.
- **보낼 수 없는 제목:** 켜져 있어도 `referenceTitles`가 4개 이상이거나 두 목록의 제목 하나라도 200자를 넘으면, 그 요청은 꺼진 것과 같게 처리한다. 두 조건을 모두 넘기지 않고 지금처럼 위 두 코드로 끝낸다. 제목을 잘라 내거나 한 종류만 넘기지 않는다(빼 달라는 작품이 추천되거나, 안내 코드가 아래 ①·② 어느 쪽과도 달라지기 때문이다). 검색 함수 입력 전체가 64KB를 넘으면 지금처럼 검색 전에 `503 COMMON_SERVICE_UNAVAILABLE`로 끝내며, 이 경우의 사용자 안내는 후속으로 정한다.
- **안내 코드의 대조:** 지금은 아래 세 곳이 CONDITION_NOTICE의 코드가 "해석에서 계산한 최우선 코드"와 같은지 확인한다. 해석에 referenceTitles나 excludeTitles가 있으면 세 곳 모두 그 코드를 기대한다. 켠 뒤에는 "기준 작품 + media=tv + 시간 조건" 같은 요청에서 recommend가 `TV_RUNTIME_UNSUPPORTED`를 만들므로, 한 곳이라도 지금 방식이면 그 안내가 사용자에게 가지 못하거나 다음 요청이 거절된다.

  | 대조하는 곳 | 지금 하는 일 | 전환 기간 |
  |---|---|---|
  | recommend 송신 검증 | 응답을 내보내기 직전에 응답의 코드를 응답 해석에서 계산한 코드와 대조한다. 다르면 503 | **그 요청에서 고른 쪽**(아래 ① 또는 ②)과 같아야 한다 |
  | chat 수신 검증 | 받은 응답의 코드를 응답 해석에서 계산한 코드와 대조한다. 다르면 거절 | ①·② 중 하나와 같으면 받는다 |
  | recommend 후속 요청 검증(2절) | `previousConditionNoticeCode`를 저장된 이전 해석에서 계산한 코드와 대조한다. 다르면 400 | ①·② 중 하나와 같으면 받는다 |

  ① 지금의 우선순위로 계산한 코드, ② 기준 작품과 제목 제외를 건너뛰고 계산한 코드. 어느 쪽과도 다르면 지금처럼 거절한다. 송신 검증만 한쪽으로 좁히는 것은 recommend가 그 요청을 어떻게 처리했는지 알기 때문이다. 받는 쪽(chat, 다음 요청의 recommend)은 그 요청이 어느 쪽이었는지 알 수 없으므로 둘 다 받는다.
  - 스위치 상태와 관계없이 둘 다 받는다. 켠 상태에서 저장된 안내(②)는 끈 뒤에도, 끈 상태에서 저장된 안내(①)는 켠 뒤에도 다음 요청에 쓰인다.
  - recommend가 내는 코드는 항상 ① 또는 ②다: 꺼져 있거나 그 요청의 제목을 보낼 수 없으면 ①, 켜져 있고 보낼 수 있으면 ②.
  - 저장된 코드가 있는 후속 요청의 처리는 지금 규칙 그대로다(`TV_RUNTIME_UNSUPPORTED`에 대한 시간 해제는 시간만 풀고 다시 판정한다). "그 조건은 빼줘" 같은 지시어 해제는 **저장된 코드의 종류**를 푼다. 코드가 ①로 만들어졌든 ②로 만들어졌든 사용자가 안내받은 조건이 그 코드이기 때문이다. 다시 판정할 때 무엇이 미지원 조건인지는 **그 요청을 처리하는 시점**의 스위치와 DB 지원 여부로 정한다. 예: 켠 상태의 `TV_RUNTIME_UNSUPPORTED` 안내 뒤 스위치를 끄고 사용자가 시간 조건을 풀면, 기준 작품이 다시 미지원이 되어 `REFERENCE_TITLE_UNSUPPORTED`로 끝난다. 끈 상태의 `REFERENCE_TITLE_UNSUPPORTED` 안내 뒤 스위치를 켜면, 다른 미지원 조건이 없을 때 기준 작품으로 검색한다.
  - `previousChangeNotApplied` 요청의 해제 판정(위, 구현 전 동작 포함)에서 제목 제외·기준 작품을 푸는 말은 켠 뒤에도 인정하는 해제 대상으로 둔다(지금과 같은 동작). 켠 뒤에는 두 조건이 미지원이 아니지만, 이름으로 지정해 푸는 말이 분명하고 저장된 값 전체를 지우는 동작이 지금과 같기 때문이다.
  - 계약 시험(chat·recommend 구현에서 둔다): ①과 ②로 만든 안내 각각에 대해 recommend 송신 검증 → chat 수신 → 저장 → 복원 → 다음 요청 대조 → 해제(지시어 해제 포함), 송신 검증이 그 요청에서 고르지 않은 쪽의 코드를 거절하는지, 켠 상태의 안내를 끈 뒤 처리, 끈 상태의 안내를 켠 뒤 처리, 보낼 수 없는 제목이 있는 요청의 코드가 ①인지, chat 수신 검증과 recommend 후속 요청 검증이 ①·② 어느 쪽에도 해당하지 않는 코드를 거절하는지.
- RECOMMEND 응답은 해석에 referenceTitles·excludeTitles가 있어도 지금 chat이 받는다(코드 대조는 CONDITION_NOTICE에만 있다). 그래서 기준 작품을 찾은 추천과 "하나도 찾지 못함"의 0편 응답에는 chat 변경이 필요 없다.
- `previousConditionNoticeCode`의 enum과 이전 해석 복원 규칙은 그대로다. 전환 기간에는 두 코드가 계속 나올 수 있다.
- **순서:** ① chat과 recommend가 ①·②를 모두 받도록 먼저 배포(recommend는 스위치를 끈 채) → ② 환경마다 DB 반영과 확인(검색 함수 v2 정의서 8.1절) → ③ recommend 스위치 켜기. 되돌릴 때는 recommend 스위치를 먼저 끈다. 스위치를 꺼도 켠 동안 저장된 안내(②, 예: `TV_RUNTIME_UNSUPPORTED`)는 대화에 남아 다음 요청에 실려 오므로, 되돌린 뒤에도 ①·②를 모두 받는 chat·recommend 버전을 유지한다. 그 앞 버전으로 내리면 저장된 안내의 다음 요청이 거절된다. 모든 환경에서 켠 것을 확인한 뒤 두 코드와 ①을 정리하는 일은 별도 계약 변경으로 한다.

**경우별 응답**

| 경우 | 응답 |
|---|---|
| 특정 회차 | CONDITION_NOTICE + 해당 코드 |
| 기준 작품·제목 제외, 그 환경에서 쓸 수 없음 | CONDITION_NOTICE + 해당 코드 (지금의 동작) |
| 기준 제목 4개 이상, 또는 200자 넘는 제목이 있음 | 쓸 수 없는 환경과 같게 CONDITION_NOTICE + 해당 코드(①). 제목을 잘라 검색하지 않는다 |
| 기준 작품을 찾아 검색함 | 기존 RECOMMEND. 기준 제목과 일치한 작품은 추천하지 않는다. 일부 제목만 찾았으면 찾은 작품으로 검색하고 따로 안내하지 않는다 |
| 기준 작품을 하나도 찾지 못함 | 기존 RECOMMEND + [] + M1. 조건을 풀거나 기준 작품 없이 다시 검색하지 않고, 작품 선택·이유 생성·보충도 하지 않는다. notice는 작품 제목을 확인하거나 원하는 장르·분위기를 알려 달라는 취지로 쓰고 비워 두지 않는다(인물 조건 0편과 같은 방식, M1 문구를 되풀이하지 않는다). 검색 함수를 호출했으므로 실행 기록은 지원 조건으로 검색한 0편과 같다 |
| 제외할 제목을 찾지 못함 | 안내 없이 검색을 진행한다. 카탈로그에 없는 작품은 결과에 나올 수 없기 때문이다 |
| media=tv + 시간 조건 | CONDITION_NOTICE + TV_RUNTIME_UNSUPPORTED |
| 유효한 이전 추천·수정 해석(줄거리 찾기 해석 포함)이 있는 CHAT에서 현재 최종 intent도 recommend 또는 refine(줄거리 찾기 포함)이고 병합 결과가 상한 초과 | CONDITION_NOTICE + CONDITION_LIMIT_EXCEEDED (이번 변경 미적용) |
| 유효한 이전 추천·수정 해석이 없는 CHAT(이전 해석 없음, 이전 intent가 clarify)에서 상한 초과 | 값을 자르거나 검색하지 않고 검색 전 502 (사용자 안내 계약은 추후) |
| 짧은 동의·대상 불명 해제(`previousChangeNotApplied=true`) | CONDITION_NOTICE + CONDITION_TARGET_UNSPECIFIED (조건 유지) |
| 매체 미지정 + 시간 조건 | 기존 RECOMMEND(영화 검색). TV는 러닝타임 정보가 없어 제외됐다는 notice를 붙인다. ignoredConditions를 TV 제외 사유로 쓰지 않는다 |
| series/variety + 시간 조건 | 기존 RECOMMEND(시간 조건 제거, TV_RUNTIME_UNAVAILABLE 기록, notice) |
| 인물 조건으로 실제 검색한 결과가 0편 | 기존 RECOMMEND + [] + M1. 인물 조건을 풀지 않는다. chat은 M1 문구 뒤에 notice를 한 번만 붙이며(정책 안내도 있으면 M1 문구 → 인물 재요청 안내 → 적용된 정책 안내 순서로 각 문구를 한 번씩 표시한다), notice는 인물 이름이나 다른 조건을 바꿔 다시 요청해 보라는 취지로 쓰고(원인을 단정하지 않고 M1 문구를 되풀이하지 않는다) 비워 두지 않는다 |
| 지원 조건으로 검색한 결과 0편 | 기존 RECOMMEND + [] + M1 |
| title_search | 기존 OUT_OF_SCOPE + TITLE_SEARCH_UNAVAILABLE. 줄거리 설명이 있고 스위치가 켜져 있으면 5.2절의 RECOMMEND |
| DB가 UNSUPPORTED_FILTER 반환 | 정상 안내로 바꾸지 않는다. 안전망이며 어댑터와 DB의 계약 불일치로 기록한다. 서비스 오류 코드·HTTP는 별도로 정한다 |

**적용 순서:** ① 공통 스키마 합의 → ② recommend가 `previousConditionNoticeCode`와 `previousChangeNotApplied`를 받을 수 있게 배포한다. 현재 recommend는 알 수 없는 필드를 400으로 거절하므로, 모든 운영 인스턴스가 새 필드를 받는 것을 확인한다(필드가 선택이라 새 recommend는 구 chat의 요청도 받는다). → ③ 양쪽이 준비된 것을 확인한 뒤 chat의 필드 전송을 켠다. 전송을 끈 chat 수신기(새 응답 검증·표시·저장) 배포는 이 순서와 독립적으로 먼저 할 수 있다. → ④ 같은 행 복원·전달 시험을 통과하고 구버전 응답 소비자가 더는 없음을 확인한다. → ⑤ recommend가 신규 응답 생성을 켠다. 롤백은 역순이다: recommend의 요청 파서를 구버전으로 되돌리기 전에 chat의 필드 전송을 끄고, chat 수신기를 구버전으로 되돌리기 전에 recommend의 신규 응답 생성을 끈다. 이미 저장된 안내는 롤백 뒤에도 남는다. 단 `CONDITION_LIMIT_EXCEEDED`·`CONDITION_TARGET_UNSPECIFIED`와 `previousChangeNotApplied`는 아래 순서로 끈다.

**상한 초과·대상 불명 안내의 롤백 순서:** 두 새 안내가 저장된 대화는 생성을 꺼도 그 행이 가장 최근 완료 응답으로 남는다. chat이 `previousChangeNotApplied` 전송을 끄면 코드·필드가 모두 빠져 recommend가 일반 분기로 돌아가 조건이 조용히 풀릴 수 있고, 전송을 유지한 채 두 코드 생성을 모두 끄면 필드 있는 요청에 줄 응답이 없다. 그래서 새 대화가 이 경로에 들어오는 것만 먼저 막고 이미 안내를 받은 대화는 끝까지 보호한다.

1. recommend가 `previousChangeNotApplied`가 없는 요청의 최초 상한 초과에서 `CONDITION_LIMIT_EXCEEDED`를 만드는 것을 중단한다(필드 없는 요청이 이 흐름에 처음 들어오는 경로다). 이 요청은 새 안내를 만들지 않으며, 값을 자르거나 검색을 호출하지 않고 검색 전에 `502`로 종료한다.
2. `previousChangeNotApplied`가 있는 요청의 처리는 모두 유지한다: chat의 전송과 복원 후보 제외, recommend의 필드 수신·조건 보존·`CONDITION_TARGET_UNSPECIFIED`, 계속 상한을 넘기는 요청의 `CONDITION_LIMIT_EXCEEDED`.
3. 모든 recommend 인스턴스에서 1단계가 적용된 것을 확인하고, 1단계 전에 시작해 새 안내를 저장할 수 있는 API·worker 작업(필드 없는 최초 초과 요청과 필드 있는 후속 요청 모두)이 끝났음을 확인한다. 그 뒤 최근 완료 응답이 두 새 안내인 대화와 관련 대기 요청(worker 스냅샷 포함)이 더는 없음을 다시 확인한 때만 chat의 전송·수신 규칙과 recommend의 두 코드 생성을 함께 종료한다. worker는 recommend 응답 수신과 완료 메시지 저장이 별도 단계이므로, 수신만 된 응답이 검사 뒤에 저장되면 보호가 필요한 이력이 다시 생긴다.

3단계 전에는 chat의 복원 후보 제외·전송과 recommend의 필드 수신을 구버전으로 내리지 않는다. 새 코드를 모르는 구버전 chat은 `responseType=CONDITION_NOTICE` 행을 복원 후보로 읽어 새 행을 배제하지 못하므로 이 버전으로 내리는 것은 롤백 한계이며 대화 계속 규칙은 구현 PR에서 정한다.

## 5.2 줄거리 찾기 (2026-12-11, docs #184, 구현 전)

채팅에서 제목은 모르고 줄거리만 기억해 묻는 말("지금 형사랑 옛날 형사가 같은 무전기로 사건을 푸는 드라마 뭐였지?")을 검색해 기존 추천 카드로 답한다. 제목을 말해 정확히 찾는 기능(`TITLE_SEARCH` responseType)은 이 절의 범위가 아니며 후속 예약 그대로다. recommend 스위치로 켜고 끄며 기본은 꺼짐이다. 꺼져 있으면 `intent=title_search`는 지금처럼 `OUT_OF_SCOPE` + `TITLE_SEARCH_UNAVAILABLE`이다.

**대상과 표시.** CHAT 요청의 최종 해석이 `intent=title_search`이고 줄거리 설명이 검색 문장(`semanticQuery`, nonempty)으로 정해진 경우다. 제목만 말해 검색 문장이 비어 있는 `title_search`는 지금처럼 `OUT_OF_SCOPE` + `TITLE_SEARCH_UNAVAILABLE`이다. 제목으로 찾는지 줄거리로 찾는지는 recommend의 해석이 정한다(해석 모델이 둘 중 하나를 직접 고르고, 제목으로 찾는 요청이면 recommend가 검색 문장을 비운다. chat이 받는 응답 모양은 같다). 찾기로 처리한 응답은 `RECOMMEND`이고 해석의 `intent`는 `title_search`로 남긴다. 이 값이 "찾기 결과"의 표시이며, chat은 다음 요청에 이 해석을 `previousInterpretation`으로 그대로 보낸다(해석 객체에 칸을 더하지 않는다).

**3편 고르는 기준.** 일반 추천과 다음만 다르다.

| 항목 | 일반 추천 | 줄거리 찾기 |
|---|---|---|
| 검색 점수 | 0.85×의미 + 0.15×인지도 + 0.20×취향 | 0.85×의미 + 0.15×인지도. 취향 가산점은 모두 쓰지 않는다(v2의 장르·시대, v3의 장르·국가·클릭 취향. 검색 함수에 취향을 비워 보낸다). 찾기는 사용자의 취향이 아니라 말한 작품을 찾는 일이다 |
| 회원이 고른 OTT | 그 OTT에서 제공하는 작품만 검색(필터) | 거르지 않는다(검색 함수에 OTT를 보내지 않는다). 찾는 작품이 회원의 OTT에 없어도 찾아야 하기 때문이다. 카드의 시청 가능 OTT는 chat이 지금처럼 결합해 보여 준다 |
| 시청 이력 제외(`excludeWatched`, `watchedContentIds`) | 최종 `excludeWatched=true`이면 적용 | 적용하지 않는다("옛날에 본 건데"처럼 본 작품을 찾는 경우가 많다). 이 요청의 `effectiveConditions`에 `excludeWatched`를 넣지 않는다. 시청 작품 ID가 `watchedContentIds`로 따로 와야 이 규칙이 지켜진다(아래 적용 순서 ④) |
| 3편 구성 | 관련도 2 + 유명작 1(오케스트레이션 4절) | 관련도 순서 1~3위. 유명작 칸을 쓰지 않는다. 카드 문구를 쓸 작품 정보가 하나도 없는 후보는 건너뛰고 다음 순위를 쓴다(일반 추천의 안전 대체와 같은 검사) |
| 작품 선택 | 이유 생성 AI가 부적합 후보를 거절하고 D54로 보충 | AI가 후보를 다시 고르거나 거절하지 않는다(정답 작품이 순서와 다르게 빠지지 않게). 검색 순서 그대로 쓴다 |
| 카드 문구(`reason`) | 추천 이유 | 사용자 설명과 맞는 점(예: "형사 둘이 무전기로 사건을 푸는 내용이에요"). 제공된 작품 사실만 쓰고 스포일러 검증은 같다 |

사용자가 말한 조건의 필터(`is_adult` 제외, 매체·나라·연도 등), 확정 제외(`excludedContentIds`, 이 대화에서 이미 보여 준 작품 포함), 같은 collection 중복 제외, 5.1절의 검색 전 안내 판정은 일반 추천과 같다. 검색 결과가 0편이면 `RECOMMEND` + [] + M1이다. 다만 찾기 해석에는 `referenceTitles`를 두지 않는다. 찾기에서 제목은 "○○ 같은" 기준 작품이 아니라 찾는 작품 자신이라, 기준 작품으로 검색하면 그 작품이 결과에서 빠지기 때문이다(해석이 제목을 적었어도 recommend가 지운다). 사용자가 기억하는 이야기 속 배경(시대·장소)은 제작 나라·공개 연도 필터로 쓰지 않고 검색 문장에만 둔다. 제작 조건을 직접 말했을 때("한국 드라마였는데")만 필터다. 알려진 한계(2026-12-13 확인): 장소 배경("일본 동네로 간")은 필터로 쓰지 않지만, 시대 표현("90년대 회사 다니는")은 해석이 공개 연도 필터로 읽는 경우가 있어 그 작품이 후보에서 빠질 수 있다.

카드 문구는 작품을 빼거나 바꾸는 데 쓰지 않는다. 일부 작품의 문구만 생성·검증에 실패하면 그 작품은 순서를 지킨 채 고정 문구(M5 문구)를 쓰고 응답의 `aiGenerated=false`, `messageCode`는 null이다. 모든 작품의 문구가 실패했을 때만 기존 안전 대체(M5, `aiGenerated=false`)다. 보충(D54)은 하지 않는다.

**말풍선.** chat은 `RECOMMEND`이면서 `interpretation.intent=title_search`이고 카드가 있는 응답의 카드 위 문구를 "말씀하신 줄거리와 비슷한 작품을 찾았어요."로 조립한다(찾는 작품을 특정했다고 단정하지 않는다. 문구는 chat 소유). 0편은 기존 M1, 부족 안내와 `notice`를 붙이는 방식은 일반 추천과 같다.

**후속 요청.** 직전 해석이 찾기 결과(`RECOMMEND` + `title_search`)일 때:

| 이번 요청 | 처리 |
|---|---|
| 조건 그대로 다른 작품("다른 3개 보기"), 조건을 더해 좁힘("한국 드라마였던 것 같아"), 조건 해제 | 찾기 유지. 이번 해석의 `intent`도 `title_search`로 남기고 위 기준으로 고른다. 이 대화에서 이미 보여 준 작품은 확정 제외로 빠진다 |
| 새 요청("예능 추천해줘", "그냥 코미디 영화 추천해줘"), 새로 시작("처음부터 다시") | 일반 추천으로 돌아간다(`intent` recommend). 찾던 작품을 계속 찾는 말인지 추천을 받으려는 말인지는 recommend의 해석이 정한다(해석 모델이 둘 중 하나를 직접 고른다. chat이 받는 응답 모양은 같다). 돌아갈 때는 이전 찾기의 조건과 검색 문장을 잇지 않고 이번 문장이 말한 조건만 쓴다. 해석이 이전 줄거리를 검색 문장으로 그대로 냈으면 이번 사용자 문장을 검색 문장으로 쓴다. 화면에서 고른 값은 그대로 적용한다 |
| 다른 줄거리를 새로 설명 | 새 찾기(`title_search`). 이전 검색 문장과 이전 문장의 조건(장르·나라 등)을 잇지 않고 이번 문장이 말한 조건만 쓴다. 직전이 일반 추천이어도 같다. 화면에서 고른 값은 그대로 적용한다 |
| 찾기 중 받은 안내(5.1절) 뒤 조건을 풀거나 바꾼 요청 | 찾기 유지(아래 "안내를 거친 줄거리 찾기") |

**안내를 거친 줄거리 찾기.** 이 문서에서 추천·수정 해석(intent recommend·refine)에 정한 안내 코드 전달·검증·복원 규칙(2절, 5.1절)은 **줄거리 찾기 해석에도 같게** 적용한다. 줄거리 찾기 해석은 `RECOMMEND` 또는 `CONDITION_NOTICE` 응답에 `intent=title_search`로 저장된 해석이다. 이 판정은 스위치와 관계없이 한다(스위치를 끈 뒤에 이 해석이 이전 해석으로 오면 400으로 거절하지 않고 일반 추천 해석으로 이어 처리한다).

| 단계 | 응답·저장 | 다음 요청에 chat이 보내는 것 | recommend 처리 |
|---|---|---|---|
| ① 줄거리 찾기 중 미지원 조건(예: "TV 프로그램이었고 30분 이내") | `CONDITION_NOTICE` + `TV_RUNTIME_UNSUPPORTED`. 해석은 조건 병합과 정책 적용을 마친 찾기 해석(`intent=title_search`, 검색 문장은 사용자 설명) | — | — |
| ② "시간 조건은 빼줘" | — | ①의 해석을 `previousInterpretation`으로, `previousConditionNoticeCode: TV_RUNTIME_UNSUPPORTED`(①이 가장 최근 완료 응답일 때, 기존 규칙과 같다) | 시간 조건만 풀고 줄거리 찾기를 이어 간다. 응답은 `RECOMMEND` + `intent=title_search`, 3편은 이 절의 기준 |
| 상한 초과(`CONDITION_LIMIT_EXCEEDED`)·대상 불명(`CONDITION_TARGET_UNSPECIFIED`) | 해석은 요청의 이전 해석과 같으므로 찾기 해석이 그대로 저장된다(5.1절) | 기존 규칙대로 이 안내를 복원 후보에서 빼고 그 앞의 찾기 해석을 `previousInterpretation`으로, `previousChangeNotApplied: true` | 5.1절의 보존·판정 규칙을 그대로 따르고, 변경을 적용하면 줄거리 찾기를 이어 간다 |

안내 응답의 말풍선은 지금처럼 chat이 `messageCode`로 조립한다(찾기라고 다른 문구를 쓰지 않는다).

**검증.** chat·recommend 계약 시험에 다음을 각각 넣는다: 줄거리 찾기 `RECOMMEND` 1·3편(`intent=title_search`, 찾기 말풍선)과 0편(M1), 제목만 말한 `title_search`(기존 `OUT_OF_SCOPE` + `TITLE_SEARCH_UNAVAILABLE`), 스위치 꺼짐(기존 응답), 찾기 뒤 "다른 3개 보기"(찾기 유지, 이미 보여 준 작품 제외)와 "예능 추천해줘"(일반 추천), 위 표의 안내 세 경로(①→② 시간 조건 해제 뒤 찾기 계속, 상한 초과·대상 불명 뒤 `previousChangeNotApplied`로 찾기 해석 복원), 스위치를 끈 뒤 저장된 찾기 해석이 이전 해석으로 와도 400이 아님, OTT를 고른 회원이 그 OTT에 없는 작품을 찾음, `excludeWatched=true`인 화면에서 본 작품을 찾음(`effectiveConditions`에 `excludeWatched` 없음), 카드 문구 일부 실패(그 작품은 자리 유지·고정 문구·`aiGenerated=false`·`messageCode` null)와 전부 실패(M5). 스위치를 켜기 전 전환 시험(분리 전송을 켠 chat과 함께): 시청 이력에만 있는 작품은 줄거리 찾기의 후보가 될 수 있고, 같은 대화에서 이미 보여 준 작품은 "다른 3개 보기"에서도 계속 제외된다.

**적용 순서.** ① 이 계약 병합 → ② chat이 `RECOMMEND` + `intent=title_search`를 받고 찾기 말풍선을 조립하는 수신기 배포(그 전의 chat은 이 조합을 응답 계약 오류로 거절한다) → ③ recommend 배포(스위치 꺼짐) → ④ 모든 chat 인스턴스가 새 수신기이고 **시청 목록을 `watchedContentIds`로 분리 전송**하는 것(2절 "시청 제외와 시청 목록 전달"의 전환 2단계)을 확인한 뒤 recommend 스위치를 켠다. 분리 전송 전의 chat은 `excludeWatched=true`일 때 시청 ID를 `excludedContentIds`에 합쳐 보내므로, recommend가 확정 제외로 처리해 찾기에서도 본 작품이 빠진다. recommend 스위치(`PLOT_SEARCH_ENABLED`)는 제외 칸 해석(`EXCLUSION_FILTERS_ENABLED`)과 후속 요청 변경 표시 해석(`FOLLOWUP_MARKS_ENABLED`)이 켜진 환경에서만 켤 수 있다. 제목만 말한 요청을 가르는 해석 규칙이 그 두 경로의 프롬프트에만 있기 때문이며, 둘 중 하나라도 꺼져 있으면 recommend는 시작하지 않는다. 롤백은 recommend 스위치를 먼저 끈다. 이미 저장된 찾기 결과 행은 남으므로, 스위치를 끈 뒤 그 대화의 후속 요청은 `title_search`가 아닌 일반 해석으로 처리한다(recommend는 스위치가 꺼져 있으면 직전 해석의 `title_search`를 찾기 표시로 읽지 않는다).

## 6. 예시와 검증 책임

오케스트레이션의 축약 예시는 설명용이며 실제 응답은 위 필수 metadata까지 채워야 한다. chat/recommend의 계약 fixture에는 RECOMMEND0/1/3, CLARIFY, OUT_OF_SCOPE, 제목미지원, CONDITION_NOTICE(코드별 성공, previousConditionNoticeCode: 안내 뒤 유효 코드 전송과 일반 추천·CLARIFY·GENRE·이전 해석 없음·코드 없는 기존 이력에서 생략, 같은 대화에서 안내 → 일반 추천 또는 되묻기 → 후속 요청에서 가장 최근에 선택한 해석과 다른 행의 안내 코드가 결합되지 않음, 거절(명시 null·알 수 없는 값·GENRE·이전 해석 없음·intent가 clarify인 이전 해석에 일치하는 코드·더 높은 우선순위 조건이 있을 때 낮은 코드·코드와 조건 불일치), TV 시간의 양쪽 경로(filters와 effectiveConditions)와 0, 미지원 조건이 든 CLARIFY 뒤 코드 없는 "응"이 안내로 오판되지 않고 기존 해석 분기를 따름, (기존 네 코드의 경우) 제목 제외와 TV 시간이 함께 남고 직전 안내가 제목 제외일 때 "그 조건은 빼줘"는 제목 제외만 해제하고 TV 시간 안내를 표시(검색 호출 0회), 대상을 특정할 수 없는 해제는 조건을 풀지 않고 남은 조건의 고정 안내를 표시(검색 호출 0회), 미지원 조건이 하나도 없는 경우, 전환 시험(구 chat → 새 recommend의 필드 생략 성공, 전송을 끈 새 chat → 구 recommend의 기존 요청 성공), 조건 변경 없는 재요청("다른 3편 추천해 줘", "응")은 검색 호출 없이 같은 안내를 반복, 안내한 조건을 명시적으로 해제한 뒤 남은 미지원 조건이 있으면 다음 조건 안내·없으면 검색 진행, 해제한 조건이 이전 semanticQuery 때문에 되살아나지 않음과 제목이 filters와 semanticQuery에 동시에 있고 지원 조건이 남는 사례, 해제한 조건을 다시 명시하면 재판정, 지원 조건과 직전 추천 작품 제외 목록의 유지, TV 시간 안내 → 시간만 명시적으로 뺀 재요청 → 검색 진행·시간 재명시 → 재판정·"응"만으로는 해제되지 않음, 안내 뒤 후속 요청(이전 해석과, 각 사례의 직전 안내를 가리키는 유효한 previousConditionNoticeCode를 전달한 추천 후속 요청이다): 회차 안내 → "회차 조건은 빼고 시리즈 단위로 추천해 줘"는 회차 지정(scopeNote)·대응 conditionSources·이전 semanticQuery의 회차 표현만 제거하고 새 media와 장르 등 지원 조건·직전 추천 제외를 유지하며 남은 미지원 조건이 없으면 검색 진행, 같은 요청에 제목 제외가 함께 남은 회차 안내 → 같은 재요청은 회차만 해제하고 EXCLUDE_TITLE_UNSUPPORTED 안내·검색 호출 0회, 회차 안내 → "3화로 추천해 줘"는 회차 유지·같은 안내·검색 호출 0회, 기준 작품 안내 → "코미디로 추천해 줘"는 기준 작품 유지·코미디 추가·같은 안내·검색 호출 0회, 기준 작품 안내 → "비슷한 작품을 찾는 조건은 빼고 코미디로 추천해 줘"는 기준 작품과 대응 conditionSources·이전 semanticQuery 표현을 제거하고 코미디를 유지하며 남은 미지원 조건이 없으면 검색 진행, 매체를 바꿔 미지원 조건이 정책으로 사라진 뒤 검색 진행(정책 안내 포함), 상한·대상 불명 안내(합친 고유 제목 100개/101개, 해석 32,768/32,769바이트 경계, 중복 제거·정책으로 상한 안에 들어옴, 상한 초과와 다른 미지원 조건 동시 존재 시 상한 안내가 앞섬, 모델이 한 번에 고유 제목 101개를 돌려준 경우, 상한 안내에 TV 정책 안내 없음·`ignoredConditions` 빈 배열, 계속 상한을 넘기는 요청의 매번 상한 안내, 제목 제외 안내 → 상한 안내 → "그 조건은 빼줘"는 제목 제외 유지·검색 호출 0회·`CONDITION_TARGET_UNSPECIFIED`, 같은 흐름에서 "제목 제외 조건은 빼줘"는 제목 제외만 해제하고 상한·미지원 조건 재검사 뒤 검색 또는 남은 안내, "그 조건은 빼고 코미디로 추천해 줘"는 코미디도 적용하지 않고 `CONDITION_TARGET_UNSPECIFIED`, "응"과 모델 intent `clarify`에서도 고정 안내, 제목 찾기·명시적 재시작은 이 판정 대상 아님, 상한 안내 → "코미디로 추천해 줘"에서 이전 국가·등급 유지·코미디 병합(모델이 코미디만 돌려줘도), 이전 `countries`·`ratingMax`·제목 제외가 있을 때 "제목 제외 조건만 빼줘"에서 국가·등급 유지, 안내 → 일반 응답 → 상한 안내에서 과거 코드가 이어지지 않음, 상한 안내 → "응" → "응"에서 `previousChangeNotApplied: true`와 코드 생략, S가 없거나 `clarify`이거나 일반·되묻기 응답이 R이면 필드·코드 생략, 필드와 `previousConditionNoticeCode` 동시 전송·GENRE·이전 해석 없음·`clarify` 이전 해석·`false`·null·`1`·`1.0`·`"true"` 거절, 요청 본문 자체의 상한 초과는 400, 이전 해석이 없거나 `clarify`인 상태의 해석 상한 초과는 값 절삭 없이 검색 전 502(검색 호출 0회), 새 코드 응답의 해석이 이전 해석과 다름·이전 해석 없음·필드 없는 `CONDITION_TARGET_UNSPECIFIED`·비어 있지 않은 `ignoredConditions`는 저장 전 거절, 롤백 단계별 전환 시험[1단계 뒤 최초 초과는 새 안내 행 생성 없음·값 절삭 없음·검색 호출 0회(502), 필드 없는 첫 상한 안내 응답 수신 후 저장 직전 멈춘 상태에서 전송 종료 보류, 2단계 중 새 안내 직후 "응"·대상 명시 해제·계속 초과, 3단계 뒤 일반 요청]), 정책 기록과 notice=null 공존, 정책 기록 없음, 거절: 카드·shortage=true·검색 버전·필수 키 누락·허용되지 않은 intent·코드와 조건 불일치·다른 응답에 새 코드·새 응답에 M1/M3/M5), 대체false와 잘못된 null/enum/개수/상태버전, evidence 전환 사례(4.1절: evidence 생략은 chat·recommend 모두 성공, 유효한 예전 형식 배열은 chat 수용·새 recommend 응답 검증 실패, 명시 null·빈 배열·중복·허용되지 않은 값은 양쪽 실패, chat의 공개 카드·저장에는 어떤 경우에도 evidence 없음)를 모두 포함한다. 문서 수동 검사만으로 두 서비스 validator가 일치한다고 표시하지 않는다.

같은 대화의 최근 완료 응답은 두 이력으로 검증한다.

- `CONDITION_NOTICE` → “그 조건은 빼줘”: 선택된 안내가 가장 최근에 완료된 assistant 응답이면 `previousInterpretation`과 같은 메시지의 `previousConditionNoticeCode`를 함께 전달한다.
- `CONDITION_NOTICE` → `OUT_OF_SCOPE` → “그 조건은 빼줘”: 이전 안내의 해석은 `previousInterpretation`으로 전달하고 `previousConditionNoticeCode`는 생략한다. recommend는 과거 안내를 근거로 조건을 해제하지 않는다.

기준 작품과 제목 제외(2026-12-01, 구현 전)는 다음을 각각 검증한다: 기준 작품을 찾은 RECOMMEND(기준 제목과 일치한 작품이 추천에 없음), 하나도 찾지 못한 RECOMMEND + [] + M1 + notice(작품 선택·이유 생성·보충 없음), 찾지 못한 제외 제목이 있어도 진행하는 검색, 스위치가 꺼졌을 때의 기존 두 코드, 켠 상태의 "기준 작품 + media=tv + 시간 조건"이 TV_RUNTIME_UNSUPPORTED로 끝나고 chat이 이를 받는 것(전환 기간의 두 가지 코드 대조). 5.1절의 기존 응답 사례는 각각 기대 응답을 따로 검증한다: referenceTitles가 있는 title_search는 OUT_OF_SCOPE + TITLE_SEARCH_UNAVAILABLE(CONDITION_NOTICE가 아님), 인물 조건을 적용한 검색 0건은 RECOMMEND + [] + M1(M1 → 인물 재요청 안내 → 정책 안내 순서로 각 문구를 한 번씩 표시, 정책 안내가 없으면 앞의 둘만 표시. 예: "조건에 맞는 작품을 찾지 못했어요. 인물 이름이나 다른 조건을 바꿔 다시 요청해 보세요. 드라마·예능은 러닝타임 조건을 적용하지 못했어요.")이며 인물 조건 없는 0건과 구분한다.

변경 미적용 안내 뒤 요청의 해제·변경 판정(2026-12-07, docs#144, recommend 구현 뒤)은 다음을 각각 검증한다. 모두 `previousChangeNotApplied: true`인 요청이다: "연도 조건은 빼줘"는 연도만 풀고 다른 지원 조건·미지원 조건·직전 추천 제외를 유지한 뒤 상한과 미지원 조건을 다시 판정, TV 시간 안내가 남은 상태의 "시간 제한은 빼줘"는 시간만 풀고 검색 진행, "시간 제한은 빼고 코미디로"는 시간 해제와 코미디 추가를 모두 적용, "2010년 이후를 2020년 이후로 바꿔줘"는 연도 하한만 바꾸고 나머지 유지, 모델이 말하지 않은 조건의 값을 바꿔 내도 이전 값 유지, 대상을 말한 제외 추가는 해제가 아니라 제외 조건 추가, "그 조건은 빼줘"·"그 조건은 빼고 코미디로 추천해 줘"·"응"은 지금처럼 `CONDITION_TARGET_UNSPECIFIED`(이전 해석과 같음, 검색 호출 0회), 판정이 서지 않는 문장은 조건을 풀지 않고 `CONDITION_TARGET_UNSPECIFIED`. 구현 전에는 위 "구현 전 동작"의 사례(지원 조건을 이름으로 푸는 말의 보류)가 그대로 통과한다.

정해진 인물 전달(2026-12-14, docs#191, 구현 전)은 다음을 각각 검증한다: DB에 한글 이름이 없는 인물(예: `Michael Paré`)의 이름이 `filters.people`·`personRefs`·검색 입력에 그대로 들어가고 그 인물의 작품을 찾음, NFC가 아닌 이름이 바뀌지 않음, 앞뒤에 공백이 있는 이름의 400, `person`이 없는 요청은 지금과 같은 결과, GENRE·이전 해석이 있는 요청·명시 null·형식이 틀린 ID의 400, 이전 해석의 조건 유지·해제·교체·추가에서 이름과 ID의 처리(`FOLLOWUP_MARKS_ENABLED`를 켠 환경), `conditionSources`의 `filters.personRefs` 값, chat이 `personRefs`를 저장해 다음 요청에 같은 값으로 돌려줌, `personId`가 없는 기존 제안은 `person` 없이 요청. 없는 ID는 1단계에서 확인하지 않으며 이름으로 검색한 결과를 따른다. 감독 역할 `role`(2026-12-15, docs#191, 구현 전)은 다음을 각각 검증한다: `role`이 있는 요청의 해석에 `people`의 이름과 `personRefs`의 `role`이 함께 있음, 검색 입력의 `people`에 그 이름이 없고 `person_credits`에 ID와 `director`가 있음, 그 인물이 출연만 한 작품과 이름이 같은 다른 사람의 작품이 추천에 없음, 0편의 M1과 인물 안내, 명시 null과 다른 값의 400, `role`이 없는 요청은 지금과 같은 결과, 인물 유지·해제·교체·추가에서 `role`의 처리, 역할만 바꾸는 요청에서 감독 조건 유지, 지원하지 않는 환경의 503(첫 요청은 해석 AI 호출 없이), 감독용 문장 틀의 해석.

content backend의 필터·후보·정규화 상세는 [검색확장 인계](../db/erd-v1.1/05_RAG_A안_검색확장_인계.md)의 외부 의존성이며 이 HTTP 스키마로 content 구현 수락을 대신하지 않는다.
