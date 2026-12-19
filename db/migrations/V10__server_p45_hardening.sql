-- 전체 리뷰 #333 서버 보완(U18-A-06, U18-A-07):
-- 1) 임베딩 하루 한도는 성공만 세고(embedding_succeeded_at), 한 자료 실패는 3회로 제한한다(embedding_failures).
-- 2) 중복·휴지통 파일 저장 재시도 멱등성을 위해 uploads 행에 idempotency_key와 기존 자료 id(resolved_item_id)를 남긴다.

ALTER TABLE items ADD COLUMN embedding_succeeded_at TIMESTAMPTZ;
ALTER TABLE items ADD COLUMN embedding_failures INTEGER NOT NULL DEFAULT 0;

-- 기존에 이미 임베딩이 끝난 행은 시도 시각을 성공 시각으로 채워 둔다.
UPDATE items SET embedding_succeeded_at = embedding_attempted_at WHERE embedding IS NOT NULL AND embedding_attempted_at IS NOT NULL;

ALTER TABLE uploads ADD COLUMN idempotency_key UUID;
ALTER TABLE uploads ADD COLUMN resolved_item_number BIGINT;

CREATE INDEX uploads_user_idem_idx ON uploads (user_id, idempotency_key) WHERE idempotency_key IS NOT NULL;
