# react coding convention

기간: 2026년 10월 26일 → 2026년 10월 27일
담당자: 조현우
진행 그룹: 개발
진행 상태: 진행 중

## 1. 문서 목적 및 적용 범위

이 문서는 오늘한편 프로젝트의 React + TypeScript 개발에 적용할 기본 사용 규칙과 확정 작성 기준을 정리한 문서다.

- **목적:** 코드 작성 기준을 공유해 코드를 읽고 수정하기 쉽게 만든다.
- **적용 범위:** TypeScript 기본 사용법, 컴포넌트, JSX, 목록 표시, Props와 State, Hook 사용
- **사용 언어:** TypeScript
- **문서 상태:** 작성 기준 확정 · 도구·설정 구현 상태 별도 확인
- **결정 반영일:** 2026-11-06

TypeScript와 8절의 명명·타입·기본 작성법·포맷 기준은 확정 사항이다. 기본 검사는 공통 문서를 준용하며, 세부 설정·실행 명령·CI 적용 상태는 별도로 관리한다.

### 내용 구분

| 표시 | 의미 |
| --- | --- |
| **공식 사용 규칙·개념 설명** | React 또는 TypeScript의 동작 규칙과 기본 개념 |
| **확정** | 2026-11-06 사용자가 채택한 작성 기준. 예외·적용 조건은 8절 준용 |
| **공통 확정 준용** | 공통 문서에서 정한 필수 기준 |
| **구현 대기** | 규칙은 확정됐으나 실제 설정·코드·CI 반영은 별도 확인 필요 |
| **설명용 예시** | 사용법을 설명하기 위한 코드 |

설명용 예시의 데이터 구조는 실제 API 계약을 대신하지 않는다. 실제 구현의 이름·형식·타입 작성은 8절을 따른다.

확정 기준과 실제 적용 완료를 구분한다. 기존 코드 정돈 범위는 공통 문서 1.2절을 따르고, 기능 변경과 무관한 정돈은 별도 변경 단위로 수행한다.

## 2. TypeScript 기본 사용 기준

### 2.1 TypeScript와 JavaScript의 관계

**공식 사용 규칙·개념 설명**

TypeScript는 JavaScript에 타입을 확인하는 기능을 추가한 언어다.

변수·함수·조건문 등 JavaScript의 기본 문법을 사용하면서, 값의 형식이나 함수에 전달하는 값이 올바른지 검사할 수 있다.

타입은 문자열, 숫자, 객체 구조 등 값의 형식을 뜻한다.

React에서 TypeScript를 사용할 때는 파일을 다음과 같이 구분한다.

| 파일 내용 | 확장자 |
| --- | --- |
| 일반 TypeScript 코드 | `.ts` |
| JSX가 포함된 TypeScript 코드 | `.tsx` |

JSX는 화면 구조를 작성하는 문법이다. React 컴포넌트에서 JSX를 사용하면 `.tsx` 파일로 작성한다.

### 2.2 기본 타입과 자동 타입 판단

**공식 사용 규칙·개념 설명**

| 타입 예시 | 의미 |
| --- | --- |
| `string` | 문자열 |
| `number` | 숫자 |
| `boolean` | 참·거짓 |
| `string[]` | 문자열이 들어 있는 배열 |

TypeScript는 초기값으로 타입을 판단할 수 있다. 이런 경우에는 타입을 생략할 수도 있다.

**설명용 예시**

```
const title = '추천 작품';
const runningTime = 120;
const isSelected = false;
```

위 값은 각각 문자열, 숫자, 참·거짓으로 판단된다.

필요하면 다음과 같이 직접 타입을 표시할 수 있다.

```
const genres: string[] = ['코미디', '드라마'];
```

### 2.3 객체와 함수의 타입

**공식 사용 규칙·개념 설명**

객체에는 필요한 항목과 각 항목의 타입을 정의할 수 있다. 함수에는 입력값과 반환값의 타입을 표시할 수 있다.

타입을 정의하는 방법에는 `type`과 `interface` 등이 있다. 이 프로젝트에서는 일반 데이터·Props에 `type`을 기본으로 사용하고, 선언 병합·외부 라이브러리 확장에는 `interface`를 허용한다. 상세 기준은 8.2절을 따른다.

**설명용 예시**

```
type Movie = {
  id: number;
  title: string;
};

function getMovieTitle(movie: Movie): string {
  return movie.title;
}
```

`Movie`는 숫자 `id`와 문자열 `title`을 가진 객체를 나타낸다. 함수는 `Movie` 형태의 값을 받아 문자열을 반환한다.

### 2.4 선택 항목과 값이 없는 경우

**공식 사용 규칙·개념 설명**

속성 이름 뒤의 `?`는 해당 값을 생략할 수 있다는 뜻이다.

**설명용 예시**

```
type Movie = {
  id: number;
  title: string;
  description?: string;
};
```

위 예시에서 `description`은 없을 수 있다. 따라서 해당 값이 있다고 가정해 사용하기 전에 존재 여부를 확인할 수 있다.

`null`이나 `undefined`가 가능한 값도 같은 방식으로 고려해야 한다.

### 2.5 타입 검사의 범위

**공식 사용 규칙·개념 설명**

- `any`를 사용하면 해당 값에 대한 타입 검사가 제한된다.
- `as`로 타입을 지정해도 실제 값이 변환되지는 않는다.
- API 응답에 타입을 붙였다고 해서 서버 응답이 자동으로 검증되지는 않는다.

타입 검사는 코드를 확인하는 기능이며, 실제 실행 중 들어오는 데이터의 확인과는 구분한다.

## 3. 컴포넌트 작성

### 3.1 컴포넌트의 의미

**공식 사용 규칙·개념 설명**

컴포넌트는 화면을 구성하는 단위다. 버튼처럼 작은 요소부터 화면 전체까지 컴포넌트로 구성할 수 있다.

JSX에서 React 컴포넌트 이름은 대문자로 시작해야 한다.

**설명용 예시**

```
type MovieCardProps = {
  title: string;
};

function MovieCard({ title }: MovieCardProps) {
  return (
    <div>
      <h2>{title}</h2>
      <p>오늘의 추천 작품입니다.</p>
    </div>
  );
}
```

위 코드는 문자열 `title`을 전달받는 함수 컴포넌트다.

### 3.2 화면 구성 예시

**설명용 예시**

| 컴포넌트 이름 예시 | 설명 |
| --- | --- |
| `MovieCard` | 작품 한 개의 정보 표시 |
| `MovieList` | 여러 작품을 목록으로 표시 |
| `SearchBox` | 검색어 입력 |
| `PersonaSelector` | 페르소나 선택 |

위 구분은 실제 공통 컴포넌트 목록이나 개발 담당 범위를 정한 것이 아니다.

## 4. JSX 작성

**공식 사용 규칙·개념 설명**

- 태그는 반드시 닫는다.
- 여러 요소를 나란히 반환하려면 하나의 상위 요소나 `<>...</>`로 감싼다.
- CSS 클래스는 `class` 대신 `className`으로 지정한다.
- JavaScript 값을 화면에 넣을 때는 중괄호를 사용한다.

**설명용 예시**

```
type MovieCardProps = {
  title: string;
};

function MovieCard({ title }: MovieCardProps) {
  return (
    <div className="movie-card">
      <h2>{title}</h2>
      <p>추천 작품입니다.</p>
    </div>
  );
}
```

`{title}`은 전달받은 값을 화면에 표시한다. 클래스 이름과 코드 형식은 설명용이다.

## 5. 목록 화면 작성

**공식 사용 규칙·개념 설명**

React에서 여러 항목을 반복해 표시할 때는 각 항목을 구분할 수 있도록 `key`를 지정한다.

- 같은 목록 안에서 중복되지 않는 값을 사용한다.
- 항목이 유지되는 동안 같은 항목을 식별할 수 있는 값을 사용한다.
- 추가·삭제·정렬이 가능한 목록에서는 배열 순번을 key로 사용하는 것을 피한다.
- 화면을 그릴 때마다 난수를 만들어 key에 넣지 않는다.

**설명용 예시**

```
type Movie = {
  id: number;
  title: string;
};

type MovieListProps = {
  movies: Movie[];
};

function MovieList({ movies }: MovieListProps) {
  return (
    <ul>
      {movies.map((movie) => (
        <li key={movie.id}>{movie.title}</li>
      ))}
    </ul>
  );
}
```

`Movie[]`는 `Movie` 형태의 객체가 들어 있는 배열이다.

위 코드는 작품 ID가 숫자라고 가정한 예시다. 실제 ID 타입과 데이터 항목은 API 명세에 맞춘다.

## 6. 데이터 전달 및 상태 관리

### 6.1 Props — 컴포넌트 간 데이터 전달

**공식 사용 규칙·개념 설명**

Props는 부모 컴포넌트가 자식 컴포넌트에 전달하는 값이다.

TypeScript에서는 전달받는 값과 함수의 타입을 정의할 수 있다. 전달받은 Props는 직접 변경하지 않는다.

**설명용 예시**

```
type MovieCardProps = {
  title: string;
  onSelect: () => void;
};

function MovieCard({
  title,
  onSelect,
}: MovieCardProps) {
  return (
    <button type="button" onClick={onSelect}>
      {title}
    </button>
  );
}
```

`onSelect: () => void`는 값을 전달받지 않고 호출하며, 반환값을 사용하지 않는 함수 형태를 나타낸다.

이벤트 Props의 `on` 접두사는 8.1절의 확정 기준이다. 버튼 구성은 설명용이다.

### 6.2 State — 화면에서 바뀌는 정보 관리

**공식 사용 규칙·개념 설명**

State는 컴포넌트가 기억하고 화면에 반영할 정보를 관리하는 데 사용한다.

- State는 직접 변경하지 않고 상태 변경 함수를 사용한다.
- State에 저장된 객체나 배열을 바꿀 때는 새 값을 만들어 전달한다.
- 이전 State를 기준으로 변경할 때는 함수 형태로 갱신할 수 있다.

TypeScript는 State의 초기값으로 타입을 판단할 수 있다. 빈 배열이나 여러 종류의 값을 저장해야 하는 경우에는 타입을 직접 지정할 수 있다.

**설명용 예시 — 컴포넌트 내부 코드**

```
const [keyword, setKeyword] = useState('');
const [selectedGenres, setSelectedGenres] =
  useState<string[]>([]);

function addGenre(genre: string) {
  setSelectedGenres((previousGenres) => [
    ...previousGenres,
    genre,
  ]);
}
```

`keyword`는 문자열로 판단된다. `selectedGenres`는 문자열 배열로 지정했다.

위 예시에서는 기존 배열에 직접 값을 넣지 않고 새 배열을 만들어 전달한다.

### 6.3 여러 컴포넌트의 데이터 공유

**공식 사용 규칙·개념 설명**

여러 컴포넌트가 같은 State를 함께 사용해야 한다면, 가장 가까운 공통 부모로 State를 옮기고 Props로 전달하는 방식을 사용할 수 있다.

**설명용 예시**

페르소나 선택창과 추천 요청 기능이 같은 선택값을 사용한다면, 두 기능을 연결하는 부모에서 선택값을 관리하는 구조를 생각할 수 있다.

이 설명은 데이터 공유 방식의 예시다. 실제 프로젝트의 상태 관리 구조나 라이브러리를 확정한 내용은 아니다.

## 7. Hook 사용

### 7.1 호출 위치

**공식 사용 규칙·개념 설명**

`useState`, `useEffect` 같은 Hook은 다음 규칙을 따른다.

- 함수 컴포넌트 또는 직접 만든 Hook의 최상위에서 호출한다.
- 조건문이나 반복문 안에서 호출하지 않는다.
- 이벤트 처리 함수 안에서 호출하지 않는다.
- 조건에 따라 실행되는 `return`보다 먼저 호출한다.

**설명용 예시**

```
import { useState } from 'react';

type SearchBoxProps = {
  isVisible: boolean;
};

function SearchBox({ isVisible }: SearchBoxProps) {
  const [keyword, setKeyword] = useState('');

  if (!isVisible) {
    return null;
  }

  return (
    <div>
      <label htmlFor="movie-search">영화 검색</label>
      <input
        id="movie-search"
        value={keyword}
        onChange={(event) => setKeyword(event.target.value)}
      />
    </div>
  );
}
```

위 예시는 화면 표시 여부를 판단하기 전에 `useState`를 호출한다.

입력 함수의 `event` 타입은 JSX의 `onChange` 사용 위치에서 자동으로 판단된다.

※ React의 `use` API에는 별도 호출 규칙이 있으므로 일반적인 Hook 규칙과 구분해 공식 문서를 확인한다.

### 7.2 직접 만든 Hook

**공식 사용 규칙·개념 설명**

직접 만든 Hook의 이름은 `use`로 시작하고 뒤에 대문자로 시작하는 이름을 붙인다.

직접 만든 Hook은 상태나 Effect 등 React 기능을 활용하는 로직을 묶어 사용하는 데 활용한다. 단순 계산 함수와 구분한다.

`useMovieSearch`는 이름을 설명하기 위한 예시이며, 실제 프로젝트에서 해당 Hook을 만들기로 정한 것은 아니다.

## 8. 확정 작성 기준

**[확정 · 2026-11-06]** 아래 기준을 코드 작성·리뷰에 적용한다. 실제 도구 설치·설정·CI 반영 완료를 의미하지 않는다.

### 8.1 이름과 코드 구성

| 항목 | 확정 기준 |
| --- | --- |
| 컴포넌트·타입 | PascalCase. 예: MovieCard, MovieCardProps |
| 컴포넌트 파일 | 컴포넌트 이름과 같은 .tsx. 예: MovieCard.tsx |
| 변수·일반 함수 | camelCase. 예: selectedMovie, getMovieTitle |
| 일반 함수 파일 | camelCase.ts. 예: formatRuntime.ts |
| Hook·Hook 파일 | use로 시작하는 이름과 같은 파일명. 예: useMovieSearch.ts |
| 내부 이벤트 처리 함수 | handle 접두사. 예: handleSelect |
| 이벤트 Props | on 접두사. 예: onSelect |
| Props 타입 | 컴포넌트명 + Props |
| 모듈 수준의 고정 상수 | UPPER_SNAKE_CASE. const 선언 자체는 대문자 표기의 근거가 아님 |
| 신규 컴포넌트 | 함수 컴포넌트 기본. 라이브러리 요구 등의 예외는 이유를 명시 |

컴포넌트는 독립적인 화면 역할·상태가 있거나, 같은 동작으로 재사용되거나, 분리하면 책임이 명확해질 때 분리한다. 줄 수로 강제하지 않는다.

### 8.2 TypeScript 타입 작성 방식

| 항목 | 확정 기준 |
| --- | --- |
| Props | 전달받는 값과 콜백 타입 명시 |
| 공통 함수·서비스 함수·API 클라이언트 | 인자·반환 타입 명시 |
| 단순 내부 변수·문맥상 명확한 JSX 이벤트 콜백 | 타입 추론 허용 |
| 컴포넌트 반환 타입 | 기본적으로 추론 허용 |
| API 데이터 | 공통 API 계약 준용. 필수·생략·nullable·ID 타입을 그대로 표현 |
| 타입 재사용 | 같은 의미·계약의 기존 타입 재사용 |
| any | 오류 회피 목적으로 금지. 불가피한 외부 라이브러리 경계 등은 이유·범위를 명시 |
| as | 데이터 검증 대용으로 금지. 근거가 있는 제한적 사용만 허용 |
| type / interface | 일반 데이터·Props는 type 기본. 선언 병합·외부 라이브러리 확장이 필요하면 interface 허용 |
| 타입 위치 | 기능 전용은 해당 기능 가까이, 실제 공유되는 타입만 공통 위치에 배치 |

경계에는 타입을 명시하고 단순 내부 값은 추론한다. 타입 단언만으로 외부 응답이 검증됐다고 간주하지 않는다. API 응답의 런타임 검증 범위·방법은 연동 경계의 후속 설계로 정하며 이 결정으로 새 검증 패키지를 자동 도입하지 않는다.

### 8.3 기본 코드 작성 방식

| 항목 | 확정 기준 |
| --- | --- |
| 변수 선언 | const 기본, 재대입할 때만 let |
| var | 신규 코드에서 금지. 외부 생성물은 직접 정돈하지 않음 |
| 비교 | ===, !== 사용. 느슨한 비교가 필요하면 이유 명시 |
| 조건문 | 실행 코드가 한 줄이어도 중괄호 사용 |
| 함수 | 역할·입력·반환값이 명확하도록 작성 |
| import | 외부 패키지 → 내부 모듈 → 스타일. 실행 순서가 중요한 side-effect import는 순서 보존 |
| export | 재사용 컴포넌트·함수는 named export 기본. 프레임워크·라이브러리의 default export 요구는 예외 |
| 오류 처리 | 처리하거나 상위로 전달. 빈 catch·가짜 성공 반환 금지 |
| 주석 | 이유·제약·예외를 설명하고 코드 동작을 반복하는 주석은 최소화 |
| 불필요한 코드 | 사용하지 않는 변수·import·주석 처리 코드 제거. 유지가 필요하면 이유 명시 |

### 8.4 코드 형식과 검사

**[공통 확정 준용]** [공통 코딩 컨벤션 9.1절](common%20coding%20convention.md#91-필수-검사와-ci)을 따른다.

| 항목 | 확정 기준 |
| --- | --- |
| 기본 검사 | ESLint·TypeScript·단위 테스트·빌드 |
| 사용자 흐름 변경 | 영향을 받는 Playwright E2E 추가·실행 |
| CI | 위 검사 기준으로 별도 구현. 설정 전에 자동 강제/완료로 표시하지 않음 |
| 포맷터 | 대상 프론트 저장소의 기존 설정을 먼저 확인. 기존 포맷터가 없으면 Prettier 채택. 기존 도구가 있으면 중복 도입 없이 아래 기준과 호환 여부·전환 영향을 확인하고 기록 |
| 들여쓰기 | 공백 2칸 |
| 일반 문자열 | 작은따옴표 |
| JSX 문자열 속성 | 큰따옴표 |
| 세미콜론 | 사용 |
| 줄 길이 | 100자를 포맷터 목표로 설정. URL·문자열까지 수동 절단하는 절대 제한이 아님 |
| 텍스트 | UTF-8·LF |
| 검사 명령 역할 | lint, typecheck, test, build, format:check를 구분해 제공 |

포맷터는 형식, ESLint는 코드 문제, TypeScript는 타입 검사를 담당한다. 서로 충돌하는 포맷 규칙을 중복 강제하지 않는다. 검사 명령은 역할 기준이며 실제 package.json 명령·세부 설정·설치 여부는 구현 후 확인해 기록한다. 단위 테스트 명령은 CI에서 종료되는 방식으로 제공한다. 이 문서 수정으로 패키지 설치·기존 코드 포맷·CI 적용이 완료된 것으로 표시하지 않는다.

## 9. 관련 문서와 역할 구분

| 관련 문서 | 다루는 내용 |
| --- | --- |
| 기술 스택 선택 | 사용할 프레임워크·개발 도구와 선택 근거 |
| 공통 코딩 컨벤션 | 팀 공통 규칙과 언어별 작성 기준 |
| Git 규칙 | 브랜치·커밋·PR·병합 방식 |
| AI코딩 규칙 | AI 도구 사용 절차와 생성 코드 확인 방식 |
| CI 린트 체크 | 자동 검사 대상·실행 단계·실패 시 처리 |
| 디자인 시스템·공통 컴포넌트 문서 | 화면의 스타일 기준과 재사용할 UI 요소 |
| API 명세서 | 요청·응답 데이터와 서버 연동 기준 |

본 문서는 관련 문서에서 정한 내용을 대신하지 않는다. 예시의 이름이나 데이터 구조를 실제 구현 기준으로 사용할 때는 해당 문서와 맞춰야 한다.

## 10. 공식 사용 규칙 확인 사항

### 10.1 TypeScript

- JSX가 포함된 파일에 `.tsx`를 사용했는가?
- 값과 함수의 사용이 정의한 타입에 맞는가?
- 생략되거나 값이 없을 수 있는 항목을 고려했는가?
- 타입을 붙이는 것과 실제 데이터 검증을 구분했는가?

### 10.2 React

- JSX에서 컴포넌트 이름이 대문자로 시작하는가?
- JSX 태그를 올바르게 닫았는가?
- 여러 JSX 요소를 반환할 때 하나로 감쌌는가?
- 목록의 key가 같은 목록 안에서 중복되지 않는가?
- 목록의 key가 같은 항목을 계속 식별할 수 있는가?
- 전달받은 Props를 직접 변경하지 않았는가?
- State 변경 함수를 사용했는가?
- State에 저장된 객체나 배열을 직접 수정하지 않았는가?
- Hook을 정해진 위치에서 호출했는가?

### 10.3 확정 작성 기준 확인

- 이름·파일명·이벤트 접두사가 8.1절을 따르는가?
- 타입 명시 범위·any/as 예외·타입 위치가 8.2절을 따르는가?
- 변수·조건문·import/export·오류 처리가 8.3절을 따르는가?
- 포맷·기본 검사·흐름 변경 시 E2E가 8.4절을 따르는가?
- 실제 실행한 검사와 미검증·구현 대기 범위를 구분했는가?

## 11. 참고 자료

| 자료 | 참고 목적 |
| --- | --- |
| [React 기본 사용법](https://react.dev/learn) | 컴포넌트, JSX, 데이터 표시 등 기본 사용법 확인 |
| [React에서 TypeScript 사용](https://react.dev/learn/typescript) | 파일 확장자, Props, State와 이벤트의 타입 작성 확인 |
| [TypeScript 기본 타입](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html) | 기본 타입, 객체·함수 타입, 선택 속성, any와 타입 지정 확인 |
| [TypeScript에서 값의 타입 확인](https://www.typescriptlang.org/docs/handbook/2/narrowing.html) | 조건에 따라 값의 타입을 확인하고 사용하는 방법 참고 |
| [컴포넌트 간 데이터 공유](https://react.dev/learn/sharing-state-between-components) | 여러 컴포넌트가 같은 State를 사용하는 방식 확인 |
| [목록 화면 구성](https://react.dev/learn/rendering-lists) | 목록 표시와 key 사용 규칙 확인 |
| [React 기본 규칙](https://react.dev/reference/rules) | Props와 State를 다루는 기본 규칙 확인 |
| [State에 저장된 객체 변경](https://react.dev/learn/updating-objects-in-state) | 객체를 직접 수정하지 않고 State를 변경하는 방식 확인 |
| [Hook 사용 규칙](https://react.dev/reference/rules/rules-of-hooks) | Hook 호출 위치와 사용 규칙 확인 |

🎟️ 하위 테스크
## 12. 결정 기록

- 2026-11-06: 사용자 후속 결정에 따라 8.1~8.4절의 추천안을 예외·적용 조건과 함께 확정했다. 기존 포맷터 확인과 실제 도구·설정·명령·CI 반영은 별도 구현 작업이다. API 런타임 검증 범위는 후속 설계로 남긴다.
