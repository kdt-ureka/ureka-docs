import json
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "db"
ERD = ROOT / "erd-v1.1"
FAILURE = "RATING-ERD-MODEL-CONSISTENCY"
EXPECTED = {
    "catalog.member_content_ratings": (
        "content_db",
        {
            "user_id": ("UUID", "필수"),
            "content_id": ("UUID", "필수"),
            "rating_half_steps": ("SMALLINT", "필수"),
            "created_at": ("TIMESTAMPTZ", "필수"),
            "updated_at": ("TIMESTAMPTZ", "필수"),
            "review_text": ("TEXT", "선택"),
        },
        [
            "PRIMARY KEY (user_id, content_id)",
            "FOREIGN KEY (content_id) REFERENCES catalog.contents(content_id) ON DELETE CASCADE",
            "CHECK (rating_half_steps BETWEEN 1 AND 10)",
            "CHECK (review_text IS NULL OR char_length(review_text) BETWEEN 1 AND 200)",
        ],
        [
            "CREATE INDEX member_content_ratings_content_id_idx "
            "ON catalog.member_content_ratings (content_id);"
        ],
        "content_id",
        "catalog.contents",
    ),
    "chat.recommendation_watch_clicks": (
        "chat_db",
        {
            "actor_id": ("UUID", "필수"),
            "content_id": ("UUID", "필수"),
            "first_clicked_at": ("TIMESTAMPTZ", "필수"),
        },
        [
            "PRIMARY KEY (actor_id, content_id)",
            "FOREIGN KEY (actor_id) REFERENCES chat.participants(actor_id) ON DELETE CASCADE",
        ],
        [
            "CREATE INDEX recommendation_watch_clicks_page_idx "
            "ON chat.recommendation_watch_clicks (actor_id, first_clicked_at DESC, content_id ASC);"
        ],
        "actor_id",
        "chat.participants",
    ),
}


class MemberRatingErdTests(unittest.TestCase):
    def test_rating_tables_and_counts(self):
        model = json.loads((ERD / "05_통합모델.json").read_text())
        document = (ERD / "01_ERD_최종설계.md").read_text()
        readme = (ROOT / "README.md").read_text()
        tables = {entry["name"]: entry for entry in model["tables"]}
        self.assertEqual(len(tables), len(model["tables"]), FAILURE)
        for name, (database, fields, constraints, indexes, column, parent) in EXPECTED.items():
            with self.subTest(table=name):
                self.assertIn(name, tables, FAILURE)
                table = tables[name]
                self.assertEqual(table["database"], database, FAILURE)
                actual_fields = {field["name"]: (field["type"], field["required"]) for field in table["fields"]}
                self.assertEqual(actual_fields, fields, FAILURE)
                if name == "chat.recommendation_watch_clicks":
                    clicked_at = next(field for field in table["fields"] if field["name"] == "first_clicked_at")
                    self.assertEqual(clicked_at["default"], "CURRENT_TIMESTAMP", FAILURE)
                self.assertEqual(table["constraints"], constraints, FAILURE)
                self.assertEqual(table["indexes"], indexes, FAILURE)
                self.assertEqual(
                    [relation for relation in model["physical_relations"] if relation["child"] == name],
                    [{"child": name, "child_columns": [column], "parent": parent, "parent_columns": [column]}],
                    FAILURE,
                )
                section = re.search(rf"^### {re.escape(name)} —.*?(?=^### |\Z)", document, re.M | re.S)
                self.assertIsNotNone(section, FAILURE)
                for field, (kind, required) in fields.items():
                    nullable = "N" if required == "필수" else "Y"
                    self.assertIn(f"| {field} | {kind} | {nullable} |", section[0], FAILURE)
                if name == "chat.recommendation_watch_clicks":
                    self.assertIn("| first_clicked_at | TIMESTAMPTZ | N | CURRENT_TIMESTAMP |", section[0], FAILURE)
                for rule in (*constraints, *indexes, *table["rules"], *table["logical"]):
                    self.assertIn(rule, section[0], FAILURE)
        counts = Counter(table["database"] for table in tables.values())
        self.assertEqual(dict(counts), model["counts"], FAILURE)
        field_count = sum(len(table["fields"]) for table in tables.values())
        parts = ", ".join(f"{name} {counts[name + '_db']}" for name in ("auth", "chat", "content", "ops"))
        self.assertIn(f"{len(tables)}개 표({parts}), {field_count}개 속성", readme, FAILURE)
        self.assertIn(
            f"{len(tables)}개 테이블 / {field_count}개 속성 / 같은 DB FK {len(model['physical_relations'])}개",
            document,
            FAILURE,
        )
