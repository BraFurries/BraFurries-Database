-- Expand Community audit authorship; legacy inserts remain HUMAN.
-- Preserve existing actor/community foreign keys and indexes.
ALTER TABLE community_audit_log
    MODIFY COLUMN actor_user_id INT(11) NULL DEFAULT NULL,
    ADD COLUMN actor_type VARCHAR(16) NOT NULL DEFAULT 'HUMAN',
    ADD CONSTRAINT ck_cal_actor_type CHECK (
        (BINARY actor_type = 'HUMAN' AND actor_user_id IS NOT NULL)
        OR (BINARY actor_type = 'SYSTEM' AND actor_user_id IS NULL)
    );
