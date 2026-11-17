"""Small stdlib checks for the current contract, not semantic document approval."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class RagContractDocs(unittest.TestCase):
    def test_a_contract_consistency(self):
        text = (ROOT / 'architecture/02-chat-AI-오케스트레이션.md').read_text()
        for expected in ('recommend-rag-v1', 'finalOverrides > 현재 문장의 명시 조건',
                         '기본 최대3회', '전체15초', '일반 대화 AI는 제거', 'INT-REC-002'):
            self.assertIn(expected, text, 'AC-T1-CONTRACT-CONSISTENCY')
        api = (ROOT / 'api/ureka_API명세서_v1.0.md').read_text()
        row = next(x for x in api.splitlines() if x.startswith('| INT-REC-001 |'))
        self.assertIn('recommend-rag-v1', row, 'AC-T1-CONTRACT-CONSISTENCY')
        self.assertIn('직접 전환', text, 'AC-T1-CONTRACT-CONSISTENCY')
        self.assertIn('RECOMMEND_COMPLETION_RESERVE_SECONDS', text, 'AC-T1-CONTRACT-CONSISTENCY')
        schema = (ROOT / 'api/recommend-rag-v1_공통스키마.md').read_text()
        for value in ('conditionSources', 'effectiveConditions', 'overview', 'situations', 'tags', 'genres', 'runtime', 'cast', 'CLARIFY', 'OUT_OF_SCOPE'):
            self.assertIn(value, schema, 'AC-T1-CONTRACT-CONSISTENCY')
        for expected in ('다섯 개뿐', '다른 이름은 허용하지 않는다', 'finalOverrides.excludeWatched=true', '합집합이1000개', '400 COMMON_INVALID_INPUT', 'watchedContentIds', 'exclude_watched', '조회 실패'):
            self.assertIn(expected, schema, 'AC-REVIEW-CONTRACT-BOUNDARIES')
        self.assertTrue((ROOT / 'db/erd-v1.1/05_RAG_A안_검색확장_인계.md').is_file())


if __name__ == '__main__':
    unittest.main()
