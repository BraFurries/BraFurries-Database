-- Account credential changes: short-lived, hashed proof bound to immutable users.id
-- and auth_version. A pending e-mail change never changes the login address.
CREATE TABLE user_account_security_challenges (
    id BIGINT(20) NOT NULL AUTO_INCREMENT,
    user_id INT(11) NOT NULL,
    purpose VARCHAR(24) NOT NULL,
    token_hash CHAR(64) NOT NULL,
    auth_version BIGINT(20) NOT NULL,
    target_email VARCHAR(255) NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    expires_at DATETIME(6) NOT NULL,
    used_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_account_security_token_hash (token_hash),
    KEY idx_account_security_user_purpose (user_id, purpose, created_at),
    KEY idx_account_security_expiry (expires_at),
    CONSTRAINT fk_account_security_user FOREIGN KEY (user_id)
        REFERENCES users(id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_account_security_purpose CHECK (purpose IN ('PASSWORD_CHANGE','EMAIL_CHANGE')),
    CONSTRAINT ck_account_security_payload CHECK (
        (purpose = 'PASSWORD_CHANGE' AND target_email IS NULL)
        OR (purpose = 'EMAIL_CHANGE' AND (target_email IS NOT NULL OR used_at IS NOT NULL))
    ),
    CONSTRAINT ck_account_security_expiry CHECK (expires_at > created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Retain the immutable audit FK and original provider subject while releasing
-- the active unique key. Discord identities may never enter this state.
ALTER TABLE user_social_identities
    MODIFY COLUMN provider_subject VARCHAR(128) NULL,
    ADD COLUMN unlinked_provider_subject VARCHAR(128) NULL,
    ADD COLUMN unlinked_at DATETIME(6) NULL,
    ADD CONSTRAINT ck_social_identity_link_state CHECK (
        (provider_subject IS NOT NULL AND unlinked_at IS NULL AND unlinked_provider_subject IS NULL)
        OR (provider = 'google' AND provider_subject IS NULL AND unlinked_at IS NOT NULL
            AND unlinked_provider_subject IS NOT NULL AND login_enabled = 0)
    );
