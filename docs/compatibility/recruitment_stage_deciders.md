# Recruitment: final deciders per stage

Database owns the additive `recruitment_stage_deciders` table. API recruitment is the only
intended reader and writer. Front uses API contracts; Coddy has no role.

Each row designates either an internal user (`users.id` through `user_community_status`) or a
Community team role, scoped to one Community, process version and stage.

No backfill. A stage without rows keeps the existing manager-only decision behaviour.
Restrictive foreign keys prevent removing a membership or role that is still designated.

## Rollout

1. Apply this migration before enabling the API flag that reads the table.
2. API N-1 keeps working with the additive schema.
3. Recover by disabling the API flag; do not drop a populated table.

No production DDL or deployment is authorized by this change.
