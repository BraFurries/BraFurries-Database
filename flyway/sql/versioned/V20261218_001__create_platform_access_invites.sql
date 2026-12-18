-- Owner-issued, single-use registration invites that carry preset access.
-- Only a SHA-256 digest of the high-entropy link token is stored. Grants are
-- applied by the API at redemption time; nothing here grants access by itself.
CREATE TABLE platform_access_invites (
    id BIGINT(20) NOT NULL AUTO_INCREMENT,
    token_hash CHAR(64) NOT NULL,
    label VARCHAR(120) NOT NULL,
    status VARCHAR(12) NOT NULL DEFAULT 'ACTIVE',
    platform_approval TINYINT(1) NOT NULL DEFAULT 0,
    creator_studio_grant VARCHAR(12) NULL,
    issued_by_user_id INT(11) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    revoked_by_user_id INT(11) NULL,
    revoked_at DATETIME(6) NULL,
    redeemed_by_user_id INT(11) NULL,
    redeemed_at DATETIME(6) NULL,
    -- Whether redemption had to create the official Community membership.
    membership_created TINYINT(1) NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY uq_platform_access_invite_token (token_hash),
    KEY idx_platform_access_invite_status (status, created_at, id),
    KEY idx_platform_access_invite_redeemer (redeemed_by_user_id, redeemed_at),
    CONSTRAINT fk_platform_access_invite_issuer FOREIGN KEY (issued_by_user_id)
        REFERENCES users(id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_platform_access_invite_revoker FOREIGN KEY (revoked_by_user_id)
        REFERENCES users(id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_platform_access_invite_redeemer FOREIGN KEY (redeemed_by_user_id)
        REFERENCES users(id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_platform_access_invite_status CHECK (status IN ('ACTIVE','REDEEMED','REVOKED')),
    CONSTRAINT ck_platform_access_invite_flags CHECK (
        platform_approval IN (0,1) AND membership_created IN (0,1)
    ),
    CONSTRAINT ck_platform_access_invite_studio CHECK (
        creator_studio_grant IS NULL OR creator_studio_grant IN ('FREE','PILOT_PRO')
    ),
    CONSTRAINT ck_platform_access_invite_window CHECK (expires_at > created_at),
    CONSTRAINT ck_platform_access_invite_state CHECK (
        (status = 'ACTIVE' AND revoked_at IS NULL AND revoked_by_user_id IS NULL
            AND redeemed_at IS NULL AND redeemed_by_user_id IS NULL AND membership_created = 0)
        OR (status = 'REVOKED' AND revoked_at IS NOT NULL AND revoked_by_user_id IS NOT NULL
            AND redeemed_at IS NULL AND redeemed_by_user_id IS NULL AND membership_created = 0)
        OR (status = 'REDEEMED' AND redeemed_at IS NOT NULL AND redeemed_by_user_id IS NOT NULL
            AND revoked_at IS NULL AND revoked_by_user_id IS NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Personal platform permissions preset on an invite (catalog-validated).
CREATE TABLE platform_access_invite_permissions (
    invite_id BIGINT(20) NOT NULL,
    permission_code VARCHAR(40) NOT NULL,
    PRIMARY KEY (invite_id, permission_code),
    KEY idx_platform_access_invite_permission_code (permission_code),
    CONSTRAINT fk_platform_access_invite_permission_invite FOREIGN KEY (invite_id)
        REFERENCES platform_access_invites(id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_platform_access_invite_permission_catalog FOREIGN KEY (permission_code)
        REFERENCES platform_permission_catalog(code) ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Community Team roles preset on an invite. The tenant-aware FK keeps the
-- role inside its Community; the API restricts it to the official Community.
-- Deleting a role removes it from invites instead of blocking the deletion.
CREATE TABLE platform_access_invite_roles (
    invite_id BIGINT(20) NOT NULL,
    community_id INT(11) NOT NULL,
    role_id INT(11) NOT NULL,
    PRIMARY KEY (invite_id, role_id),
    KEY idx_platform_access_invite_role (community_id, role_id),
    CONSTRAINT fk_platform_access_invite_role_invite FOREIGN KEY (invite_id)
        REFERENCES platform_access_invites(id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_platform_access_invite_role_same_community FOREIGN KEY (community_id, role_id)
        REFERENCES community_team_roles(community_id, id) ON UPDATE RESTRICT ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
