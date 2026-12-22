# Scheduled messages and themes

Migration: `V20261222_006__scheduled_messages_and_themes.sql` (expand only, no DML).

| Table | Purpose |
| --- | --- |
| `guild_message_templates` | reusable webhook messages, shared per guild |
| `guild_message_schedules` | one-off and recurring messages, with the next occurrence in UTC |
| `guild_message_deliveries` | attempts of manual and scheduled sends, without the message text |
| `discord_theme_schedules` | scheduled application and/or return of a Discord theme |

## Semantics

- The API is the only reader and writer. Coddy never touches these tables.
- `guild_id` is a Discord snowflake referencing `community_discord.guild_id`.
- An occurrence is claimed by moving `next_run_at` and inserting the delivery in
  one transaction, before Discord is called. `uq_gmd_occurrence` is the last
  barrier against sending the same occurrence twice.
- `SENDING` rows left by a crash become `UNCONFIRMED`; they are never replayed.
- Theme effects keep using `discord_theme_operations` and its unique key.
- `ON DELETE RESTRICT` on themes only affects physical deletes; the API
  soft-deletes themes and refuses while a schedule is open.

## Deployment order

1. Apply this migration (current API, Coddy and Front ignore the new tables).
2. Coddy (reading and editing sent webhook messages).
3. API (management endpoints and the scheduler).
4. Front.

The API must not be published before the migration: its scheduler reads these
tables. Rollback = previous API version; the tables can stay.
