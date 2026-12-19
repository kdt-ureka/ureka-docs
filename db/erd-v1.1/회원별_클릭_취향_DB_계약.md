# 회원별 클릭 취향 DB 계약

[API 계약](../../api/회원별_클릭_취향_계약.md)의 기록·요약에 적용한다. DB 간 직접 조회나 FK를 사용하지 않는다. 결정 경과는 ureka-docs#120, #152를 따른다.

구현 상태 (2026-12-09): content_db의 표는 ureka-content `V29__member_preference_events.sql`로 만들었다(kdt-ureka/ureka-content#71). 통합 ERD의 [`catalog.member_preference_events`](01_ERD_최종설계.md) 절에도 같은 정의가 있다. chat_db는 바뀌는 표가 없다. `screen`의 `DISCOVER`, `ARTICLE`, `SHORTS`는 구현 전이며, V29는 고치지 않고 새 마이그레이션에서 CHECK를 바꾼다.

## content_db

### `catalog.member_preference_events`

| 열 | 타입 | 내용 |
|---|---|---|
| `user_id` | UUID NOT NULL | 회원 JWT `sub` |
| `event_id` | TEXT NOT NULL, 1~128자 | 상세 보기는 content가 만든 UUID 문자열, 보러 가기는 chat이 저장 때 발급한 `idempotency_id`, 관심 없음은 chat이 저장 성공마다 발급한 UUID |
| `content_id` | UUID NOT NULL | `catalog.contents` 참조, 작품 영구 삭제 시 ON DELETE CASCADE |
| `action` | TEXT NOT NULL | CHECK `DETAIL_VIEW`, `WATCH_CLICK`, `NOT_INTERESTED` |
| `screen` | TEXT NOT NULL | CHECK `HOME`, `SEARCH`, `CONTENT_DETAIL`, `RECOMMENDATION`, `DISCOVER`, `ARTICLE`, `SHORTS`, `DIRECT` |
| `occurred_at` | TIMESTAMPTZ NOT NULL | 행동 시각 |
| `created_at` | TIMESTAMPTZ NOT NULL DEFAULT now() | 저장 시각 |

- 기본 키는 `(user_id, event_id)`다. 보관 중인 보러 가기 행에 같은 키가 다시 오면 저장하지 않는다. 관심 없음은 회원·작품 키로 중복을 처리하며, 삭제되거나 덮어써져 보관되지 않은 이벤트 ID는 전역 중복 판정하지 않는다.
- 관심 없음은 유일 인덱스 `(user_id, content_id) WHERE action = 'NOT_INTERESTED'`로 회원·작품마다 한 줄만 둔다. 다시 오면 `occurred_at`만 기존 값과 새 값 중 더 최신 시각으로 바꾼다. 역순 도착한 과거 알림으로 시각을 되돌리지 않는다.
- 관심 없음이 있으면 같은 작품의 새 보러 가기는 저장하지 않는다. 관심 없음이 새로 오면 그 작품의 보러 가기 줄을 삭제한 뒤 관심 없음 한 줄을 저장한다. 상세 보기 줄은 유지한다. 알림의 처리는 회원 단위로 직렬화하고, 삭제와 저장을 한 트랜잭션으로 묶는다.
- 조회 인덱스는 `(user_id, occurred_at DESC)`다.
- 무게는 저장하지 않는다. 무게는 [API 계약](../../api/회원별_클릭_취향_계약.md)의 표로 요약을 만들 때 정한다.

### 요약 만들기 (INT-CONTENT-005)

1. 보관 기간(3개월) 안의 줄만 쓴다.
2. 관심 없음이 있는 작품은 `clicks`에서 제외하고 `ignoredContentIds`에 넣는다. 보러 가기와 관심 없음이 동시에 남아 있더라도 관심 없음을 우선한다.
3. 추천 결과(`screen = RECOMMENDATION`)의 상세 보기나 보러 가기 기록이 하나라도 있는 작품은 무게 0으로 본다.
4. 남은 작품마다 가장 강한 행동의 무게를 고르고, 무게가 0보다 큰 작품만 남긴다.
5. 작품의 가장 최근 `occurred_at`이 새로운 순서로 30개를 `clicks`에 넣는다.

### 정리

- 매일 한 번 정리한다.
- `occurred_at`이 3개월보다 오래된 줄은 지운다. 관심 없음의 유지 기간(API-CHAT-009의 `chat.ignored_contents`, 3개월)과 맞춘 값이다.
- 회원당 줄이 200개(출발값)를 넘으면 오래된 줄부터 지운다. 단, 위 요약 규칙으로 정한 **최근 30편에 해당하는 작품의 줄**과 **관심 없음 줄**은 지우지 않는다. 그래서 회원당 실제 줄 수는 200개를 넘을 수 있다. 보호된 줄도 3개월이 지나면 지워진다.
- INT-USER-001의 MEMBER `subjectId`를 `user_id`로 사용한다. MEMBER 탈퇴 시 해당 회원의 줄을 모두 지운다. 별점 계약과 같은 회원 차단 상태를 쓰기 경로에서 확인해, 차단 이후의 기록으로 줄이 다시 생기지 않게 한다. GUEST 정리로는 지우지 않는다.

## chat_db

- 바뀌는 표는 없다. 보러 가기는 지금처럼 `chat.watch_click_summaries`에, 관심 없음은 `chat.ignored_contents`에 저장한 뒤 content에 알린다.
- 클릭 취향 요약은 저장하지 않는다.
