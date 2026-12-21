# Recruitment: automatic stage decisions

Migration `V20261221_001__recruitment_automatic_stage_decisions.sql`. Purely additive: no DML,
no backfill, no dropped data. Database owns the schema; the API recruitment module is the only
intended reader and writer. Front uses API contracts; Coddy has no role.

## Changes

- `recruitment_stage_assessments.verdict` (`APPROVE`/`REJECT`, nullable): reviewer opinion on the
  stage. NULL for every existing row and for score-only stages. It is never a decision by itself.
- `recruitment_stage_attempt_policies.auto_approve_percentage` (nullable, greater than
  `passing_percentage`, up to 100): second exam threshold. NULL keeps the rigid cut-off.
- `recruitment_stage_decisions`: `ck_rsd_source` and `ck_rsd_actor_type` accept the system
  sources `SCORE_THRESHOLD`, `REVIEWER_VERDICT` and `REVIEWER_QUORUM`. Overrides stay `HUMAN`.

## Rollout

1. Apply this migration before deploying the API that writes the new columns.
2. API N-1 keeps working: it never reads or writes the new columns and sources.
3. The API behaviour is behind a flag that defaults to off.
4. Recovery: turn the API flag off. Do not drop the columns or tighten the constraints while
   rows with the new sources or verdicts exist.

No production DDL or deployment is authorized by this change.
