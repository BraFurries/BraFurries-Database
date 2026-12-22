# Economy managed from the Coddy site

Migration: `V20261222_005__economy_site_management.sql` (expand only, no DML).

## Changes

| Object | Change | Default / legacy behaviour |
| --- | --- | --- |
| `config_economy.economy_enabled` | economy on/off per guild | `1`: every guild keeps working |
| `config_economy.message_cooldown_seconds` | interval between rewarded messages | `NULL` = Coddy default |
| `community_store.item_description` | text shown in the store | `NULL` |
| `community_store.active` | pause sales | `1` |
| `community_store.archived_at` | soft removal (inventory FK and history stay) | `NULL` |
| `community_store.service_type` / `service_guild_id` / `service_role_id` | `TEMPORARY_ROLE` service | `NULL`: legacy items keep their code-registered handlers |
| `community_store.created_at` / `updated_at` | written by the API (UTC) | `NULL` for legacy rows |
| `economy_message_reward_days` | daily coins-per-message counters | new table |

Existing `config_economy` columns get site semantics: `currency_name`,
`currency_prefix`, `message_points` (coins per message), `daily_max_points`
(daily cap from messages), `transfer_tax` (percentage), `bet_odds_*`
(percent chance per multiplier), `birthday_points`.

## Constraints

- `ck_cs_service_type`: `service_type` is `NULL` or `TEMPORARY_ROLE`.
- `ck_cs_service_shape`: a `TEMPORARY_ROLE` item is a service with guild,
  role and a positive duration.
- No FK from `service_guild_id`: unlinking a guild is never blocked; API and
  Coddy validate the guild against `community_discord`.
- `economy_message_reward_days.guild_id` cascades with `community_discord`.

## Deployment order

1. Apply this migration (old API and Coddy ignore the new columns/table).
2. API (site management endpoints).
3. Coddy (reads the new columns; message rewards; currency names; services).
4. Front.

Rollback = stop using the new features; columns and table can stay.
