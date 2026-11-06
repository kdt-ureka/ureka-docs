-- 구현된 함수가 아니라 제안 인터페이스의 호출 형태. 이 파일만 psql로 실행할 수 없음.
-- 애플리케이션이 $1에 실제 L2 정규화 질의 벡터, $2에 검증된 JSON spec을 바인딩한다.
-- vector 확장 설치 스키마/함수 시그니처를 실제 DB에서 확정한 뒤 적용.
SELECT rag.search_contents_v1(
  p_query_embedding => $1::vector(1024),
  p_spec => $2::jsonb
);
-- 제안 반환 형식: JSONB {contract_version,status,items,metadata}.
-- CREATE FUNCTION/GRANT/role 생성은 이 검토본에 포함하지 않음.
