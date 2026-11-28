-- 묶음에 들어 있던 자료를 영구 삭제한 건수(ARC-003 규칙 10, #198 BUG-02).
-- 영구 삭제하면 bundle_items가 CASCADE로 지워져 나중에 셀 수 없으므로, 지울 때 묶음마다 1씩 올려 둔다.
-- `넘기기 <이름>`의 빠진 자료 수 = 휴지통에 있는 자료 수 + 이 값.
ALTER TABLE bundles ADD COLUMN purged_count integer NOT NULL DEFAULT 0 CHECK (purged_count >= 0);
