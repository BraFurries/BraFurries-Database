# Recruitment result: waiting list, archiving and re-application (V20261222_001)

Expand-only migration; no DML. Apply **before** deploying the API that reads/writes these columns.

- `recruitment_applications`: `waitlist_position`, `archived_at`; status gains `WAITLISTED` and
  `ARCHIVED`; `ck_ra_waitlist` / `ck_ra_archived` keep position/timestamp consistent with status.
- `uq_ra_process_candidate` is replaced by `uq_ra_active_process_candidate` over
  `(community_id, process_id, candidate_user_id, active_slot)`. `active_slot` is a STORED
  generated column (`1`, or `NULL` when archived), so archived applications keep history and
  free the candidate to apply again.
- `recruitment_processes.reapply_cooldown_days` (NULL = no automatic re-application).

Compatibility: an API from before this migration keeps working (it never writes the new
columns and the one-active-application rule is stricter-or-equal). An API from after it requires
the migration.

Recovery: archived applications can be returned to `REJECTED` (clear `archived_at`) only while
the candidate has no other active application for the same process.
