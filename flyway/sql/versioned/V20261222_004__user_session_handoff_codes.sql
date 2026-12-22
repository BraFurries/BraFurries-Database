-- Expand only. One-time codes that let an already signed-in BraFurries session
-- open an independent session on another first-party origin (initially
-- https://coddy.brafurries.com.br) without logging in again. No DML, no backfill.
--
-- Only the SHA-256 of the code is stored. Each code is bound to the target
-- origin and to a PKCE S256 challenge (the verifier never leaves the target
-- origin), lives for about a minute and is consumed once (`consumed_at`).
-- `issued_auth_version` snapshots users.auth_version: a password or security
-- change between issue and exchange invalidates the code. `persistent` mirrors
-- whether the issuing session keeps a refresh token ("lembrar de mim").
-- The API writes created_at/expires_at/consumed_at in UTC explicitly (the
-- column default is server-local time and is only a fallback).
-- Rows are disposable after expiry; deleting a user drops its codes.
CREATE TABLE `user_session_handoff_codes` (
  `id` BIGINT(20) NOT NULL AUTO_INCREMENT,
  `code_hash` CHAR(64) NOT NULL,
  `user_id` INT(11) NOT NULL,
  `target_origin` VARCHAR(255) NOT NULL,
  `code_challenge` VARCHAR(128) NOT NULL,
  `issued_auth_version` BIGINT(20) NOT NULL,
  `persistent` TINYINT(1) NOT NULL DEFAULT 1,
  `created_at` DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `expires_at` DATETIME(6) NOT NULL,
  `consumed_at` DATETIME(6) NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_ushc_code_hash` (`code_hash`),
  KEY `idx_ushc_expires` (`expires_at`),
  KEY `idx_ushc_user` (`user_id`),
  CONSTRAINT `fk_ushc_user` FOREIGN KEY (`user_id`)
    REFERENCES `users` (`id`) ON UPDATE RESTRICT ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
