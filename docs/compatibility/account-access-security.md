# Account access security — rollout contract

- Database owns this migration. No production DDL or data migration is performed by application startup.
- Existing users, social identities and historical login-event foreign keys remain intact.
- New credential proofs are API-owned, bound to users.id and auth_version; only a SHA-256 digest of a high-entropy one-time token is stored.
- Email remains unchanged until proof redemption. Password and email mutations revoke prior sessions.
- Google unlink preserves original row and provider subject in the archive columns. The active subject is NULL, freeing the unique active provider/subject key. Discord cannot be detached. No Community links, permissions or ownership change.
- Deploy migration before API; do not run older API writers after unlink is enabled. The old API assumes provider_subject is non-null and queries all identity records. Disable writes/roll back only with a forward-compatible API; never reverse DDL once detached history exists.
- API must bind access tokens to immutable user IDs before email changes can be enabled; old email-only access tokens must not authorize against a future owner of an address.
- Front follows API deployment. Validate via disposable MariaDB and focused API tests. Production execution remains separately authorized.
