import json
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class ChatConversationContract(unittest.TestCase):
    def test_conversation_contract(self):
        signature = "CONVERSATION-DOCS-LIMIT"
        contract = (ROOT / "api/회원별_채팅_대화_계약.md").read_text()
        api = (ROOT / "api/ureka_API명세서_v1.0.md").read_text()
        requirements = (ROOT / "requirements/ureka_요구사항정의서_v1.0.md").read_text()
        erd = (ROOT / "db/erd-v1.1/01_ERD_최종설계.md").read_text()
        conversations = erd.split("### chat.conversations", 1)[1].split("### chat.", 1)[0]
        self.assertIn("회원당 대화 상한은 10개다.", contract, signature)
        self.assertIn("대화를 최대 10개까지", requirements, signature)
        self.assertIn("회원당 최대 10개", conversations, signature)
        self.assertNotIn("UNIQUE (actor_id, persona_id)", conversations, signature)
        self.assertIn("scope_conversation_id", erd, signature)
        self.assertIn("대화당 1건", contract, signature)
        self.assertIn("CHAT_CONVERSATION_LIMIT_EXCEEDED", contract, signature)
        self.assertIn('"conversationId":null', contract, signature)
        for method in ("GET", "PATCH", "DELETE"):
            self.assertIn(f"{method} | /api/chat/v1/conversations/{{conversationId}}", api, signature)
        self.assertIn("POST | /api/chat/v1/conversations/chat-requests", api, signature)
        payload = json.loads(contract.split("```json\n", 1)[1].split("\n```", 1)[0])["data"]
        self.assertEqual(payload["conversationLimit"], 10, signature)
        self.assertIn("title", payload["items"][0], signature)

        replay = contract.split("## accepted 유실과 동일 키 재생", 1)[1]
        replay = replay.split("## frontend 연동과 전환", 1)[0]
        examples = [
            json.loads(block.split("\n```", 1)[0])["data"]["chatRequest"]
            for block in replay.split("```json\n")[1:]
        ]
        self.assertEqual(
            [example["status"] for example in examples],
            ["PROCESSING", "COMPLETED", "FAILED"],
            signature,
        )
        self.assertEqual(len({example["chatRequestId"] for example in examples}), 1, signature)
        self.assertEqual(len({example["conversationId"] for example in examples}), 1, signature)
        self.assertIn("같은 키·본문의 접수된 요청 재생 (PROCESSING·COMPLETED·FAILED)", api, signature)
