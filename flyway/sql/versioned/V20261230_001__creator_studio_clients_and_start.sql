-- Creator Studio: when an order went into production, and the artist's own
-- note about each client.
-- Expansive only: the current API ignores both and keeps working.

-- NULL means "unknown" or "not started". Existing orders are NOT backfilled:
-- the real date was never recorded and must not be invented.
ALTER TABLE creator_studio_commissions
    ADD COLUMN started_at DATETIME(6) NULL DEFAULT NULL AFTER updated_at,
    ADD KEY idx_csc_client (owner_user_id, client_name);

-- PRIVATE to owner_user_id. The client is not an account: it is the name the
-- artist typed in creator_studio_commissions.client_name, compared with the
-- same collation, so there is no foreign key to it. The API removes the note
-- with the last order of that client, retention purge included.
CREATE TABLE creator_studio_client_notes (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    owner_user_id INT(11) NOT NULL,
    client_name VARCHAR(120) NOT NULL,
    notes VARCHAR(2000) NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_cscn_owner_client (owner_user_id, client_name),
    CONSTRAINT fk_cscn_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_cscn_client CHECK (CHAR_LENGTH(TRIM(client_name)) > 0),
    CONSTRAINT ck_cscn_notes CHECK (CHAR_LENGTH(TRIM(notes)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
