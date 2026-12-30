-- Creator Studio: the client follows an order by a private link, or by their
-- own account once the artist confirms who they are. The artist decides what
-- the client sees, for every order or for one of them.
-- Expansive only: the current API ignores these tables and keeps working.
-- No seed rows: nothing is shared until an artist asks for it.

-- What clients see when an order has no choice of its own. No row = the
-- column defaults: steps yes, delivery date and queue position no.
CREATE TABLE creator_studio_sharing_defaults (
    owner_user_id INT(11) NOT NULL,
    show_steps TINYINT(1) NOT NULL DEFAULT 1,
    show_due TINYINT(1) NOT NULL DEFAULT 0,
    show_queue TINYINT(1) NOT NULL DEFAULT 0,
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (owner_user_id),
    CONSTRAINT fk_cssdf_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_cssdf_flags CHECK (
        show_steps IN (0, 1) AND show_due IN (0, 1) AND show_queue IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- At most one row per order, created on the first link or choice.
-- link_token is kept readable so the artist can copy the same link again. It
-- opens less than what is already in this database about the same order.
-- NULL link_token = no link. NULL show_* = follow the artist's defaults.
CREATE TABLE creator_studio_order_sharing (
    commission_id BIGINT UNSIGNED NOT NULL,
    owner_user_id INT(11) NOT NULL,
    link_token CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    link_created_at DATETIME(6) NULL,
    hidden_from_account TINYINT(1) NOT NULL DEFAULT 0,
    show_steps TINYINT(1) NULL,
    show_due TINYINT(1) NULL,
    show_queue TINYINT(1) NULL,
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (commission_id),
    UNIQUE KEY uq_csos_link (link_token),
    KEY idx_csos_owner (owner_user_id, commission_id),
    CONSTRAINT fk_csos_commission FOREIGN KEY (owner_user_id, commission_id)
        REFERENCES creator_studio_commissions (owner_user_id, id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_csos_link CHECK (
        (link_token IS NULL AND link_created_at IS NULL)
        OR (link_token IS NOT NULL AND CHAR_LENGTH(link_token) = 64
            AND link_created_at IS NOT NULL)),
    CONSTRAINT ck_csos_flags CHECK (
        hidden_from_account IN (0, 1)
        AND (show_steps IS NULL OR show_steps IN (0, 1))
        AND (show_due IS NULL OR show_due IN (0, 1))
        AND (show_queue IS NULL OR show_queue IN (0, 1)))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- A person asks from an order's link (PENDING) and sees nothing more until the
-- artist confirms (LINKED). Declining, unlinking and leaving delete the row.
-- The client is the name typed in creator_studio_commissions.client_name, with
-- the same collation. The API deletes the row with that client's last order and
-- NEVER moves it to another name: a link must not follow a guess.
CREATE TABLE creator_studio_client_accounts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    owner_user_id INT(11) NOT NULL,
    client_name VARCHAR(120) NOT NULL,
    user_id INT(11) NOT NULL,
    status VARCHAR(8) NOT NULL DEFAULT 'PENDING',
    -- MariaDB UNIQUE admits multiple NULLs: one confirmed account per client.
    linked_client_name VARCHAR(120) AS
        (CASE WHEN status = 'LINKED' THEN client_name ELSE NULL END) PERSISTENT,
    requested_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    linked_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_csca_request (owner_user_id, client_name, user_id),
    UNIQUE KEY uq_csca_one_account (owner_user_id, linked_client_name),
    KEY idx_csca_user (user_id, status),
    CONSTRAINT fk_csca_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_csca_user FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_csca_client CHECK (CHAR_LENGTH(TRIM(client_name)) > 0),
    CONSTRAINT ck_csca_self CHECK (user_id <> owner_user_id),
    CONSTRAINT ck_csca_status CHECK (
        (status = 'PENDING' AND linked_at IS NULL)
        OR (status = 'LINKED' AND linked_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
