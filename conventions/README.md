# 개발 규칙

| 문서 | 내용 |
|---|---|
| [ureka-development-conventions.md](ureka-development-conventions.md) | 브랜치·이슈·커밋·PR 규칙 (2026-11-03 작성) |

## 이후 확정된 것 (개발 가이드 v1.3, 2026-11-04)

문서 7절 "추가 합의 필요" 항목은 아래로 확정됐다.

- 병합: **Squash만 허용**, 병합 후 브랜치 자동 삭제
- 리뷰: 승인 1명, 작성자가 병합
- **문서 PR 예외 (2026-11-05 송준혁 결정)**: 문서만 바꾸는 PR(README·`*.md`·`AGENTS.md`·`CLAUDE.md`·가이드)은 CI가 통과하면 승인 없이 작성자가 병합할 수 있다. 단, 아래는 지금처럼 승인 1명이 필요하다.
  - ureka-docs의 계약 변경: `api/`, `db/`
  - 요구사항 변경: `requirements/`
  - 코드·설정·CI 파일이 하나라도 섞인 PR
- README·문서 변경도 PR로 올린다

문서 9절의 공유 위치 안내는 이 저장소(ureka-docs)로 대체됐다.
