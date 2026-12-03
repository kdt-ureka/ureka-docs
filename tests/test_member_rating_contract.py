import json
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
API = (ROOT / "api/회원별_작품_별점_계약.md").read_text()
DB = (ROOT / "db/erd-v1.1/회원별_작품_별점_DB_계약.md").read_text()
INDEX = (ROOT / "api/ureka_API명세서_v1.0.md").read_text()
REQUIREMENTS = (ROOT / "requirements/ureka_요구사항정의서_v1.0.md").read_text()
VALIDATION = (ROOT / "api/Validation기준문서_v1.0.md").read_text()


class MemberRatingContract(unittest.TestCase):
    def test_rating_eligibility(self):
        signature = "RATING-ELIGIBILITY-CONTRACT"
        self.assertIn("최초 등록에는 본인의 추천 작품 시청 클릭 기록이 필요하다.", API, signature)
        self.assertIn("추천 작품 시청 클릭이 있는 작품", REQUIREMENTS, signature)
        for term in ("INT-CHAT-001", "recommendationRunId", "rating-eligibility"):
            self.assertIn(term, INDEX, signature)
            self.assertIn(term, API, signature)
        self.assertIn("자동 소급하지 않는다", API, signature)
        for term in ("API-CONTENT-014", "INT-CHAT-002", "rating-eligible-contents"):
            self.assertIn(term, API, signature)
            self.assertIn(term, INDEX, signature)
        self.assertIn("같은 JWT sub의 평가가 없는 작품만 반환한다", API, signature)
        self.assertIn("items가 비어도 nextCursor가 있으면 다음 배치를 조회한다", API, signature)

    def test_rating_list_contract(self):
        signature = "RATING-LIST-CONTRACT"
        self.assertIn("정렬 후 페이지당 5건을 반환한다.", API, signature)
        self.assertIn("5건 단위", INDEX, signature)
        self.assertIn("catalog.contents.initial_release_date", API, signature)
        self.assertIn("catalog.contents.initial_release_date", DB, signature)
        list_contract = API.split("### API-CONTENT-013", 1)[1].split("### API-CONTENT-014", 1)[0]
        sorts = {line.split("|")[1].strip() for line in list_contract.splitlines() if line.startswith("| ")}
        self.assertEqual(sorts - {"sort", "---"}, {
            "created-desc", "rating-desc", "rating-asc", "release-desc"
        }, signature)
        examples = [json.loads(block.split("\n```", 1)[0]) for block in API.split("```json\n")[1:]]
        self.assertEqual(examples[1]["data"]["pageSize"], 5, signature)
        self.assertEqual(examples[1]["data"]["totalCount"], 1, signature)

    def test_rating_deletion_contract(self):
        signature = "RATING-DELETION-CONTRACT"
        self.assertIn("영구 삭제 시 연결 평가를 삭제한다.", API, signature)
        self.assertIn("그 평가도 목록과 전체 건수에서 제외된다.", API, signature)
        self.assertIn("ON DELETE CASCADE", DB, signature)
        self.assertNotIn("catalog.contents.is_public", API + DB, signature)
        self.assertNotIn("availability", API, signature)

    def test_rating_persistence_contract(self):
        signature = "RATING-PERSISTENCE-CONTRACT"
        self.assertIn("회원·작품 조합당 평가 한 건을 저장한다.", API, signature)
        self.assertIn("MEMBER 탈퇴 시 해당 회원의 별점을 정리한다.", DB, signature)
        self.assertIn("(user_id UUID, content_id UUID)", DB, signature)
        self.assertIn("rating_half_steps BETWEEN 1 AND 10", DB, signature)
        self.assertIn("0.5~5.0점(0.5점 단위)", REQUIREMENTS, signature)

    def test_review_text_contract(self):
        signature = "RATING-REVIEW-CONTRACT"
        self.assertIn("| 생략 | 한줄평 없이 저장 | 현재 한줄평을 유지 |", API, signature)
        self.assertIn("| null | 한줄평 없이 저장 | 한줄평만 삭제 |", API, signature)
        self.assertIn("유니코드 코드 포인트 1~200개", API, signature)
        self.assertIn("NFC로 변환한다", API, signature)
        self.assertIn("금지 문자는 양끝을 제거하기 전에 검사", API, signature)
        self.assertIn("금지 문자 검사 후 NFC 변환, trim", VALIDATION, signature)
        self.assertIn("char_length(review_text) BETWEEN 1 AND 200", DB, signature)
        self.assertIn("한줄평은 최대 200자", REQUIREMENTS, signature)
        self.assertIn("본인의 저장 응답과 평가 완료 목록에서만 반환", API, signature)
