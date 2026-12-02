# 회원별 작품 별점·한줄평 DB 계약

[API 계약](../../api/회원별_작품_별점_계약.md)의 저장·조회에 적용한다. DB 간 직접 조회나 FK를 사용하지 않는다.

## content_db

- `catalog.member_content_ratings`의 기본 키는 `(user_id UUID, content_id UUID)`다. user_id는 회원 JWT sub이며 content_id는 `catalog.contents`를 참조하고 영구 삭제 시 ON DELETE CASCADE를 적용한다.
- `rating_half_steps SMALLINT NOT NULL CHECK (rating_half_steps BETWEEN 1 AND 10)`에는 API 값의 두 배를 저장한다. `created_at`과 `updated_at`은 TIMESTAMPTZ NOT NULL이다. 최초 저장은 한 시각을 두 필드에 사용한다. `review_text TEXT NULL`에는 정규화한 평문을 저장한다. DB는 `CHECK (review_text IS NULL OR char_length(review_text) BETWEEN 1 AND 200)`를 적용하고, 애플리케이션은 공백 제거와 입력 검증을 수행한다.
- 동시 PUT은 DB의 유일 키와 원자적 갱신으로 한 행을 유지한다. 별점과 한줄평은 같은 트랜잭션에서 저장한다. reviewText 생략은 원자적 갱신 시점의 기존 값을 유지하고 명시 null은 삭제한다. 성공한 명시적 갱신은 DB가 직렬화한 순서로 적용한다. 공개 상태 변경 및 삭제와는 같은 작품 행의 잠금 순서를 적용한다. 기존 별점 확인 및 최종 쓰기는 회원 탈퇴 차단과 같은 회원 단위 보호 아래 다시 확인한다. 외부 HTTP 호출 사이에는 쓰기 트랜잭션이나 행 잠금을 유지하지 않는다.
- 공개 상태는 `catalog.contents.is_public BOOLEAN NOT NULL DEFAULT true`로 관리한다. 기존 작품은 true로 시작한다. 검색 인덱싱 조건인 is_searchable과 독립이다. false면 평가 가능 목록에서 제외하고 PUT은 404를 반환한다. 평가 완료 목록에는 UNAVAILABLE로 표시하고 기존 평가를 보존한다. true로 되돌리면 해당 상태에 맞는 일반 카드가 다시 보인다. 공개 작품 상세와 시청 링크에도 같은 상태를 적용하고, chat이 사용하는 작품 상세·시청 링크 내부 API에서는 비공개 작품을 반환하지 않는다. 상태 변경용 운영 API·화면은 후속이다.
- 영화·TV 모두 날짜 출처는 `catalog.contents.initial_release_date`다. 완료 목록의 비공개 작품은 날짜를 반환하지 않고, 신작순에서도 날짜 미상과 함께 뒤에 둔다.
- INT-USER-001의 MEMBER subjectId를 user_id로 사용한다. MEMBER 탈퇴 시 해당 회원의 별점을 정리한다. 같은 행의 한줄평도 함께 삭제된다. 기존 차단·삭제·정리 완료를 한 트랜잭션으로 처리하고 재시도에 동일 결과를 반환한다. GUEST 정리로 회원 별점을 삭제하지 않는다. 차단 이후 동일 회원의 PUT으로 별점이 다시 생성되지 않도록 쓰기 경로에서 차단 상태를 확인한다.

## chat_db

- `chat.recommendation_watch_clicks`는 `(actor_id UUID, content_id UUID)`가 기본 키인 추천 출처 증명이다. `actor_id`는 chat 참가자를 참조하고 참가자 삭제 시 함께 정리한다. `first_clicked_at`은 TIMESTAMPTZ NOT NULL이다.
- 성공 추천 run이 본인 소유이고 해당 작품을 포함하는지 검증하고, 링크 확인 후 시청 요약과 이 행을 같은 트랜잭션에 저장한다. 이미 증명이 있으면 최초 시각을 유지한다. 목록 조회 인덱스는 `(actor_id, first_clicked_at DESC, content_id ASC)`다. 대화·추천 이력을 삭제해도 이미 확인된 클릭 증명은 유지한다. 회원 탈퇴 시 증명을 제거한다.
- 기존 시청 클릭 요약을 소급 변환하지 않는다. 작품 영구 삭제와 평가 삭제는 content에서 끝난다. 작품 UUID는 재사용하지 않는다.
