-- Allow a durable role clone: settings, channel overwrites and AutoMod
-- exemptions of source_role_id are copied to role_id by the Coddy.
-- When the destination does not exist yet, role_id stays NULL and new_role_name
-- holds the requested name until the Coddy creates it and stores its id.
-- Expansive only: existing operations and their constraints keep their meaning.
ALTER TABLE guild_role_tool_operations
    ADD COLUMN new_role_name VARCHAR(100) NULL DEFAULT NULL AFTER source_role_id;

ALTER TABLE guild_role_tool_operations
    DROP CONSTRAINT ck_grto_type;

ALTER TABLE guild_role_tool_operations
    ADD CONSTRAINT ck_grto_type CHECK (
        operation_type IN ('BULK_ADD', 'ROLE_MIGRATE', 'ROLE_CLONE', 'RECOVERY_SCAN', 'RECOVERY_APPLY')
    ),
    ADD CONSTRAINT ck_grto_role_clone CHECK (
        operation_type <> 'ROLE_CLONE'
        OR (
            source_role_id IS NOT NULL
            AND preview_fingerprint IS NOT NULL
            AND (role_id IS NOT NULL OR new_role_name IS NOT NULL)
            AND (role_id IS NULL OR role_id <> source_role_id)
        )
    );
