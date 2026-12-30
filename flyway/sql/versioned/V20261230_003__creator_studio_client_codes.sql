-- Creator Studio: a single-use code the artist sends to a client, in place of
-- confirming each person in the studio. Whoever uses it first is linked in
-- creator_studio_client_accounts, and the API deletes the row in the same
-- transaction. Nothing here is a password: it is worth one use.
-- Expansive only: the current API ignores this table and keeps working.
-- Rows still PENDING in creator_studio_client_accounts stay as they are; they
-- grant nothing, and the new API neither lists nor creates them.

-- At most one code per client. The client is the name typed in
-- creator_studio_commissions.client_name, with the same collation. The API
-- drops the code when an order leaves that name, so it never follows a guess.
-- code is kept readable so the artist can copy the same message again.
CREATE TABLE creator_studio_client_codes (
    owner_user_id INT(11) NOT NULL,
    client_name VARCHAR(120) NOT NULL,
    code CHAR(10) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (owner_user_id, client_name),
    UNIQUE KEY uq_cscc_code (code),
    CONSTRAINT fk_cscc_owner FOREIGN KEY (owner_user_id)
        REFERENCES users (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_cscc_client CHECK (CHAR_LENGTH(TRIM(client_name)) > 0),
    -- No 0/O, 1/I/L: people type it from a phone.
    CONSTRAINT ck_cscc_code CHECK (code REGEXP '^[2-9A-HJKMNP-Z]{10}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
