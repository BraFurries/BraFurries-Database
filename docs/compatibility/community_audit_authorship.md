# Community audit authorship

The API owns Community administrative audit events; Database owns DDL. Existing actor_user_id is an internal users.id, not a Discord snowflake. The ownership registry lists API as writer and reader; Front consumes the API; Coddy observes external state through API contracts. Historical destructive identity consolidation is not a supported writer.

The migration relaxes only actor_user_id nullability and adds actor_type with HUMAN default and a check requiring HUMAN with a user or SYSTEM without a user. Existing rows retain their author and are HUMAN, including historical automatic action types with a recorded human. Existing indexes and foreign keys are retained. No data is deleted or rewritten by application DML.

## Rollout
1. Validate the migration in disposable MariaDB, including old insert syntax and invalid author pairs.
2. Deploy API compatible readers and Front before generating any SYSTEM rows. The API reader uses the enforced nullability invariant, so it can run against the old and expanded schema.
3. Apply the migration only with separate production authorization and verified physical schema/backup. Inspect SHOW CREATE TABLE and FK/index definitions before and after. DDL can lock the table and is not transactionally reversible.
4. Enable SYSTEM writers only after all readers and schema are verified. Coddy is not a new writer. Do not conflate historical systemGenerated with author type.

Recovery: stop new automatic writes; keep compatible readers and expanded schema. Old readers hide SYSTEM entries, so after the first write do not roll back to them or restore NOT NULL by inventing users. If migration fails, inspect physical schema and Flyway history before recovery; never blindly repair.
