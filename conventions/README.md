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
- 리뷰: 문서 전용 PR은 CI 통과 시 승인 없이 작성자가 병합할 수 있다. 단, `api/`·`db/`·`requirements/` 변경이나 코드가 섞인 PR은 승인 1명 이상을 받은 뒤 작성자가 병합한다.
- README·`*.md`·`AGENTS.md`·`CLAUDE.md`·가이드도 위 문서 전용 PR 기준을 따른다.
- 계약(`api/`, `db/`)과 요구사항(`requirements/`) 변경은 영향받는 서비스 및 관련 과정 담당자에게 리뷰를 요청한다.
- 변경 작업은 GitHub 이슈를 먼저 만들고 작업 브랜치·PR에 연결한다. 단순 오탈자처럼 추적 가치가 낮은 변경은 GitHub 이슈 없이 PR로 처리할 수 있다. 이 경우 브랜치는 `<타입>/<짧은-영문-설명>` 형식을 사용하고 PR 본문에 이슈 생략 사유를 적는다. README·문서 변경도 PR로 올린다.


공유 위치는 이 저장소(ureka-docs)이며 git conventions 9절에 반영했다.
