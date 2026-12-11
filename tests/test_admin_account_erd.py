import json
import re
import unittest
from pathlib import Path

ERD = Path(__file__).resolve().parents[1] / "db" / "erd-v1.1"
FAILURE = "ADMIN-ACCOUNT-ERD-CONSISTENCY"
ADMIN_FIELDS = {
    "kind": ("TEXT", "N"),
    "name": ("TEXT", "Y"),
    "password_change_required": ("BOOLEAN", "N"),
    "last_login_at": ("TIMESTAMPTZ", "Y"),
}
REQUIRED = [
    "CHECK (kind IN ('MEMBER','ADMIN'))",
    "CHECK (status IN ('PENDING_SIGNUP','ACTIVE','WITHDRAWING','DISABLED'))",
    # 관리자 계정은 이메일·닉네임이 없다. 회원에게 걸린 필수 조건은 그대로다.
    "CHECK (provider <> 'LOCAL' OR (username IS NOT NULL AND password_hash IS NOT NULL AND (kind = 'ADMIN' OR email IS NOT NULL)))",
    "CHECK (status <> 'ACTIVE' OR kind = 'ADMIN' OR nickname IS NOT NULL)",
    "CHECK (status <> 'ACTIVE' OR provider <> 'LOCAL' OR kind = 'ADMIN' OR email_verified_at IS NOT NULL)",
    "CHECK (kind <> 'MEMBER' OR (name IS NULL AND password_change_required = FALSE AND last_login_at IS NULL AND status <> 'DISABLED'))",
    "CHECK (kind <> 'ADMIN' OR (provider = 'LOCAL' AND email IS NULL AND nickname IS NULL AND email_verified_at IS NULL AND name IS NOT NULL AND char_length(name) BETWEEN 1 AND 30 AND status IN ('ACTIVE','DISABLED')))",
]
ROLE = "CHECK (role IN ('USER','ADMIN','SUPER_ADMIN'))"


def section(document, name):
    return re.search(rf"### {re.escape(name)} .*?(?=\n### )", document, re.S)[0]


def create_table(ddl, name):
    return re.search(rf"CREATE TABLE {re.escape(name)} \(.*?\n\);", ddl, re.S)[0]


class AdminAccountErdTests(unittest.TestCase):
    def setUp(self):
        model = json.loads((ERD / "05_통합모델.json").read_text())
        self.tables = {entry["name"]: entry for entry in model["tables"]}
        self.document = (ERD / "01_ERD_최종설계.md").read_text()
        self.ddl = (ERD / "06_구조DDL_SQL" / "01_auth_db_schema.sql").read_text()

    def test_account_fields_match_in_model_document_and_ddl(self):
        table = self.tables["auth.accounts"]
        fields = {field["name"]: field for field in table["fields"]}
        text = section(self.document, "auth.accounts")
        ddl = create_table(self.ddl, "auth.accounts")
        for name, (kind, nullable) in ADMIN_FIELDS.items():
            self.assertEqual(fields[name]["type"], kind, FAILURE)
            self.assertEqual(fields[name]["required"], "필수" if nullable == "N" else "선택", FAILURE)
            self.assertIn(f"| {name} | {kind} | {nullable} |", text, FAILURE)
            self.assertRegex(ddl, rf"\n    {name} {kind}\b", FAILURE)
            self.assertIn(f"COMMENT ON COLUMN auth.accounts.{name} IS '{fields[name]['description']} /", self.ddl, FAILURE)

    def test_account_constraints_match_everywhere(self):
        table = self.tables["auth.accounts"]
        text = section(self.document, "auth.accounts")
        ddl = create_table(self.ddl, "auth.accounts")
        for rule in REQUIRED:
            self.assertIn(rule, table["constraints"], FAILURE)
        # 모델에 적힌 제약·인덱스·규칙은 문서와 DDL에 같은 문장으로 있어야 한다.
        for rule in table["constraints"]:
            self.assertIn(rule, text, FAILURE)
            self.assertIn(f"    {rule}", ddl, FAILURE)
        for index in table["indexes"]:
            self.assertIn(index, text, FAILURE)
            self.assertIn(index, self.ddl, FAILURE)
        for rule in table["rules"]:
            self.assertIn(rule, text, FAILURE)
        # 지운 옛 제약이 어디에도 남아 있으면 안 된다.
        for old in (
            "CHECK (status IN ('PENDING_SIGNUP','ACTIVE','WITHDRAWING'))",
            "CHECK (status <> 'ACTIVE' OR nickname IS NOT NULL)",
        ):
            self.assertNotIn(old, text, FAILURE)
            self.assertNotIn(old, ddl, FAILURE)

    def test_admin_username_shares_the_member_unique_index(self):
        # 관리자 계정도 provider=LOCAL이라 회원과 같은 인덱스로 아이디 중복이 막힌다.
        self.assertIn(
            "CREATE UNIQUE INDEX accounts_local_username_uk ON auth.accounts(username) WHERE provider='LOCAL';",
            self.ddl,
            FAILURE,
        )

    def test_super_admin_role(self):
        table = self.tables["auth.user_roles"]
        text = section(self.document, "auth.user_roles")
        self.assertIn(ROLE, table["constraints"], FAILURE)
        self.assertIn(ROLE, text, FAILURE)
        self.assertIn(ROLE, create_table(self.ddl, "auth.user_roles"), FAILURE)
        self.assertNotIn("CHECK (role IN ('USER','ADMIN'))", self.ddl, FAILURE)
        self.assertIn("| role | TEXT | N | 명시 입력 | USER / ADMIN / SUPER_ADMIN |", text, FAILURE)
        for rule in table["rules"]:
            self.assertIn(rule, text, FAILURE)


if __name__ == "__main__":
    unittest.main()
