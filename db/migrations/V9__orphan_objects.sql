-- 영구 삭제 때 저장소에서 지우지 못한 원본(ARC-008, #198 BUG-04).
-- 행은 이미 지웠으므로 경로만 남기고, 매일 도는 30일 삭제 작업이 다시 지운다. 지우면 행을 뺀다.
CREATE TABLE orphan_objects (
    object_path text        PRIMARY KEY,
    failed_at   timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE orphan_objects ENABLE ROW LEVEL SECURITY;
