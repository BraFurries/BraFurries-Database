# Recruitment — frozen vote electorate

## Ownership and identity

Database owns both additive tables; API recruitment is the only intended runtime reader/writer.
Front consumes API contracts, has no direct access; Coddy has no recruitment vote responsibility.
The existing 107-table ownership manifest describes the pre-feature baseline, not newly migrated tables.

| Table | Logical/physical PK | Foreign keys |
| --- | --- | --- |
| recruitment_vote_electorates | community_id, application_id, stage_id | same-tenant application stage |
| recruitment_vote_electorate_members | community_id, application_id, stage_id, voter_user_id | same-tenant electorate, same-tenant user membership |

Voter IDs are internal users.id via user_community_status, not Discord snowflakes or account links.
No snapshot or member is transferable during account reconciliation; preserve original identity and membership.
The current sparse-account consolidation path guards user-owned operating data and does not transfer Community memberships.
Restrictive FKs intentionally prevent deleting a membership used as vote evidence, as for existing assessments and ballots.

## Atomic creation and compatibility

Under the application serialization lock, API must create header + all unique eligible members in one transaction.
The count is a completeness assertion: mismatch, missing snapshot, empty/insufficient roster, or unexpected historical assessor/voter must prevent automatic closure.
Only trusted API authorization may resolve eligibility, including active membership, review capability, stage assignment, and exclusion of the candidate.
Membership/role changes after freezing do not add voters; live authorization is still required when voting.
A loss of eligibility can leave a vote unresolved and must be routed to explicit human review; never silently shrink the electorate.
Do not replace or delete a frozen group in normal runtime. No HTTP or Front path has authority to submit arbitrary voter IDs.

Legacy applications/ballots remain unchanged. No backfill from live roles or historic partial votes; absence of a snapshot means no system closure.
No FK is added to existing ballots, preserving previous API contracts and legacy records.
API must enforce the frozen roster for new snapshots before enabling automatic progression. No automatic final publication is implied.

## Rollout and validation

1. Apply reviewed Database migration before deploying API code that queries these tables.
2. Existing API N-1 can run unchanged with the additive schema; keep automatic closure disabled until API N is validated.
3. Verify disposable MariaDB 10.6 smoke and API tests; check schema and Flyway history with separately authorized production procedure.
4. Recover by disabling automatic progression or reverting compatible API code; do not drop populated evidence tables.
   MariaDB DDL is not presumed transactional. Inspect Flyway state and use reviewed recovery if DDL fails partially.

No production DDL, merge or deployment is authorized by this PR.
