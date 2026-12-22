# Configurable guild forms

Migration: `V20261222_009__guild_forms.sql` (expand only, no DML).

| Table | Written by |
| --- | --- |
| `guild_forms` | API |
| `guild_form_versions` | API (insert only) |
| `guild_form_responses` | Coddy (submission and its Discord message), API (decision and effects) |

## Semantics

- Not the Portaria engine. `form_flows` and related tables keep deciding who
  enters a server and are neither read nor changed by this feature.
- A submission locks the `guild_forms` row, then checks status, `closes_at` and
  `submit_limit` with the database clock. `interaction_id` deduplicates retries.
- Editing questions inserts a new version. A person who already opened the
  previous version can still send it; the response points to what they answered.
- Without `review`, responses are `RECEIVED`. With it, they start `PENDING` and
  are decided once.
- `role_status` can be repeated until it settles. `notice_status` is claimed
  (`SENDING`) before the DM and is never replayed when the outcome is unknown.
- Answers are personal data: they stay out of logs and out of the audit log.

## Deployment order

1. Apply this migration (current API, Coddy and Front ignore the new tables).
2. Coddy (publishing, questions, submissions).
3. API (management and decisions).
4. Front.

Rollback = previous versions; the tables can stay. With an older Coddy, buttons
already published stop answering until it returns.
