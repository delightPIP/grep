-- 전체 리뷰 #333 연결 끊김 알림(U1-B-01, ADR-0030, ACC-002 규칙 11):
-- `연결 끊기`를 한 기기(세션). 그 기기는 이미 알므로 알림에서 빼고, 다른 기기에만 `다른 기기에서 끊음`을 알린다.
-- end_reason이 user일 때만 채운다. 이 열이 생기기 전에 끊은 연결은 notice_seen_at이 차 있어 다시 알리지 않는다.
ALTER TABLE connections ADD COLUMN ended_by_session_id uuid REFERENCES sessions (id) ON DELETE SET NULL;
