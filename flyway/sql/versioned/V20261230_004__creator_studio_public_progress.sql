-- Creator Studio: separate queues, a public page with the artist's queue, and
-- progress notices in a Discord channel of theirs.
-- Expansive only: the current API ignores all of it and keeps working.
-- Nothing becomes public by itself: both switches start off, with no rows.

-- An artist may keep one queue for each kind of work (public, patrons...).
CREATE TABLE creator_studio_queues (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    owner_user_id INT(11) NOT NULL,
    name VARCHAR(60) NOT NULL,
    position SMALLINT UNSIGNED NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_csq_owner_id (owner_user_id, id),
    UNIQUE KEY uq_csq_owner_name (owner_user_id, name),
    CONSTRAINT fk_csq_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_csq_name CHECK (CHAR_LENGTH(TRIM(name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- NULL = the artist's main queue. The composite key keeps it their own.
ALTER TABLE creator_studio_commissions
    ADD COLUMN queue_id BIGINT UNSIGNED NULL AFTER art_type_id,
    ADD KEY idx_csc_owner_queue (owner_user_id, queue_id),
    ADD CONSTRAINT fk_csc_queue FOREIGN KEY (owner_user_id, queue_id)
        REFERENCES creator_studio_queues (owner_user_id, id)
        ON DELETE RESTRICT ON UPDATE RESTRICT;

-- How the order appears in the public queue and in the notices. No row = NAME.
ALTER TABLE creator_studio_order_sharing
    ADD COLUMN public_mode VARCHAR(9) NOT NULL DEFAULT 'NAME' AFTER hidden_from_account,
    ADD CONSTRAINT ck_csos_public_mode CHECK (public_mode IN ('NAME', 'ANONYMOUS', 'HIDDEN'));

CREATE TABLE creator_studio_public_queues (
    owner_user_id INT(11) NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 0,
    -- The last part of the public address: brafurries.com.br/fila/<handle>.
    handle VARCHAR(30) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    message VARCHAR(300) NULL,
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (owner_user_id),
    UNIQUE KEY uq_cspq_handle (handle),
    CONSTRAINT fk_cspq_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_cspq_enabled CHECK (enabled IN (0, 1)),
    CONSTRAINT ck_cspq_handle CHECK (handle REGEXP '^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- One channel per artist. The webhook lives in Discord and is created by Coddy;
-- its token and address are never stored here.
CREATE TABLE creator_studio_discord_notices (
    owner_user_id INT(11) NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    guild_id BIGINT NOT NULL,
    guild_name VARCHAR(100) NOT NULL,
    channel_id BIGINT NOT NULL,
    channel_name VARCHAR(100) NOT NULL,
    webhook_id BIGINT NOT NULL,
    display_name VARCHAR(80) NOT NULL,
    language VARCHAR(2) NOT NULL DEFAULT 'pt',
    notify_started TINYINT(1) NOT NULL DEFAULT 0,
    notify_step TINYINT(1) NOT NULL DEFAULT 1,
    notify_finished TINYINT(1) NOT NULL DEFAULT 1,
    -- Why the notices stopped by themselves; cleared when the artist saves.
    last_error_code VARCHAR(64) NULL,
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (owner_user_id),
    CONSTRAINT fk_csdn_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_csdn_flags CHECK (
        enabled IN (0, 1) AND notify_started IN (0, 1)
        AND notify_step IN (0, 1) AND notify_finished IN (0, 1)),
    CONSTRAINT ck_csdn_language CHECK (language IN ('pt', 'en')),
    CONSTRAINT ck_csdn_name CHECK (CHAR_LENGTH(TRIM(display_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- An order that changed and has not been announced yet: how it was before the
-- first change, and when to compare. Undoing a change in time announces nothing.
-- before_done holds the ids of the finished steps, comma separated.
CREATE TABLE creator_studio_pending_notices (
    commission_id BIGINT UNSIGNED NOT NULL,
    owner_user_id INT(11) NOT NULL,
    before_status VARCHAR(20) NOT NULL,
    before_done VARCHAR(1000) NOT NULL DEFAULT '',
    due_at DATETIME(6) NOT NULL,
    PRIMARY KEY (commission_id),
    KEY idx_cspn_due (due_at),
    KEY idx_cspn_owner (owner_user_id, commission_id),
    CONSTRAINT fk_cspn_commission FOREIGN KEY (owner_user_id, commission_id)
        REFERENCES creator_studio_commissions (owner_user_id, id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
