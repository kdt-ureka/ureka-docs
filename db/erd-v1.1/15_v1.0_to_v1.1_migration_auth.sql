-- 오늘한편 통합 ERD v1.0 → v1.1 증분 migration 초안 (2026-11-06) — auth_db
-- =====================================================================
-- [auth_db] 닉네임 규칙을 Validation 기준문서 v1.0(^[A-Za-z0-9가-힣]{2,10}$, NFC 후 검사)과 맞춘다.
-- v1.0은 자음·모음 단독 글자(ㄱ-ㅎ, ㅏ-ㅣ, ᄀ-ᇿ)도 허용했다. 적용 전 아래 조회로 위반 행이 없는지 확인한다.
--   SELECT user_id FROM auth.accounts WHERE nickname IS NOT NULL AND nickname !~ '^[A-Za-z0-9가-힣]+$';
BEGIN;
DO $$
DECLARE c text;
BEGIN
  SELECT conname INTO c FROM pg_constraint
   WHERE conrelid = 'auth.accounts'::regclass AND contype = 'c'
     AND pg_get_constraintdef(oid) LIKE '%nickname%' AND pg_get_constraintdef(oid) LIKE '%char_length%';
  IF c IS NULL THEN RAISE EXCEPTION 'nickname CHECK constraint not found'; END IF;
  EXECUTE format('ALTER TABLE auth.accounts DROP CONSTRAINT %I', c);
END $$;
ALTER TABLE auth.accounts ADD CONSTRAINT accounts_nickname_format
  CHECK (nickname IS NULL OR (char_length(nickname) BETWEEN 2 AND 10 AND nickname ~ '^[A-Za-z0-9가-힣]+$'));
COMMIT;
