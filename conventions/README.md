# 개발 규칙

| 문서 | 내용 |
|---|---|
| [git conventions](git%20conventions.md) | 브랜치·이슈·커밋·PR 규칙 (2026-11-03 작성). 코딩 컨벤션의 "Git 커밋 컨벤션 문서"가 이 문서다 |
| [코딩컨벤션_범위안내_2026-11-06.md](코딩컨벤션_범위안내_2026-11-06.md) | **코딩 컨벤션을 읽기 전에 먼저.** 어느 문서가 어느 서비스에 해당하는지 |
| [common coding convention](common%20coding%20convention.md) | 전체 공통 (프론트·백엔드·테스트·문서). 2026-10-28 작성이라 백엔드 Python 단일 서버 시절 표현이 남아 있다 |
| [python coding convention](python%20coding%20convention.md) | 추천(+채팅) Python 서비스. 해당 없는 절은 범위안내 참고 |
| [react coding convention](react%20coding%20convention.md) | React·TypeScript 확정 작성 규칙 |

## 이후 확정된 것 (개발 가이드 v1.3, 2026-11-04)

아래 후속 결정은 [git conventions 7절](git%20conventions.md#7-리뷰와-병합--확정)에 반영됐다. Git 협업 규칙의 기준은 해당 문서다.

- 병합: **Squash만 허용**, 병합 후 브랜치 자동 삭제
- 리뷰: **문서만 변경하는 PR을 포함해 모든 PR은 승인 1명 이상**을 받은 뒤 작성자가 병합한다.
- **2026-11-06 최신 후속 결정**: 종전 문서 PR 승인 면제는 폐기했다. README·`*.md`·`AGENTS.md`·`CLAUDE.md`·가이드도 승인 대상이며, CI 통과만으로 승인을 대체하지 않는다.
- 계약(`api/`, `db/`)과 요구사항(`requirements/`) 변경은 영향받는 서비스 및 관련 과정 담당자에게 리뷰를 요청한다.
- 문서·오탈자 수정도 GitHub 이슈를 먼저 만들고 이슈 번호가 포함된 작업 브랜치·PR에 연결한다. README·문서 변경도 PR로 올린다


공유 위치는 이 저장소(ureka-docs)이며 git conventions 9절에 반영했다.
