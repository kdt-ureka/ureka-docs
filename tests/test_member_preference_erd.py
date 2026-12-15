import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "db"
ERD = ROOT / "erd-v1.1"
FAILURE = "PREFERENCE-ERD-MODEL-CONSISTENCY"
NAME = "catalog.member_preference_events"
FIELDS = {
    "user_id": ("UUID", "필수"),
    "event_id": ("TEXT", "필수"),
    "content_id": ("UUID", "필수"),
    "action": ("TEXT", "필수"),
    "screen": ("TEXT", "필수"),
    "occurred_at": ("TIMESTAMPTZ", "필수"),
    "created_at": ("TIMESTAMPTZ", "필수"),
}
CONSTRAINTS = [
    "PRIMARY KEY (user_id, event_id)",
    "FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE",
    "CHECK (char_length(event_id) BETWEEN 1 AND 128)",
    "CHECK (action IN ('DETAIL_VIEW', 'WATCH_CLICK', 'NOT_INTERESTED'))",
    "CHECK (screen IN ('HOME', 'SEARCH', 'CONTENT_DETAIL', 'RECOMMENDATION', 'DISCOVER', 'ARTICLE', 'SHORTS', 'DIRECT'))",
]
INDEXES = [
    "CREATE UNIQUE INDEX member_preference_events_not_interested_idx ON catalog.member_preference_events "
    "(user_id, content_id) WHERE action = 'NOT_INTERESTED';",
    "CREATE INDEX member_preference_events_user_occurred_idx ON catalog.member_preference_events "
    "(user_id, occurred_at DESC);",
    "CREATE INDEX member_preference_events_content_idx ON catalog.member_preference_events (content_id);",
]


class MemberPreferenceErdTests(unittest.TestCase):
    """클릭 기록 표가 통합 모델, ERD 본문, DDL, 관계도에 같은 정의로 있는지 확인한다(ureka-content V29, #120)."""

    def test_model_and_document_match(self):
        model = json.loads((ERD / "05_통합모델.json").read_text())
        tables = {entry["name"]: entry for entry in model["tables"]}
        self.assertIn(NAME, tables, FAILURE)
        table = tables[NAME]
        self.assertEqual(table["database"], "content_db", FAILURE)
        self.assertEqual({f["name"]: (f["type"], f["required"]) for f in table["fields"]}, FIELDS, FAILURE)
        self.assertEqual(table["constraints"], CONSTRAINTS, FAILURE)
        self.assertEqual(table["indexes"], INDEXES, FAILURE)
        self.assertEqual(
            [relation for relation in model["physical_relations"] if relation["child"] == NAME],
            [{"child": NAME, "child_columns": ["content_id"], "parent": "catalog.contents", "parent_columns": ["content_id"]}],
            FAILURE,
        )

        document = (ERD / "01_ERD_최종설계.md").read_text()
        section = re.search(rf"^### {re.escape(NAME)} —.*?(?=^### |\Z)", document, re.M | re.S)
        self.assertIsNotNone(section, FAILURE)
        for field, (kind, _) in FIELDS.items():
            self.assertIn(f"| {field} | {kind} | N |", section[0], FAILURE)
        for rule in (*CONSTRAINTS, *INDEXES, *table["rules"], *table["logical"]):
            self.assertIn(rule, section[0], FAILURE)

    def test_ddl_and_relation_diagram(self):
        ddl = (ERD / "06_구조DDL_SQL" / "01_content_db_schema.sql").read_text()
        self.assertIn(f"CREATE TABLE {NAME} (", ddl, FAILURE)
        self.assertIn(
            f"ALTER TABLE {NAME} ADD FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE;",
            ddl,
            FAILURE,
        )
        for index in INDEXES:
            self.assertIn(index, ddl, FAILURE)
        diagram = (ERD / "통합관계_전체.mmd").read_text()
        self.assertIn('catalog__contents -->|"FK CASCADE"| catalog__member_preference_events', diagram, FAILURE)


if __name__ == "__main__":
    unittest.main()
