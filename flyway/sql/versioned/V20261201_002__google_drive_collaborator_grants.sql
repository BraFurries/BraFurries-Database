-- Independent collaborator leases, but one Google ACL mutation per file.
-- Keep active_file_id for the existing file-operation exclusion checks.
ALTER TABLE platform_google_drive_external_grants
    DROP INDEX uq_pgdeg_active,
    ADD COLUMN mutation_file_id VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin
        GENERATED ALWAYS AS (CASE WHEN status IN ('GRANTING','REVOKING') THEN file_id ELSE NULL END) PERSISTENT,
    ADD UNIQUE KEY uq_pgdeg_recipient(google_subject,active_file_id,recipient_subject),
    ADD UNIQUE KEY uq_pgdeg_mutation(google_subject,mutation_file_id),
    ADD KEY idx_pgdeg_file_status(google_subject,file_id,status);
