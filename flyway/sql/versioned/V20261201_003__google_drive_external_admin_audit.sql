-- Administrative decisions are durable and attributed to the platform owner.
CREATE TABLE platform_google_drive_external_admin_audit (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    grant_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    actor_user_id INT(11) NOT NULL,
    action VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY(id),
    KEY idx_pgdeaa_grant(grant_id,created_at),
    CONSTRAINT fk_pgdeaa_grant FOREIGN KEY(grant_id) REFERENCES platform_google_drive_external_grants(id) ON DELETE RESTRICT,
    CONSTRAINT fk_pgdeaa_actor FOREIGN KEY(actor_user_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT ck_pgdeaa_action CHECK(action IN ('REVOCATION_REQUESTED','ABSENCE_CONFIRMED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
