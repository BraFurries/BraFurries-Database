-- Allow an explicitly verified institutional root to be registered.
-- The root is the boundary of our namespace; its provider parent is not stored.
-- Existing rows and grants are not modified. The API remains the authority for
-- authorization and must explicitly register the root after live verification.
ALTER TABLE platform_google_drive_managed_folders
    DROP CONSTRAINT ck_pgd_folder_not_root,
    DROP CONSTRAINT ck_pgd_folder_not_self,
    MODIFY COLUMN parent_folder_id VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD CONSTRAINT ck_pgd_folder_parent CHECK (
        (folder_id = root_folder_id AND parent_folder_id IS NULL)
        OR (folder_id <> root_folder_id AND parent_folder_id IS NOT NULL AND folder_id <> parent_folder_id)
    );
