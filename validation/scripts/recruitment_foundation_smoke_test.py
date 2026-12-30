#!/usr/bin/env python3
"""Test recruitment foundation on a fixed disposable MariaDB 10.6 only.

Verifies baseline + new migration, duplicate candidacies, and actual cross-tenant
and cross-version FK rejection. This is not an API authorization test.
"""
from __future__ import annotations

import sys

from smoke_test import (
    DATABASE_NAME, DATABASE_PASSWORD, DATABASE_USER, SmokeFailure,
    assert_no_resources_remain, compose, down, query, require_equal,
    safety_preflight, start_empty_database,
)

MIGRATION_VERSION = "20261021.001"
REVISION_MIGRATION_VERSION = "20261022.001"
APPLICATION_MIGRATION_VERSION = "20261022.002"
HUMAN_REVIEW_MIGRATION_VERSION = "20261022.003"
DECISIONS_MIGRATION_VERSION = "20261022.004"
VOTES_MIGRATION_VERSION = "20261023.001"
ATTEMPTS_MIGRATION_VERSION = "20261023.002"
GRADES_MIGRATION_VERSION = "20261023.003"
OBJECTIVE_DECISIONS_VERSION = "20261023.004"
SCORE_VISIBILITY_VERSION = "20261023.005"
INTEGRITY_EVENTS_VERSION = "20261023.006"
REINSTATEMENTS_VERSION = "20261023.007"
AUTOSAVE_VERSION = "20261023.008"
INCIDENT_NOTICES_VERSION = "20261023.009"


def execute(sql: str, *, check: bool = True):
    return compose(
        "exec", "--no-TTY", "mariadb", "mariadb",
        "--host=127.0.0.1", f"--user={DATABASE_USER}",
        f"--password={DATABASE_PASSWORD}", f"--database={DATABASE_NAME}",
        "--execute=" + sql, check=check,
    )


def count(sql: str, expected: int, description: str) -> None:
    require_equal(query(sql), str(expected), description)


def rejected(sql: str, description: str, *, error_code: int) -> None:
    result = execute(sql, check=False)
    output = (result.stdout + result.stderr).lower()
    if result.returncode == 0 or f"error {error_code} (" not in output:
        raise SmokeFailure(
            f"{description}: expected MariaDB constraint rejection, "
            f"returncode={result.returncode}, output={output[:600]}"
        )
    print(f"PASS: {description}")


def assert_drive_collaborator_uniqueness() -> None:
    # Real MariaDB checks on disposable fixture rows, not production.
    execute("INSERT INTO users (id,username) VALUES (90601,'drive_collaborator_a'),(90602,'drive_collaborator_b'),(90603,'drive_collaborator_c')")
    def grant(number: int, actor: int, subject: str, status: str) -> str:
        return (
            "INSERT INTO platform_google_drive_external_grants "
            "(id,google_subject,root_folder_id,anchor_folder_id,parent_folder_id,file_id,actor_user_id,"
            "recipient_subject,recipient_email,permission_id,google_role,status,expires_at) VALUES "
            f"('00000000-0000-4000-8000-{number:012d}','institution','root_folder','anchor_folder','parent_folder','file_123',"
            f"{actor},'{subject}','{subject}@gmail.com','permission_{number}','writer','{status}',UTC_TIMESTAMP(6)+INTERVAL 30 MINUTE)"
        )
    try:
        execute(grant(1, 90601, 'membera', 'ACTIVE'))
        execute(grant(2, 90602, 'memberb', 'ACTIVE'))
        count("SELECT COUNT(*) FROM platform_google_drive_external_grants WHERE status='ACTIVE'", 2, "Two simultaneous collaborators")
        rejected(grant(3, 90601, 'membera', 'ACTIVE'), "Duplicate active recipient", error_code=1062)
        execute(grant(4, 90603, 'memberc', 'GRANTING'))
        rejected("UPDATE platform_google_drive_external_grants SET status='REVOKING' WHERE recipient_subject='membera'",
                 "Grant and revoke cannot mutate one ACL simultaneously", error_code=1062)
        execute("UPDATE platform_google_drive_external_grants SET status='ACTIVE' WHERE recipient_subject='memberc'")
        execute("UPDATE platform_google_drive_external_grants SET status='REVOKING' WHERE recipient_subject='membera'")
        rejected("UPDATE platform_google_drive_external_grants SET status='REVOKING' WHERE recipient_subject='memberb'",
                 "Two revocations cannot mutate one ACL simultaneously", error_code=1062)
        execute("UPDATE platform_google_drive_external_grants SET status='REVOKED' WHERE recipient_subject='membera'")
        execute("UPDATE platform_google_drive_external_grants SET status='REVOKING' WHERE recipient_subject='memberb'")
        count("SELECT COUNT(*) FROM platform_google_drive_external_grants WHERE recipient_subject='memberc' AND status='ACTIVE'", 1,
              "Revoking one collaborator leaves others active")
    finally:
        execute("DELETE FROM platform_google_drive_external_grants WHERE google_subject='institution' AND file_id='file_123'")
        execute("DELETE FROM users WHERE id IN (90601,90602,90603)")


def assert_portaria_clarification_uniqueness() -> None:
    """Real MariaDB semantics: only one unfinished ticket, unlimited closed history."""
    execute("INSERT INTO communities (id,name) VALUES (90501,'Ticket Fixture')")
    execute("INSERT INTO community_discord (id,community_id,name,guild_id) "
            "VALUES (90501,90501,'Ticket Guild',90501001)")
    execute("INSERT INTO form_flows (id,name,type,server_guild_id,target_channel_id) "
            "VALUES (90501,'Portaria fixture','portaria',90501001,90501999)")
    execute("INSERT INTO form_submissions (id,flow_id,user_id,guild_id,channel_id) "
            "VALUES (90501,90501,90501777,90501001,90501999),"
            "(90502,90501,90501777,90501001,90501999)")
    execute("INSERT INTO portaria_clarification_tickets "
            "(id,community_id,guild_id,submission_id,applicant_discord_user_id,"
            "requested_by_discord_user_id,reason) "
            "VALUES (90501,90501,90501001,90501,90501777,90501888,"
            "'Esclarecimento inicial de portaria')")
    rejected(
        "INSERT INTO portaria_clarification_tickets "
        "(id,community_id,guild_id,submission_id,applicant_discord_user_id,"
        "requested_by_discord_user_id,reason) "
        "VALUES (90502,90501,90501001,90502,90501777,90501888,"
        "'Segundo ticket indevido ainda aberto')",
        "Unique generated key rejects parallel applicant tickets across submissions",
        error_code=1062,
    )
    execute("UPDATE portaria_clarification_tickets SET status='CLOSED', "
            "discord_channel_id=90501234,opened_at=UTC_TIMESTAMP(6),"
            "closed_at=UTC_TIMESTAMP(6),"
            "closed_by_discord_user_id=90501888,"
            "close_reason='Conversa encerrada com atendimento concluido' "
            "WHERE id=90501")
    execute("INSERT INTO portaria_clarification_tickets "
            "(id,community_id,guild_id,submission_id,applicant_discord_user_id,"
            "requested_by_discord_user_id,reason) "
            "VALUES (90502,90501,90501001,90502,90501777,90501888,"
            "'Segundo atendimento depois do encerramento')")
    count(
        "SELECT COUNT(*) FROM portaria_clarification_tickets "
        "WHERE community_id=90501 AND applicant_discord_user_id=90501777",
        2, "closed history preserved while next ticket can open",
    )



def assert_unified_temp_roles() -> None:
    """Legacy reward survives in-place DDL; manual history shares exactly one table."""
    count(
        "SELECT COUNT(*) FROM user_temp_roles WHERE id=90503 "
        "AND community_id=90503 AND guild_id=90503001 "
        "AND discord_user_id=90503777 AND grant_source='LEGACY' "
        "AND disc_community_id=90503 AND disc_user_id=90503 AND status='ACTIVE'",
        1, "existing legacy grant and identity foreign keys survive migration",
    )
    count(
        "SELECT COUNT(*) FROM user_temp_roles WHERE id=90503 "
        "AND created_at IS NULL AND updated_at IS NULL AND applied_at IS NULL",
        1, "legacy grant must not acquire fictional creation or Discord application dates",
    )
    execute(
        "INSERT INTO user_temp_roles "
        "(disc_community_id,disc_user_id,community_id,guild_id,discord_user_id,"
        "role_id,expiring_date,reason,request_id,grant_source,sync_status,"
        "created_by_user_id,updated_by_user_id) VALUES "
        "(90503,NULL,90503,90503001,90503777,90503444,'2030-01-02',"
        "'Concessao excepcional autorizada','c7628626-2645-4dfa-9fcd-000000000001',"
        "'MANUAL','PENDING',90503,90503)"
    )
    rejected(
        "INSERT INTO user_temp_roles "
        "(disc_community_id,disc_user_id,community_id,guild_id,discord_user_id,"
        "role_id,expiring_date,reason,request_id,grant_source,sync_status,"
        "created_by_user_id,updated_by_user_id) VALUES "
        "(90503,NULL,90503,90503001,90503777,90503444,'2030-01-03',"
        "'Outra concessao indevida','c7628626-2645-4dfa-9fcd-000000000002',"
        "'MANUAL','PENDING',90503,90503)",
        "only one active manual grant for a community/guild/user/role",
        error_code=1062,
    )
    count(
        "SELECT COUNT(*) FROM user_temp_roles WHERE disc_community_id=90503",
        2, "manual grant and legacy reward coexist in the unified ledger",
    )
    execute(
        "UPDATE user_temp_roles SET status='CANCELLED' "
        "WHERE grant_source='MANUAL' AND disc_community_id=90503"
    )
    execute(
        "INSERT INTO user_temp_roles "
        "(disc_community_id,disc_user_id,community_id,guild_id,discord_user_id,"
        "role_id,expiring_date,reason,request_id,grant_source,sync_status,"
        "created_by_user_id,updated_by_user_id) VALUES "
        "(90503,NULL,90503,90503001,90503777,90503444,'2030-01-03',"
        "'Nova concessao excepcional','c7628626-2645-4dfa-9fcd-000000000003',"
        "'MANUAL','PENDING',90503,90503)"
    )
    count(
        "SELECT COUNT(*) FROM user_temp_roles WHERE disc_community_id=90503",
        3, "canceled manual grant remains in history after a new grant opens",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='community_temporary_role_grants'",
        0, "there is no shadow manual role grant table",
    )



def assert_role_tool_tenant_and_concurrency() -> None:
    """Verify physical tenant isolation and a single active role job per guild."""
    execute("INSERT INTO communities (id,name) VALUES (90506,'Second Role Fixture')")
    execute("INSERT INTO community_discord (id,community_id,name,guild_id) "
            "VALUES (90506,90506,'Second Role Guild',90506001)")
    execute("INSERT INTO guild_role_tool_operations "
            "(id,community_id,guild_id,operation_key,operation_type,"
            "actor_user_id,actor_discord_user_id,role_id) VALUES "
            "(910001,90503,90503001,'job-one','BULK_ADD',90503,90503777,90503444)")
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,"
        "actor_user_id,actor_discord_user_id,role_id) VALUES "
        "(90503,90503001,'job-two','BULK_ADD',90503,90503777,90503444)",
        "only one PENDING or RUNNING role tool per guild",
        error_code=1062,
    )
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,"
        "actor_user_id,actor_discord_user_id,role_id,status) VALUES "
        "(90506,90503001,'cross-tenant','BULK_ADD',90503,90503777,90503444,'SUCCEEDED')",
        "operation Community must match guild owning Community",
        error_code=1452,
    )
    execute("UPDATE guild_role_tool_operations "
            "SET status='SUCCEEDED' WHERE id=910001")
    execute("INSERT INTO guild_role_tool_operations "
            "(id,community_id,guild_id,operation_key,operation_type,"
            "actor_user_id,actor_discord_user_id,role_id) VALUES "
            "(910002,90503,90503001,'job-two','BULK_ADD',90503,90503777,90503444)")
    count("SELECT COUNT(*) FROM guild_role_tool_operations WHERE guild_id=90503001",
          2, "completed jobs release the one-active-guild lock while preserving history")
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,"
        "actor_user_id,actor_discord_user_id,role_id,source_operation_id) VALUES "
        "(90506,90506001,'cross-tenant-source','RECOVERY_APPLY',"
        "90503,90503777,90503444,910001)",
        "recovery source operation cannot reference another Community",
        error_code=1452,
    )
    rejected(
        "INSERT INTO guild_role_tool_audit "
        "(operation_id,community_id,guild_id,actor_user_id,event_type) VALUES "
        "(910001,90506,90506001,90503,'REQUESTED')",
        "role audit cannot use another Community or guild",
        error_code=1452,
    )
    execute("INSERT INTO guild_role_tool_audit "
            "(operation_id,community_id,guild_id,actor_user_id,event_type) VALUES "
            "(910001,90503,90503001,90503,'SUCCEEDED')")
    count("SELECT COUNT(*) FROM guild_role_tool_audit "
          "WHERE operation_id=910001 AND community_id=90503 AND guild_id=90503001",
          1, "same-Community job audit persists")

    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='guild_role_tool_operations' "
        "AND COLUMN_NAME IN ('source_role_id','removed_count')",
        2, "source-role and removal counter are available",
    )
    count(
        "SELECT COUNT(*) FROM guild_role_tool_operations "
        "WHERE id IN (910001,910002) AND source_role_id IS NULL AND removed_count=0",
        2, "legacy operations retain their prior state",
    )
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,actor_user_id,"
        "actor_discord_user_id,role_id,source_role_id,preview_fingerprint,status) "
        "VALUES (90503,90503001,'invalid-same-role','ROLE_MIGRATE',"
        "90503,90503777,90503444,90503444,REPEAT('a',64),'SUCCEEDED')",
        "a migration cannot use the same origin and destination",
        error_code=4025,
    )
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,actor_user_id,"
        "actor_discord_user_id,role_id,preview_fingerprint,status) "
        "VALUES (90503,90503001,'invalid-no-origin','ROLE_MIGRATE',"
        "90503,90503777,90503444,REPEAT('a',64),'SUCCEEDED')",
        "migration requires a source role",
        error_code=4025,
    )
    execute("UPDATE guild_role_tool_operations SET status='SUCCEEDED' WHERE id=910002")
    for key, columns, values, message in (
        ("clone-no-source", "role_id", "90503445", "a clone requires a source role"),
        ("clone-same-role", "role_id,source_role_id", "90503444,90503444",
         "a clone cannot target its own source"),
        ("clone-no-target", "source_role_id", "90503444",
         "a clone needs an existing destination or a name for the new role"),
    ):
        rejected(
            "INSERT INTO guild_role_tool_operations "
            "(community_id,guild_id,operation_key,operation_type,actor_user_id,"
            f"actor_discord_user_id,preview_fingerprint,status,{columns}) "
            f"VALUES (90503,90503001,'{key}','ROLE_CLONE',90503,90503777,"
            f"REPEAT('d',64),'SUCCEEDED',{values})",
            message,
            error_code=4025,
        )
    execute(
        "INSERT INTO guild_role_tool_operations "
        "(id,community_id,guild_id,operation_key,operation_type,actor_user_id,"
        "actor_discord_user_id,source_role_id,new_role_name,preview_fingerprint) "
        "VALUES (910010,90503,90503001,'clone-role','ROLE_CLONE',90503,90503777,"
        "90503444,'Cargo clonado',REPEAT('d',64))"
    )
    execute("UPDATE guild_role_tool_operations "
            "SET role_id=90503446, status='SUCCEEDED' WHERE id=910010")
    count(
        "SELECT COUNT(*) FROM guild_role_tool_operations "
        "WHERE id=910010 AND role_id=90503446 AND new_role_name='Cargo clonado'",
        1, "a clone stores the created role next to the requested name",
    )
    execute(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,actor_user_id,"
        "actor_discord_user_id,role_id,source_role_id,preview_fingerprint) "
        "VALUES (90503,90503001,'move-roles','ROLE_MIGRATE',90503,90503777,"
        "90503445,90503444,REPEAT('b',64))"
    )
    count(
        "SELECT COUNT(*) FROM guild_role_tool_operations "
        "WHERE operation_type='ROLE_MIGRATE' AND source_role_id=90503444 "
        "AND role_id=90503445 AND removed_count=0",
        1, "role transfers are persisted and default removal count is zero",
    )
    rejected(
        "INSERT INTO guild_role_tool_operations "
        "(community_id,guild_id,operation_key,operation_type,actor_user_id,"
        "actor_discord_user_id,role_id,source_role_id,preview_fingerprint) "
        "VALUES (90503,90503001,'parallel-move','ROLE_MIGRATE',"
        "90503,90503777,90503446,90503444,REPEAT('c',64))",
        "role migration is mutually exclusive with all other role jobs",
        error_code=1062,
    )



def run() -> None:
    down()
    start_empty_database()
    # Seed one legacy grant before this migration, proving preservation
    # of real foreign keys and backfill of canonical Discord IDs.
    compose(
        "run", "--rm", "--no-deps", "flyway",
        "-locations=filesystem:/flyway/baseline,filesystem:/flyway/official",
        "-target=20261029.005", "migrate",
    )
    execute("INSERT INTO communities (id,name) VALUES (90503,'Legacy Role Fixture')")
    execute("INSERT INTO community_discord (id,community_id,name,guild_id) "
            "VALUES (90503,90503,'Legacy Guild',90503001)")
    execute("INSERT INTO users (id,username) VALUES (90503,'legacy_role_fixture')")
    execute("INSERT INTO user_discord (id,user_id,discord_user_id,username) "
            "VALUES (90503,90503,90503777,'legacy_member')")
    execute("INSERT INTO user_temp_roles "
            "(id,disc_community_id,disc_user_id,role_id,expiring_date,reason) "
            "VALUES (90503,90503,90503,90503444,'2030-01-01','Legacy reward')")
    # The physical baseline already contains blacklisted_games, with a FK to
    # community_discord. Seed distinct guilds before the global import.
    execute("INSERT INTO communities (id,name) VALUES "
            "(90504,'Record Fixture 2'),(90505,'Record Fixture 3')")
    execute("INSERT INTO community_discord (id,community_id,name,guild_id) VALUES "
            "(90504,90504,'Record Guild 2',90503002),"
            "(90505,90505,'Record Guild 3',90503003)")
    execute("INSERT INTO blacklisted_games (server_guild_id, game_name) VALUES "
            "(90503001,'Visual Studio Code'),(90503002,'visual studio code'),"
            "(90503002,'  Jogo importado  '),(90503003,'0')")
    compose(
        "run", "--rm", "--no-deps", "flyway",
        "-locations=filesystem:/flyway/baseline,filesystem:/flyway/official",
        "migrate",
    )
    assert_unified_temp_roles()
    count(
        "SELECT COUNT(*) FROM record_global_blacklisted_games",
        2, "legacy exclusions across guilds become one global set",
    )
    count(
        "SELECT COUNT(*) FROM record_global_blacklisted_games "
        "WHERE game_name IN ('visual studio code','Jogo importado')",
        2, "global migration is case-insensitive and trims legacy names",
    )
    count(
        "SELECT COUNT(*) FROM blacklisted_games",
        4, "global migration preserves all legacy guild rows for rollback",
    )
    assert_role_tool_tenant_and_concurrency()
    # Creator Studio's nine tables are a mandatory part of this review branch,
    # unlike the independent optional migrations listed below.
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE' "
        "AND TABLE_NAME IN ("
        "'creator_studio_subscriptions','creator_studio_subscription_events',"
        "'creator_studio_stage_definitions','creator_studio_workflows',"
        "'creator_studio_workflow_steps','creator_studio_art_types',"
        "'creator_studio_commissions','creator_studio_commission_steps',"
        "'creator_studio_reference_links')",
        9, "Creator Studio's nine foundation tables exist",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE' "
        "AND TABLE_NAME='creator_studio_activity'",
        1, "Creator Studio private activity timeline exists",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.STATISTICS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='creator_studio_commissions' "
        "AND INDEX_NAME='idx_csc_retention' "
        "AND ((SEQ_IN_INDEX=1 AND COLUMN_NAME='status') "
        "OR (SEQ_IN_INDEX=2 AND COLUMN_NAME='completed_at') "
        "OR (SEQ_IN_INDEX=3 AND COLUMN_NAME='id'))",
        3, "Creator Studio retention index has status/completed_at/id order",
    )
    # Synthetic Creator Studio entitlement and cross-artist isolation checks.
    execute(
        "INSERT INTO users (id,display_name) VALUES "
        "(99601,'Artist One'),(99602,'Artist Two'),(99603,'Studio Owner')"
    )
    execute(
        "INSERT INTO creator_studio_client_notes(owner_user_id,client_name,notes) "
        "VALUES (99601,'Duda','Nota A'),(99602,'Duda','Nota B')"
    )
    rejected(
        "INSERT INTO creator_studio_client_notes(owner_user_id,client_name,notes) "
        "VALUES (99601,'duda','Outra')",
        "one note per client for each artist, whatever the letter case", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_client_notes(owner_user_id,client_name,notes) "
        "VALUES (99601,'Teo','  ')",
        "an empty client note is not stored", error_code=4025,
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='creator_studio_commissions' AND COLUMN_NAME='started_at' "
        "AND IS_NULLABLE='YES'",
        1, "an order can have an unknown start",
    )
    execute(
        "INSERT INTO creator_studio_subscriptions "
        "(user_id,tier,source_kind,status,starts_at,expires_at,issued_by_user_id) "
        "VALUES (99601,'FREE','INVITE','ACTIVE',"
        "DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 1 DAY),NULL,99603)"
    )
    execute(
        "INSERT INTO creator_studio_subscriptions "
        "(user_id,tier,source_kind,status,starts_at,expires_at,issued_by_user_id) "
        "VALUES (99602,'PRO','PILOT','ACTIVE',"
        "DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 1 DAY),NULL,99603)"
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_subscriptions "
        "WHERE user_id IN (99601,99602) AND status='ACTIVE' "
        "AND starts_at<=UTC_TIMESTAMP(6) "
        "AND (expires_at IS NULL OR expires_at>UTC_TIMESTAMP(6))",
        2, "explicitly invited Free and lifetime Pro pilot users have access",
    )
    rejected(
        "INSERT INTO creator_studio_subscriptions "
        "(user_id,tier,source_kind,status,starts_at,expires_at,issued_by_user_id) "
        "VALUES (99603,'FREE','PILOT','ACTIVE',"
        "UTC_TIMESTAMP(6),NULL,99603)",
        "pilot cannot be downgraded to Free", error_code=4025,
    )
    rejected(
        "INSERT INTO creator_studio_subscriptions "
        "(user_id,tier,source_kind,status,starts_at,expires_at,issued_by_user_id) "
        "VALUES (99603,'PRO','BILLING','ACTIVE',"
        "UTC_TIMESTAMP(6),NULL,99603)",
        "paid Pro requires a finite billing entitlement", error_code=4025,
    )
    rejected(
        "INSERT INTO creator_studio_subscriptions "
        "(user_id,tier,source_kind,status,starts_at,expires_at,issued_by_user_id) "
        "VALUES (99603,'PRO','PILOT','ACTIVE',"
        "UTC_TIMESTAMP(6),DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 1 DAY),99603)",
        "pilot Pro must have no expiration", error_code=4025,
    )
    execute(
        "INSERT INTO creator_studio_stage_definitions "
        "(id,owner_user_id,name) VALUES "
        "(9960101,99601,'Sketch'),(9960201,99602,'Sketch')"
    )
    execute(
        "INSERT INTO creator_studio_workflows "
        "(id,owner_user_id,name,is_default) VALUES "
        "(9960101,99601,'Default',1)"
    )
    rejected(
        "INSERT INTO creator_studio_workflow_steps "
        "(owner_user_id,workflow_id,stage_definition_id,name,position) "
        "VALUES (99601,9960101,9960201,'Sketch from wrong artist',1)",
        "workflow cannot borrow another artist's stage", error_code=1452,
    )
    execute(
        "INSERT INTO creator_studio_commissions "
        "(id,owner_user_id,title,client_name,requested_on) "
        "VALUES (9960101,99601,'Sample','Client Example',CURRENT_DATE())"
    )
    execute(
        "INSERT INTO creator_studio_activity "
        "(owner_user_id,commission_id,event_kind,description,occurred_on) "
        "VALUES (99601,9960101,'REVISION_REQUEST','Adjust the pose',CURRENT_DATE())"
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_activity "
        "WHERE owner_user_id=99601 AND commission_id=9960101",
        1, "Creator artist can log a private revision request",
    )
    rejected(
        "INSERT INTO creator_studio_activity "
        "(owner_user_id,commission_id,event_kind,description,occurred_on) "
        "VALUES (99602,9960101,'NOTE','Foreign client details',CURRENT_DATE())",
        "timeline prevents cross-artist ownership", error_code=1452,
    )
    rejected(
        "INSERT INTO creator_studio_activity "
        "(owner_user_id,commission_id,event_kind,description,occurred_on) "
        "VALUES (99601,9960101,'ACCEPTED','Unverified client approval',CURRENT_DATE())",
        "timeline rejects unsupported approval state", error_code=4025,
    )
    # Client tracking: private links and accounts confirmed by the artist.
    execute("INSERT INTO creator_studio_sharing_defaults(owner_user_id) VALUES (99601)")
    count(
        "SELECT COUNT(*) FROM creator_studio_sharing_defaults WHERE owner_user_id=99601 "
        "AND show_steps=1 AND show_due=0 AND show_queue=0",
        1, "delivery date and queue position start hidden from clients",
    )
    rejected(
        "INSERT INTO creator_studio_order_sharing(commission_id,owner_user_id) "
        "VALUES (9960101,99602)",
        "artist cannot share another artist's commission", error_code=1452,
    )
    rejected(
        "INSERT INTO creator_studio_order_sharing(commission_id,owner_user_id,link_token,link_created_at) "
        "VALUES (9960101,99601,'short',UTC_TIMESTAMP(6))",
        "a guessable link is not stored", error_code=4025,
    )
    execute(
        "INSERT INTO creator_studio_order_sharing(commission_id,owner_user_id,link_token,link_created_at) "
        "VALUES (9960101,99601,REPEAT('a',64),UTC_TIMESTAMP(6))"
    )
    rejected(
        "DELETE FROM creator_studio_commissions WHERE id=9960101",
        "the link is removed before its commission", error_code=1451,
    )
    execute(
        "INSERT INTO creator_studio_client_accounts(owner_user_id,client_name,user_id) VALUES "
        "(99601,'Client Example',99602),(99601,'Client Example',99603)"
    )
    execute(
        "UPDATE creator_studio_client_accounts SET status='LINKED',linked_at=UTC_TIMESTAMP(6) "
        "WHERE owner_user_id=99601 AND user_id=99602"
    )
    rejected(
        "UPDATE creator_studio_client_accounts SET status='LINKED',linked_at=UTC_TIMESTAMP(6) "
        "WHERE owner_user_id=99601 AND user_id=99603",
        "one confirmed account per client", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_client_accounts(owner_user_id,client_name,user_id) "
        "VALUES (99601,'client example',99603)",
        "one request per account and client, whatever the letter case", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_client_accounts(owner_user_id,client_name,user_id) "
        "VALUES (99601,'Client Example',99601)",
        "an artist is not their own client", error_code=4025,
    )
    execute(
        "INSERT INTO creator_studio_client_codes(owner_user_id,client_name,code) "
        "VALUES (99601,'Client Example','7K4M9XQ2TB')"
    )
    rejected(
        "INSERT INTO creator_studio_client_codes(owner_user_id,client_name,code) "
        "VALUES (99601,'client example','8K4M9XQ2TB')",
        "one code per client, whatever the letter case", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_client_codes(owner_user_id,client_name,code) "
        "VALUES (99602,'Client Example','7K4M9XQ2TB')",
        "a code opens a single client", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_client_codes(owner_user_id,client_name,code) "
        "VALUES (99602,'Client Example','7k4m9xq2tb')",
        "a code is stored in one form only", error_code=4025,
    )
    execute("INSERT INTO creator_studio_queues(id,owner_user_id,name,position) VALUES (99601001,99601,'Patreon',0)")
    rejected(
        "INSERT INTO creator_studio_queues(owner_user_id,name,position) VALUES (99601,'patreon',1)",
        "one queue per name for each artist", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_commissions(owner_user_id,title,client_name,requested_on,queue_id) "
        "VALUES (99602,'Foreign queue','Someone',CURRENT_DATE(),99601001)",
        "an order cannot enter another artist's queue", error_code=1452,
    )
    execute("UPDATE creator_studio_commissions SET queue_id=99601001 WHERE id=9960101 AND owner_user_id=99601")
    count(
        "SELECT COUNT(*) FROM creator_studio_order_sharing WHERE commission_id=9960101 AND public_mode='NAME'",
        1, "existing choices keep the order's name",
    )
    execute("INSERT INTO creator_studio_public_queues(owner_user_id,handle) VALUES (99601,'artist-one')")
    count(
        "SELECT COUNT(*) FROM creator_studio_public_queues WHERE owner_user_id=99601 AND enabled=0",
        1, "a queue is private until the artist opens it",
    )
    rejected(
        "INSERT INTO creator_studio_public_queues(owner_user_id,handle) VALUES (99602,'artist-one')",
        "one artist per public address", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_public_queues(owner_user_id,handle) VALUES (99602,'Artist/..')",
        "a public address has only safe characters", error_code=4025,
    )
    rejected(
        "INSERT INTO creator_studio_pending_notices(commission_id,owner_user_id,before_status,due_at) "
        "VALUES (9960101,99602,'QUEUED',UTC_TIMESTAMP(6))",
        "a notice belongs to the order's artist", error_code=1452,
    )
    rejected(
        "INSERT INTO creator_studio_commission_steps "
        "(owner_user_id,commission_id,name,position) "
        "VALUES (99602,9960101,'Foreign commission stage',1)",
        "artist cannot attach stages to another artist's commission",
        error_code=1452,
    )
    rejected(
        "INSERT INTO creator_studio_reference_links "
        "(owner_user_id,commission_id,url,position) "
        "VALUES (99602,9960101,'https://example.invalid/ref',1)",
        "artist cannot attach reference links to another commission",
        error_code=1452,
    )
    # Retention scenarios use disposable MariaDB ONLY. NEVER production DML.
    execute(
        "INSERT INTO creator_studio_commissions "
        "(id,owner_user_id,title,client_name,requested_on,status,completed_at) VALUES "
        "(9960202,99602,'Old completed','Archived client',CURRENT_DATE(),'COMPLETED',"
        " DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 2 YEAR)),"
        "(9960203,99602,'Paused old','Active client',CURRENT_DATE(),'PAUSED',NULL),"
        "(9960204,99602,'Just completed','Current client',CURRENT_DATE(),'COMPLETED',UTC_TIMESTAMP(6))"
    )
    execute(
        "INSERT INTO creator_studio_commission_steps "
        "(owner_user_id,commission_id,name,position,status) "
        "VALUES (99602,9960202,'Sketch',0,'DONE')"
    )
    execute(
        "INSERT INTO creator_studio_reference_links "
        "(owner_user_id,commission_id,label,url,position) "
        "VALUES (99602,9960202,'Reference','https://example.invalid/old',0)"
    )
    execute(
        "INSERT INTO creator_studio_activity "
        "(owner_user_id,commission_id,event_kind,description,occurred_on) "
        "VALUES (99602,9960202,'NOTE','Historical revision',CURRENT_DATE())"
    )
    expired = (
        "SELECT COUNT(*) FROM creator_studio_commissions "
        "WHERE owner_user_id=99602 AND status='COMPLETED' "
        "AND completed_at IS NOT NULL "
        "AND completed_at<=DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 364 DAY) "
        "AND DATE_ADD(completed_at,INTERVAL 1 YEAR)<=UTC_TIMESTAMP(6)"
    )
    count(expired, 1, "only old completed commission qualifies for retention")
    # Reopening must fully reset the retention clock. The worker rechecks under lock.
    execute(
        "UPDATE creator_studio_commissions SET status='IN_PROGRESS',completed_at=NULL "
        "WHERE id=9960202 AND owner_user_id=99602"
    )
    count(expired, 0, "reopened commission cannot be expired")
    execute(
        "UPDATE creator_studio_commissions SET status='COMPLETED',"
        "completed_at=DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 2 YEAR) "
        "WHERE id=9960202 AND owner_user_id=99602"
    )
    count(expired, 1, "eligible commission after explicit re-completion")
    # Completion epoch gives each artist ONE entry per 30/7 notice.
    execute(
        "INSERT INTO creator_studio_retention_notices "
        "(owner_user_id,commission_id,completed_at,notice_kind,status,sent_at) "
        "SELECT owner_user_id,id,completed_at,'D30','SENT',UTC_TIMESTAMP(6) "
        "FROM creator_studio_commissions WHERE id=9960202"
    )
    purge_eligible = (
        "SELECT COUNT(*) FROM creator_studio_commissions c "
        "WHERE c.id=9960202 AND c.status='COMPLETED' "
        "AND DATE_ADD(c.completed_at,INTERVAL 1 YEAR)<=UTC_TIMESTAMP(6) "
        "AND NOT EXISTS (SELECT 1 FROM creator_studio_retention_holds h "
        "WHERE h.owner_user_id=c.owner_user_id AND h.commission_id=c.id AND h.active=1) "
        "AND EXISTS (SELECT 1 FROM creator_studio_retention_notices n "
        "WHERE n.owner_user_id=c.owner_user_id AND n.commission_id=c.id "
        "AND n.completed_at=c.completed_at AND n.notice_kind='D30' AND n.status='SENT' "
        "AND n.sent_at IS NOT NULL AND n.delivery_state='SERVER_ACCEPTED' "
        "AND n.delivery_evidence_at IS NOT NULL AND n.delivery_provider IS NOT NULL "
        "AND n.delivery_event_ref IS NOT NULL) "
        "AND EXISTS (SELECT 1 FROM creator_studio_retention_notices n "
        "WHERE n.owner_user_id=c.owner_user_id AND n.commission_id=c.id "
        "AND n.completed_at=c.completed_at AND n.notice_kind='D7' AND n.status='SENT' "
        "AND n.sent_at IS NOT NULL AND n.delivery_state='SERVER_ACCEPTED' "
        "AND n.delivery_evidence_at IS NOT NULL AND n.delivery_provider IS NOT NULL "
        "AND n.delivery_event_ref IS NOT NULL)"
    )
    count(purge_eligible,0,"no purge without both reminder records")
    execute(
        "INSERT INTO creator_studio_retention_notices "
        "(owner_user_id,commission_id,completed_at,notice_kind,status,sent_at) "
        "SELECT owner_user_id,id,completed_at,'D7','SENT',UTC_TIMESTAMP(6) "
        "FROM creator_studio_commissions WHERE id=9960202"
    )
    count(purge_eligible,0,"two SMTP acknowledgements alone do not authorize deletion")
    execute(
        "UPDATE creator_studio_retention_notices SET "
        "recipient_email='synthetic@example.invalid', "
        "delivery_state='SERVER_ACCEPTED',delivery_provider='CI_SYNTHETIC', "
        "delivery_event_ref=CONCAT('ci-synthetic-',notice_kind), "
        "delivery_evidence_at=UTC_TIMESTAMP(6) "
        "WHERE owner_user_id=99602 AND commission_id=9960202 "
        "AND notice_kind IN ('D30','D7')"
    )
    count(purge_eligible,1,"both provider-confirmed reminders allow completion-era purge")
    count(
        "SELECT COUNT(*) FROM creator_studio_retention_notices "
        "WHERE owner_user_id=99602 AND commission_id=9960202 AND status='SENT'",
        2, "both reminder epochs recorded",
    )
    rejected(
        "INSERT INTO creator_studio_retention_notices "
        "(owner_user_id,commission_id,completed_at,notice_kind) "
        "SELECT owner_user_id,id,completed_at,'D30' "
        "FROM creator_studio_commissions WHERE id=9960202",
        "same reminder for the same completion cannot duplicate", error_code=1062,
    )
    rejected(
        "INSERT INTO creator_studio_retention_notices "
        "(owner_user_id,commission_id,completed_at,notice_kind) "
        "SELECT 99601,id,completed_at,'D30' "
        "FROM creator_studio_commissions WHERE id=9960202",
        "cross-artist notice is forbidden", error_code=1452,
    )
    execute(
        "INSERT INTO creator_studio_retention_holds "
        "(owner_user_id,commission_id,active,category,reason,"
        "created_by_user_id,updated_by_user_id) "
        "VALUES (99602,9960202,1,'DISPUTE','Legitimate hold',99603,99603)"
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_commissions c "
        "WHERE c.id=9960202 AND NOT EXISTS "
        "(SELECT 1 FROM creator_studio_retention_holds h "
        "WHERE h.owner_user_id=c.owner_user_id AND h.commission_id=c.id "
        "AND h.active=1)",
        0, "active legal hold blocks automatic retention purge",
    )
    count(purge_eligible,0,"active hold blocks a fully notified record")
    execute(
        "INSERT INTO creator_studio_retention_hold_events "
        "(owner_user_id,commission_id,actor_user_id,action,category) "
        "VALUES (99602,9960202,99603,'PLACED','DISPUTE')"
    )
    execute(
        "UPDATE creator_studio_retention_holds SET active=0,updated_by_user_id=99603 "
        "WHERE owner_user_id=99602 AND commission_id=9960202"
    )
    execute(
        "INSERT INTO creator_studio_retention_hold_events "
        "(owner_user_id,commission_id,actor_user_id,action,category) "
        "VALUES (99602,9960202,99603,'RELEASED','DISPUTE')"
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_retention_holds "
        "WHERE owner_user_id=99602 AND commission_id=9960202 AND active=1",
        0, "released hold no longer blocks retention",
    )
    count(purge_eligible,1,"released hold permits a fully notified record")
    execute(
        "UPDATE creator_studio_commissions SET status='IN_PROGRESS',completed_at=NULL "
        "WHERE owner_user_id=99602 AND id=9960202"
    )
    count(purge_eligible,0,"reopening invalidates both recorded reminders")
    execute(
        "UPDATE creator_studio_commissions SET status='COMPLETED',"
        "completed_at=DATE_SUB(UTC_TIMESTAMP(6),INTERVAL 2 YEAR) "
        "WHERE owner_user_id=99602 AND id=9960202"
    )
    count(purge_eligible,0,"re-completion needs NEW reminders, old accepted notices do not count")
    execute(
        "UPDATE creator_studio_commissions c "
        "JOIN creator_studio_retention_notices n "
        "ON n.commission_id=c.id AND n.owner_user_id=c.owner_user_id "
        "AND n.notice_kind='D30' "
        "SET c.completed_at=n.completed_at "
        "WHERE c.owner_user_id=99602 AND c.id=9960202"
    )
    count(purge_eligible,1,"restored completion epoch matches both accepted notices")
    # Match the API worker's FK-safe order, verifying that unrelated jobs survive.
    execute(
        "DELETE FROM creator_studio_activity "
        "WHERE owner_user_id=99602 AND commission_id=9960202"
    )
    execute(
        "DELETE FROM creator_studio_reference_links "
        "WHERE owner_user_id=99602 AND commission_id=9960202"
    )
    execute(
        "DELETE FROM creator_studio_commission_steps "
        "WHERE owner_user_id=99602 AND commission_id=9960202"
    )
    execute(
        "DELETE FROM creator_studio_retention_notices "
        "WHERE owner_user_id=99602 AND commission_id=9960202"
    )
    execute(
        "DELETE FROM creator_studio_retention_holds "
        "WHERE owner_user_id=99602 AND commission_id=9960202 AND active=0"
    )
    execute(
        "DELETE FROM creator_studio_commissions "
        "WHERE id=9960202 AND owner_user_id=99602 AND status='COMPLETED' "
        "AND DATE_ADD(completed_at,INTERVAL 1 YEAR)<=UTC_TIMESTAMP(6)"
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_commissions "
        "WHERE owner_user_id=99602 AND id IN (9960203,9960204)",
        2, "pauses and recent completions survive retention",
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_subscriptions "
        "WHERE user_id=99602 AND source_kind='PILOT' AND expires_at IS NULL",
        1, "lifetime pilot Pro remains after commission purge",
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_retention_hold_events "
        "WHERE owner_user_id=99602 AND commission_id=9960202",
        2, "minimal hold audit remains after commission deletion",
    )
    # Platform-wide library is readable for all invited Pro artists, but
    # cannot reference their private commissions or workflow stage IDs.
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
        "('creator_studio_global_workflows','creator_studio_global_workflow_steps')",
        2, "platform global template schema exists",
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_global_workflows "
        "WHERE name='Processo básico' AND active=1",
        1, "starter global template is available without granting subscriptions",
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_global_workflow_steps s "
        "JOIN creator_studio_global_workflows w ON w.id=s.workflow_id "
        "WHERE w.name='Processo básico' AND s.position BETWEEN 0 AND 4",
        5, "starter global workflow has five ordered stages",
    )
    rejected(
        "INSERT INTO creator_studio_global_workflow_steps "
        "(workflow_id,name,position) VALUES (99999999,'Foreign',0)",
        "global workflow FK prevents unattached steps", error_code=1452,
    )
    rejected(
        "INSERT INTO creator_studio_global_workflow_steps "
        "(workflow_id,name,position) "
        "SELECT id,'Duplicated position',0 "
        "FROM creator_studio_global_workflows WHERE name='Processo básico'",
        "global workflow prevents duplicate step position", error_code=1062,
    )
    count(
        "SELECT COUNT(*) FROM creator_studio_subscriptions WHERE user_id=99603",
        0, "seeded global template never grants access",
    )
    # Database #47 adds the shared OAuth proof table; #48 uses it but does not
    # recreate it. Both independent draft branches and the combined order must
    # keep the expected table count deterministic.
    discord_proof_tables = int(query(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='user_discord_link_challenges'"
    ))
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE' "
        "AND TABLE_NAME<>'flyway_schema_history'",
        172 + discord_proof_tables + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME='user_social_onboarding_challenges'"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME='user_social_login_events'"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME='user_social_login_proofs'"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME IN ('commerce_artist_profiles','commerce_artist_invitations','commerce_artist_consolidations')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME IN ('commerce_production_batch_revisions',"
            "'commerce_payment_metadata_revisions','commerce_cash_metadata_revisions')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME IN ('partner_discord_config','partner_discord_publications','partner_discord_audit')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME IN ('coddy_presence_settings','coddy_admin_action_audit')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() "
            "AND TABLE_NAME='commerce_contract_preparations'"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
            "('stats_coddy_command_executions','stats_admin_daily_snapshots')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
            "('record_global_blacklisted_games','record_global_blacklist_audit')"
        )) + int(query(
            "SELECT COUNT(*) FROM information_schema.TABLES "
            "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
            "('guild_role_tool_operations','guild_role_tool_audit')"
        )) + 61, "schema count includes Creator Studio public progress, client codes, client tracking, client notes, anti-spam, role panels, level roles and rewards, electorate, stage deciders, account security challenges, platform access invites, team role Discord sync, session handoff codes, economy message reward days, daily claims and owned roles, scheduled messages/themes guild raffles, Coddy command incidents and guild forms",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
        "('commerce_product_attributes','commerce_product_attribute_values','commerce_product_variants','commerce_product_variant_values')",
        4, "canonical merchandise variant tables exist",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME IN ('platform_google_drive_connection','platform_google_drive_oauth_attempt','platform_google_drive_audit')",
        3, "institutional Drive connection and OAuth tables exist",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='platform_google_drive_managed_folders'",
        1, "managed institutional Drive folder registry exists",
    )
    count(
        "SELECT COUNT(*) FROM platform_google_drive_managed_folders",
        0, "migration creates no managed folders",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261126.005'",
        1, "managed Drive folder migration recorded once",
    )
    for table in ("platform_google_drive_person_grants", "platform_google_drive_role_grants",
                  "platform_google_drive_folder_access_audit"):
        count(f"SELECT COUNT(*) FROM {table}", 0, "Drive ACL table starts empty")
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261126.006'",
        1, "Drive ACL migration recorded once",
    )
    for table in ("platform_google_drive_upload_sessions", "platform_google_drive_upload_audit"):
        count(f"SELECT COUNT(*) FROM {table}", 0, "Drive upload lifecycle starts empty")
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261126.007'",
        1, "Drive upload migration recorded once",
    )
    for table in ("platform_google_drive_download_tickets", "platform_google_drive_folder_operations"):
        count(f"SELECT COUNT(*) FROM {table}", 0, "Drive operation tables start empty")
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.001'",
        1, "Drive operations migration recorded once",
    )
    count("SELECT COUNT(*) FROM platform_google_drive_rename_operations", 0, "Drive rename ledger starts empty")
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.002'",
        1, "Drive rename migration recorded once",
    )
    count("SELECT COUNT(*) FROM platform_google_drive_replacement_intents", 0, "Drive replacement intents start empty")
    count(
        "SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.003'",
        1, "Drive replacement migration recorded once",
    )
    count("SELECT COUNT(*) FROM platform_google_drive_replacement_commits", 0, "Drive replacement commits start empty")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.004'",
        1, "Drive replacement commit migration recorded once")
    count("SELECT COUNT(*) FROM platform_google_drive_transfer_operations", 0, "Drive transfer operations start empty")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.005'",
        1, "Drive transfer migration recorded once")
    count("SELECT COUNT(*) FROM platform_google_drive_trash_operations", 0, "Drive trash operations start empty")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261127.006'",
        1, "Drive trash migration recorded once")
    count("SELECT COUNT(*) FROM platform_google_drive_external_admin_audit", 0, "Drive external admin audit starts empty")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261201.003'",
        1, "Drive external admin audit migration recorded once")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261201.002'",
        1, "Drive collaborator grant migration recorded once")
    count("SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='platform_google_drive_external_grants' AND index_name='uq_pgdeg_recipient' AND non_unique=0", 3, "One active grant per recipient")
    count("SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='platform_google_drive_external_grants' AND index_name='uq_pgdeg_mutation' AND non_unique=0", 2, "One simultaneous permission mutation per file")
    count("SELECT COUNT(*) FROM platform_google_drive_external_grants", 0, "Drive external grants start empty")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261201.001'",
        1, "Drive external grant migration recorded once")
    count(
        "SELECT COUNT(*) FROM platform_google_drive_connection",
        0, "migration must not create an institutional credential",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='commerce_production_lot_groups'",
        1, "mixed production lot group table exists",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
        "('record_global_blacklisted_games','record_global_blacklist_audit')",
        2, "global record blacklist and audit tables exist",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN "
        "('guild_role_tool_operations','guild_role_tool_audit')",
        2, "role tools durable operations and audit tables",
    )
    count(
        "SELECT COUNT(DISTINCT CONSTRAINT_NAME) FROM "
        "information_schema.KEY_COLUMN_USAGE "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='portaria_clarification_tickets' "
        "AND CONSTRAINT_NAME IN ('fk_pct_community_guild','fk_pct_submission_guild') "
        "AND REFERENCED_TABLE_NAME IS NOT NULL",
        2, "Portaria tickets have both composite Community/guild/submission foreign keys",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.STATISTICS "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='portaria_clarification_tickets' "
        "AND INDEX_NAME='uq_pct_one_active_applicant' AND NON_UNIQUE=0",
        3, "unique active-ticket key covers Community, guild and active applicant",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='portaria_clarification_tickets' "
        "AND COLUMN_NAME='active_applicant_discord_user_id' "
        "AND EXTRA LIKE '%GENERATED%'",
        1, "active applicant is a generated nullable unique-key component",
    )
    assert_drive_collaborator_uniqueness()
    assert_portaria_clarification_uniqueness()
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='user_temp_roles' "
        "AND COLUMN_NAME='active_discord_user_id' AND EXTRA LIKE '%GENERATED%'",
        1, "active manual grant has a nullable generated key on the existing ledger",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.STATISTICS "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='user_temp_roles' "
        "AND INDEX_NAME='uq_utr_manual_active' AND NON_UNIQUE=0",
        4, "active manual-grant key includes Community, guild, user and role",
    )
    count(
        "SELECT COUNT(DISTINCT CONSTRAINT_NAME) FROM "
        "information_schema.KEY_COLUMN_USAGE "
        "WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='user_temp_roles' "
        "AND CONSTRAINT_NAME='fk_utr_guild' AND REFERENCED_TABLE_NAME IS NOT NULL",
        1, "unified ledger has composite Community/guild foreign key",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='portaria_base_config' "
        "AND COLUMN_NAME='clarification_tickets_enabled' "
        "AND COLUMN_DEFAULT='0' AND IS_NULLABLE='NO'",
        1, "Portaria clarification remains disabled by default",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='portaria_base_config' "
        "AND ((COLUMN_NAME='cooldown_reprovacao_ativo' AND COLUMN_DEFAULT='0') "
        "OR (COLUMN_NAME='cooldown_reprovacao_horas' AND COLUMN_DEFAULT='24')) "
        "AND IS_NULLABLE='NO'",
        2, "Portaria rejection cooldown is off by default with a 24h window",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='portaria_base_config' "
        "AND COLUMN_NAME='boas_vindas_aprovacao_ativa' AND COLUMN_DEFAULT='0' AND IS_NULLABLE='NO'",
        1, "Portaria approval welcome is off by default",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.CHECK_CONSTRAINTS "
        "WHERE CONSTRAINT_SCHEMA=DATABASE() AND TABLE_NAME='community_store' "
        "AND CONSTRAINT_NAME='ck_cs_service_type' AND CHECK_CLAUSE LIKE '%EQUIPPABLE_ROLE%'",
        1, "store items accept equippable roles",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.STATISTICS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='economy_owned_roles' "
        "AND INDEX_NAME='uq_eor_owner_role' AND NON_UNIQUE=0",
        4, "an equippable role is owned once per member",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='community_store' AND IS_NULLABLE='YES' "
        "AND (COLUMN_DEFAULT IS NULL OR COLUMN_DEFAULT='NULL') AND COLUMN_NAME IN "
        "('required_min_level','required_role_guild_id','required_role_id','required_role_name')",
        4, "store purchase requirements are optional and empty by default",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=DATABASE() "
        "AND INDEX_NAME IN ('uq_glr_guild_role','uq_glr_guild_level','uq_glrg_once') AND NON_UNIQUE=0",
        7, "one role per level and one payment per reward, member and level",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() "
        "AND TABLE_NAME='user_level' AND COLUMN_NAME='rewards_level' AND IS_NULLABLE='YES'",
        1, "level rewards start unsettled",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='user_temp_roles' AND COLUMN_NAME='expiry_clock' "
        "AND IS_NULLABLE='YES' AND (COLUMN_DEFAULT IS NULL OR COLUMN_DEFAULT='NULL')",
        1, "temporary role expiry clock defaults to 'by origin'",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{MIGRATION_VERSION}'",
        1, "recruitment migration recorded exactly once",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{REVISION_MIGRATION_VERSION}'",
        1, "revision migration recorded exactly once",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{APPLICATION_MIGRATION_VERSION}'",
        1, "candidate submission migration recorded exactly once",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{HUMAN_REVIEW_MIGRATION_VERSION}'",
        1, "human-review migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{DECISIONS_MIGRATION_VERSION}'",
        1, "stage-decision migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{VOTES_MIGRATION_VERSION}'",
        1, "collective ballots migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{ATTEMPTS_MIGRATION_VERSION}'",
        1, "candidate attempts migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{GRADES_MIGRATION_VERSION}'",
        1, "objective grading migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{OBJECTIVE_DECISIONS_VERSION}'",
        1, "objective stage finalization migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{SCORE_VISIBILITY_VERSION}'",
        1, "exam score visibility migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{INTEGRITY_EVENTS_VERSION}'",
        1, "exam integrity events migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{REINSTATEMENTS_VERSION}'",
        1, "reinstatement migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{AUTOSAVE_VERSION}'",
        1, "candidate autosave migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_candidate_attempts' "
        "AND COLUMN_NAME IN ('draft_answers_json','draft_revision','draft_saved_at')",
        3, "candidate attempt draft fields exist",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        f"WHERE success=1 AND version='{INCIDENT_NOTICES_VERSION}'",
        1, "incident notice and receipt schema recorded",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        "WHERE success=1 AND version='20261029.001'",
        1, "focus-warning acknowledgement migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_candidate_attempts' "
        "AND COLUMN_NAME='focus_losses_acknowledged'",
        1, "candidate attempt acknowledgement field exists",
    )
    count(
        "SELECT COUNT(*) FROM flyway_schema_history "
        "WHERE success=1 AND version='20261027.002'",
        1, "candidate technical appeal migration recorded",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.TABLES "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_exam_block_appeals'",
        1, "technical appeal table exists",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_processes' "
        "AND COLUMN_NAME='draft_revision' AND DATA_TYPE='bigint' "
        "AND IS_NULLABLE='NO'",
        1, "process-scoped revision column created",
    )
    count(
        "SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS "
        "WHERE CONSTRAINT_SCHEMA=DATABASE() AND TABLE_NAME LIKE 'recruitment_%'",
        42, "all recruitment foreign keys including stage deciders exist",
    )

    execute(
        "INSERT INTO users (id,username) VALUES "
        "(981001,'candidate-a'),(981002,'candidate-b'),(981003,'reviewer')"
    )
    execute(
        "INSERT INTO communities (id,name,owner_user_id) VALUES "
        "(981001,'Tenant A',981003),(981002,'Tenant B',981003)"
    )
    execute(
        "INSERT INTO user_community_status "
        "(community_id,user_id,member_since) VALUES "
        "(981001,981001,UTC_TIMESTAMP()),(981002,981002,UTC_TIMESTAMP())"
    )
    execute(
        "INSERT INTO recruitment_processes (id,community_id,title,created_by_user_id) "
        "VALUES (982001,981001,'Process A',981003),"
        "(982002,981002,'Process B',981003)"
    )
    count(
        "SELECT COUNT(*) FROM recruitment_processes "
        "WHERE id IN (982001,982002) AND draft_revision=0",
        2, "old and new draft rows default to zero revision",
    )
    count(
        "SELECT COUNT(*) FROM recruitment_processes "
        "WHERE community_id=981001 AND id=982001 AND status='DRAFT' "
        "AND draft_revision=0",
        1, "revision is tenant-scoped",
    )
    execute(
        "UPDATE recruitment_processes SET draft_revision=draft_revision+1 "
        "WHERE community_id=981001 AND id=982001 "
        "AND status='DRAFT' AND draft_revision=0"
    )
    count(
        "SELECT draft_revision FROM recruitment_processes "
        "WHERE community_id=981001 AND id=982001",
        1, "first writer advances revision atomically",
    )
    execute(
        "UPDATE recruitment_processes SET draft_revision=draft_revision+1 "
        "WHERE community_id=981001 AND id=982001 "
        "AND status='DRAFT' AND draft_revision=0"
    )
    count(
        "SELECT draft_revision FROM recruitment_processes "
        "WHERE community_id=981001 AND id=982001",
        1, "stale writer cannot advance revision",
    )
    count(
        "SELECT draft_revision FROM recruitment_processes "
        "WHERE community_id=981002 AND id=982002",
        0, "second tenant unaffected",
    )
    rejected(
        "INSERT INTO recruitment_process_versions "
        "(id,community_id,process_id,version_number,created_by_user_id) "
        "VALUES (983099,981001,982002,1,981003)",
        "cannot attach tenant B process to tenant A version", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_process_versions "
        "(id,community_id,process_id,version_number,created_by_user_id) "
        "VALUES (983001,981001,982001,1,981003),"
        "(983002,981002,982002,1,981003),"
        "(983003,981001,982001,2,981003)"
    )
    rejected(
        "INSERT INTO recruitment_stages "
        "(id,community_id,process_id,process_version_id,position,"
        "internal_name,public_name,stage_type) "
        "VALUES (984099,981001,982001,983002,1,'Bad','Bad','APPLICATION')",
        "cannot connect stage with mismatched process/version tenant", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_stages "
        "(id,community_id,process_id,process_version_id,position,"
        "internal_name,public_name,stage_type) VALUES "
        "(984001,981001,982001,983001,1,'Review A','In review','ANALYSIS'),"
        "(984002,981002,982002,983002,1,'Review B','In review','ANALYSIS'),"
        "(984003,981001,982001,983003,1,'Review v2','In review','ANALYSIS')"
    )
    rejected(
        "INSERT INTO recruitment_process_versions "
        "(id,community_id,process_id,version_number,created_by_user_id,"
        "eligibility_rules_json) "
        "VALUES (983099,981001,982001,3,981003,'{bad-json')",
        "malformed version rules JSON is rejected", error_code=4025,
    )
    rejected(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985099,981001,982001,983001,981002)",
        "candidate with only tenant B membership cannot apply in tenant A", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985099,981001,982001,983002,981001)",
        "candidate cannot reference tenant B process version", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985001,981001,982001,983001,981001),"
        "(985002,981002,982002,983002,981002)"
    )
    rejected(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985099,981001,982001,983001,981001)",
        "duplicate candidate application per process is rejected", error_code=1062,
    )
    # Waiting list, archiving and the active-slot uniqueness (V20261222_001).
    rejected(
        "UPDATE recruitment_applications SET status='WAITLISTED' "
        "WHERE community_id=981001 AND id=985001",
        "waiting list requires a position", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_applications SET waitlist_position=1 "
        "WHERE community_id=981001 AND id=985001",
        "a position only exists for a waitlisted application", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_applications SET status='ARCHIVED' "
        "WHERE community_id=981001 AND id=985001",
        "archiving requires its timestamp", error_code=4025,
    )
    execute(
        "UPDATE recruitment_applications SET status='WAITLISTED',waitlist_position=1 "
        "WHERE community_id=981001 AND id=985001"
    )
    execute(
        "UPDATE recruitment_applications SET status='ARCHIVED',waitlist_position=NULL,"
        "archived_at=UTC_TIMESTAMP(6) WHERE community_id=981001 AND id=985001"
    )
    execute(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985098,981001,982001,983001,981001)"
    )
    rejected(
        "INSERT INTO recruitment_applications "
        "(id,community_id,process_id,process_version_id,candidate_user_id) "
        "VALUES (985097,981001,982001,983001,981001)",
        "only one active application per candidate even after archiving", error_code=1062,
    )
    execute("DELETE FROM recruitment_applications WHERE community_id=981001 AND id=985098")
    execute(
        "UPDATE recruitment_applications SET status='IN_PROGRESS',archived_at=NULL "
        "WHERE community_id=981001 AND id=985001"
    )
    rejected(
        "UPDATE recruitment_processes SET reapply_cooldown_days=3651 "
        "WHERE community_id=981001 AND id=982001",
        "cool-down is bounded", error_code=4025,
    )
    execute(
        "UPDATE recruitment_processes SET reapply_cooldown_days=90 "
        "WHERE community_id=981001 AND id=982001"
    )
    rejected(
        "INSERT INTO recruitment_application_stages "
        "(community_id,application_id,process_version_id,stage_id) "
        "VALUES (981001,985001,983001,984002)",
        "tenant B stage cannot attach to tenant A application", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_application_stages "
        "(community_id,application_id,process_version_id,stage_id) "
        "VALUES (981001,985001,983003,984003)",
        "same-tenant wrong version stage cannot attach to existing application", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_application_stages "
        "(community_id,application_id,process_version_id,stage_id) VALUES "
        "(981001,985001,983001,984001),"
        "(981002,985002,983002,984002)"
    )
    rejected(
        "INSERT INTO recruitment_application_stages "
        "(community_id,application_id,process_version_id,stage_id) "
        "VALUES (981001,985001,983001,984001)",
        "stage instance cannot be duplicated in an application", error_code=1062,
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_applications' "
        "AND COLUMN_NAME IN ('terms_accepted_at','terms_sha256')",
        2, "candidate consent audit columns present",
    )
    execute(
        "UPDATE recruitment_applications "
        "SET terms_accepted_at=UTC_TIMESTAMP(6),terms_sha256=REPEAT('a',64) "
        "WHERE community_id=981001 AND id=985001"
    )
    rejected(
        "INSERT INTO recruitment_application_answers "
        "(community_id,application_id,stage_id,answers_json) "
        "VALUES (981001,985001,984002,'{}')",
        "answer cannot link to another tenant's stage", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_application_answers "
        "(community_id,application_id,stage_id,answers_json) "
        "VALUES (981002,985001,984001,'{}')",
        "answer cannot link to another tenant's application", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_application_answers "
        "(community_id,application_id,stage_id,answers_json) "
        "VALUES (981001,985001,984001,'{invalid-json')",
        "malformed answers JSON is rejected", error_code=4025,
    )
    execute(
        "INSERT INTO recruitment_application_answers "
        "(community_id,application_id,stage_id,answers_json) "
        "VALUES (981001,985001,984001,'{}'),(981002,985002,984002,'{}')"
    )
    rejected(
        "INSERT INTO recruitment_application_answers "
        "(community_id,application_id,stage_id,answers_json) "
        "VALUES (981001,985001,984001,'{}')",
        "duplicate answers for the same application stage rejected", error_code=1062,
    )
    count(
        "SELECT COUNT(*) FROM recruitment_application_stages s "
        "JOIN recruitment_applications a ON a.community_id=s.community_id "
        "AND a.id=s.application_id "
        "WHERE s.community_id=981001 AND a.community_id=981001",
        1, "scoped application query sees only tenant A",
    )
    execute(
        "INSERT INTO recruitment_stage_reviewers "
        "(community_id,process_version_id,stage_id,user_id,created_by_user_id) "
        "VALUES (981001,983001,984001,981001,981003)"
    )
    rejected(
        "INSERT INTO recruitment_stage_reviewers "
        "(community_id,process_version_id,stage_id,user_id,created_by_user_id) "
        "VALUES (981001,983001,984001,981002,981003)",
        "reviewer from other Community denied by composite FK", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_stage_reviewers "
        "(community_id,process_version_id,stage_id,user_id,role_id,created_by_user_id) "
        "VALUES (981001,983001,984001,981001,123,981003)",
        "assignment cannot contain both a person and a role", error_code=4025,
    )
    execute(
        "INSERT INTO recruitment_stage_assessments "
        "(community_id,application_id,stage_id,evaluator_user_id,score,opinion,staff_answers_json) "
        "VALUES (981001,985001,984001,981001,85.5,'Reviewed','{}')"
    )
    rejected(
        "INSERT INTO recruitment_stage_assessments "
        "(community_id,application_id,stage_id,evaluator_user_id,score) "
        "VALUES (981001,985001,984001,981001,10)",
        "duplicate assessment for same evaluator/stage denied", error_code=1062,
    )
    rejected(
        "INSERT INTO recruitment_stage_assessments "
        "(community_id,application_id,stage_id,evaluator_user_id,score) "
        "VALUES (981001,985001,984002,981001,10)",
        "assessment cannot refer to other Community stage", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_stage_assessments "
        "(community_id,application_id,stage_id,evaluator_user_id,score) "
        "VALUES (981001,985001,984001,981001,120)",
        "out-of-range assessment score denied", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_stage_assessments SET verdict='MAYBE' "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001",
        "unrecognized reviewer verdict denied", error_code=4025,
    )
    execute(
        "UPDATE recruitment_stage_assessments SET verdict='APPROVE' "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001"
    )
    rejected(
        "INSERT INTO recruitment_stage_votes "
        "(community_id,application_id,stage_id,voter_user_id,choice) "
        "VALUES (981002,985001,984001,981001,'APPROVE')",
        "ballot cannot cross Community boundaries", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_stage_votes "
        "(community_id,application_id,stage_id,voter_user_id,choice) "
        "VALUES (981001,985001,984001,981003,'APPROVE')",
        "ballot requires an assessment by the same voter", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_stage_votes "
        "(community_id,application_id,stage_id,voter_user_id,choice) "
        "VALUES (981001,985001,984001,981001,'APPROVE')"
    )
    rejected(
        "INSERT INTO recruitment_stage_votes "
        "(community_id,application_id,stage_id,voter_user_id,choice) "
        "VALUES (981001,985001,984001,981001,'REJECT')",
        "voter cannot vote twice", error_code=1062,
    )
    rejected(
        "UPDATE recruitment_stage_votes SET choice='ABSTAIN' "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001",
        "unsupported ballot choice is rejected", error_code=4025,
    )
    count(
        "SELECT COUNT(*) FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='recruitment_stage_decisions' "
        "AND COLUMN_NAME='decision_source' AND COLUMN_DEFAULT LIKE '%MANUAL%'",
        1, "existing manual decisions retain the default source",
    )
    execute(
        "INSERT INTO recruitment_stage_decisions "
        "(community_id,application_id,stage_id,decided_by_user_id,outcome,reason) "
        "VALUES (981001,985001,984001,981001,'APPROVE','Manual decision')"
    )
    rejected(
        "INSERT INTO recruitment_stage_decisions "
        "(community_id,application_id,stage_id,decided_by_user_id,outcome) "
        "VALUES (981001,985001,984001,981001,'APPROVE')",
        "a stage can be decided only once", error_code=1062,
    )
    rejected(
        "INSERT INTO recruitment_stage_decisions "
        "(community_id,application_id,stage_id,decided_by_user_id,outcome) "
        "VALUES (981001,985001,984002,981001,'APPROVE')",
        "decision cannot refer to another Community stage", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_stage_decisions "
        "(community_id,application_id,stage_id,decided_by_user_id,outcome) "
        "VALUES (981002,985002,984002,981001,'APPROVE')",
        "decision actor must belong to the same Community", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_stage_decisions "
        "(community_id,application_id,stage_id,decided_by_user_id,outcome) "
        "VALUES (981002,985002,984002,981002,'REJECT')",
        "rejected stage must have a reason", error_code=4025,
    )
    execute(
        "INSERT INTO recruitment_stage_attempt_policies "
        "(community_id,process_version_id,stage_id,max_attempts,"
        "time_limit_seconds,hard_deadline) "
        "VALUES (981001,983001,984001,2,1800,1)"
    )
    rejected(
        "INSERT INTO recruitment_stage_attempt_policies "
        "(community_id,process_version_id,stage_id,max_attempts,time_limit_seconds) "
        "VALUES (981001,983002,984002,2,1800)",
        "tenant A cannot configure tenant B stage policy", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_candidate_attempts "
        "(community_id,application_id,process_version_id,stage_id,"
        "attempt_number,expires_at) VALUES "
        "(981002,985001,983001,984001,1,DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 30 MINUTE))",
        "attempt cannot cross Community", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_candidate_attempts "
        "(community_id,application_id,process_version_id,stage_id,"
        "attempt_number,expires_at) VALUES "
        "(981001,985001,983001,984001,1,DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 30 MINUTE))"
    )
    rejected(
        "INSERT INTO recruitment_candidate_attempts "
        "(community_id,application_id,process_version_id,stage_id,"
        "attempt_number,expires_at) VALUES "
        "(981001,985001,983001,984001,1,DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 30 MINUTE))",
        "reusing attempt number is forbidden", error_code=1062,
    )
    rejected(
        "UPDATE recruitment_candidate_attempts SET focus_losses_acknowledged=1 "
        "WHERE community_id=981001 AND application_id=985001",
        "candidate cannot acknowledge an unrecorded loss", error_code=4025,
    )
    execute(
        "UPDATE recruitment_candidate_attempts "
        "SET focus_losses=1,focus_losses_acknowledged=1 "
        "WHERE community_id=981001 AND application_id=985001"
    )
    count(
        "SELECT COUNT(*) FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 "
        "AND focus_losses=1 AND focus_losses_acknowledged=1",
        1, "recorded warning can be acknowledged",
    )
    execute(
        "UPDATE recruitment_candidate_attempts "
        "SET focus_losses=0,focus_losses_acknowledged=0 "
        "WHERE community_id=981001 AND application_id=985001"
    )
    rejected(
        "INSERT INTO recruitment_exam_block_appeals "
        "(community_id,attempt_id,application_id,stage_id,candidate_user_id,reason) "
        "SELECT 981002,id,application_id,stage_id,981002,"
        "'System notification interrupted the assessment window' "
        "FROM recruitment_candidate_attempts WHERE community_id=981001 "
        "AND application_id=985001 AND attempt_number=1",
        "technical appeal cannot cross Community even for valid foreign member",
        error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_exam_block_appeals "
        "(community_id,attempt_id,application_id,stage_id,candidate_user_id,reason) "
        "SELECT community_id,id,application_id,stage_id,981001,"
        "'System notification interrupted the assessment window' "
        "FROM recruitment_candidate_attempts WHERE community_id=981001 "
        "AND application_id=985001 AND attempt_number=1"
    )
    rejected(
        "INSERT INTO recruitment_exam_block_appeals "
        "(community_id,attempt_id,application_id,stage_id,candidate_user_id,reason) "
        "SELECT community_id,id,application_id,stage_id,981001,"
        "'System notification interrupted the assessment window' "
        "FROM recruitment_candidate_attempts WHERE community_id=981001 "
        "AND application_id=985001 AND attempt_number=1",
        "technical appeal can be requested only once per attempt", error_code=1062,
    )
    rejected(
        "UPDATE recruitment_exam_block_appeals SET status='DENIED' "
        "WHERE community_id=981001 AND application_id=985001",
        "review denial must contain reviewer, reason and review timestamp",
        error_code=4025,
    )
    count(
        "SELECT COUNT(*) FROM recruitment_exam_block_appeals "
        "WHERE community_id=981001 AND application_id=985001 AND status='PENDING'",
        1, "pending technical appeal remains intact after invalid status changes",
    )
    rejected(
        "INSERT INTO recruitment_candidate_attempts "
        "(community_id,application_id,process_version_id,stage_id,"
        "attempt_number,expires_at,status) VALUES "
        "(981001,985001,983001,984001,2,DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 30 MINUTE),'SUBMITTED')",
        "submitted attempts must have submitted timestamp and JSON", error_code=4025,
    )
    count(
        "SELECT COUNT(*) FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 "
        "AND draft_revision=0 AND draft_answers_json IS NULL AND draft_saved_at IS NULL",
        1, "new attempts have an empty draft revision",
    )
    rejected(
        "UPDATE recruitment_candidate_attempts SET draft_answers_json='{broken' "
        "WHERE community_id=981001 AND application_id=985001 AND attempt_number=1",
        "malformed autosaved draft JSON rejected", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_candidate_attempts SET answers_json='{broken' "
        "WHERE community_id=981001 AND application_id=985001 AND attempt_number=1",
        "invalid answer JSON rejected", error_code=4025,
    )
    count(
        "SELECT COUNT(*) FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 AND status='STARTED'",
        1, "candidate attempt is scoped",
    )
    rejected(
        "UPDATE recruitment_stage_attempt_policies "
        "SET passing_percentage=70.00 "
        "WHERE community_id=981001 AND stage_id=984001",
        "incomplete score policy cannot leave a bare cutoff", error_code=4025,
    )
    execute(
        "UPDATE recruitment_stage_attempt_policies "
        "SET passing_percentage=70.00,result_strategy='BEST' "
        "WHERE community_id=981001 AND stage_id=984001"
    )
    rejected(
        "UPDATE recruitment_stage_attempt_policies SET result_strategy='FIRST' "
        "WHERE community_id=981001 AND stage_id=984001",
        "unrecognized attempt strategy is rejected", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_stage_attempt_policies SET auto_approve_percentage=70.00 "
        "WHERE community_id=981001 AND stage_id=984001",
        "automatic approval must be above the cut-off", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_stage_attempt_policies SET auto_approve_percentage=100.01 "
        "WHERE community_id=981001 AND stage_id=984001",
        "automatic approval cannot exceed 100", error_code=4025,
    )
    execute(
        "UPDATE recruitment_stage_attempt_policies SET auto_approve_percentage=90.00 "
        "WHERE community_id=981001 AND stage_id=984001"
    )
    execute(
        "UPDATE recruitment_stage_attempt_policies SET auto_approve_percentage=NULL "
        "WHERE community_id=981001 AND stage_id=984001"
    )
    rejected(
        "INSERT INTO recruitment_candidate_attempt_grades "
        "(community_id,attempt_id,earned_points,possible_points,"
        "correct_questions,total_questions,passing_percentage,passed) "
        "VALUES (981002,1,5,10,1,2,70.00,0)",
        "grade cannot cross Community", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_candidate_attempt_grades "
        "(community_id,attempt_id,earned_points,possible_points,"
        "correct_questions,total_questions,passing_percentage,passed) "
        "SELECT community_id,id,8,10,1,2,70.00,1 "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 AND attempt_number=1"
    )
    rejected(
        "INSERT INTO recruitment_candidate_attempt_grades "
        "(community_id,attempt_id,earned_points,possible_points,"
        "correct_questions,total_questions,passing_percentage,passed) "
        "SELECT community_id,id,8,10,1,2,70.00,1 "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 AND attempt_number=1",
        "attempt can be graded only once", error_code=1062,
    )
    rejected(
        "UPDATE recruitment_candidate_attempt_grades "
        "SET earned_points=11 WHERE community_id=981001",
        "earned score cannot exceed possible points", error_code=4025,
    )
    rejected(
        "UPDATE recruitment_stage_decisions "
        "SET decision_source='OBJECTIVE_GRADE', objective_attempt_id=987654321 "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001",
        "manual decision cannot attach a missing objective attempt", error_code=1452,
    )
    rejected(
        "UPDATE recruitment_stage_decisions "
        "SET decision_source='MANUAL', objective_attempt_id=(SELECT id FROM "
        "recruitment_candidate_attempts WHERE community_id=981001 "
        "AND application_id=985001 AND stage_id=984001 LIMIT 1) "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001",
        "manual decision cannot reference an objective attempt", error_code=4025,
    )
    execute(
        "UPDATE recruitment_stage_decisions "
        "SET decision_source='OBJECTIVE_GRADE', objective_attempt_id=(SELECT id FROM "
        "recruitment_candidate_attempts WHERE community_id=981001 "
        "AND application_id=985001 AND stage_id=984001 LIMIT 1) "
        "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001"
    )
    count(
        "SELECT COUNT(*) FROM recruitment_stage_decisions "
        "WHERE community_id=981001 AND application_id=985001 "
        "AND decision_source='OBJECTIVE_GRADE' AND objective_attempt_id IS NOT NULL",
        1, "objective decision references real attempt from same Community and stage",
    )
    # Existing writers retain HUMAN by default; only explicit deterministic
    # system decisions may omit a user. Exercise the actual MariaDB CHECK.
    count(
        "SELECT COUNT(*) FROM recruitment_stage_decisions "
        "WHERE community_id=981001 AND application_id=985001 "
        "AND decision_actor_type='HUMAN' AND decided_by_user_id=981001",
        1, "legacy writer retains human attribution",
    )
    decision_where = " WHERE community_id=981001 AND application_id=985001 AND stage_id=984001"
    rejected("UPDATE recruitment_stage_decisions SET decided_by_user_id=NULL" + decision_where,
             "human decision requires an actor", error_code=4025)
    rejected("UPDATE recruitment_stage_decisions SET decision_actor_type='SYSTEM'" + decision_where,
             "system decision cannot impersonate a human", error_code=4025)
    execute("UPDATE recruitment_stage_decisions SET decision_actor_type='SYSTEM', "
            "decided_by_user_id=NULL" + decision_where)
    count("SELECT COUNT(*) FROM recruitment_stage_decisions" + decision_where +
          " AND decision_actor_type='SYSTEM' AND decided_by_user_id IS NULL "
          "AND objective_attempt_id IS NOT NULL", 1, "system objective decision retains attempt")
    rejected("UPDATE recruitment_stage_decisions SET decision_source='MANUAL', "
             "objective_attempt_id=NULL" + decision_where,
             "system cannot make a manual decision", error_code=4025)
    rejected("UPDATE recruitment_stage_decisions SET decision_source='VOTE_TIE_OVERRIDE', "
             "objective_attempt_id=NULL" + decision_where,
             "tie override requires human attribution", error_code=4025)
    for source in ("SCORE_THRESHOLD", "REVIEWER_VERDICT", "REVIEWER_QUORUM"):
        execute("UPDATE recruitment_stage_decisions SET decision_source='" + source +
                "', objective_attempt_id=NULL" + decision_where)
    rejected("UPDATE recruitment_stage_decisions SET decision_source='SCORE_AVERAGE', "
             "objective_attempt_id=NULL" + decision_where,
             "unknown automatic source denied", error_code=4025)
    rejected("UPDATE recruitment_stage_decisions SET decided_by_user_id=981001" + decision_where,
             "system decision cannot be assigned to a human", error_code=4025)
    execute("UPDATE recruitment_stage_decisions SET decision_source='OBJECTIVE_GRADE', "
            "objective_attempt_id=(SELECT id FROM recruitment_candidate_attempts "
            "WHERE community_id=981001 AND application_id=985001 AND stage_id=984001 LIMIT 1)"
            + decision_where)
    rejected("INSERT INTO recruitment_stage_decisions "
             "(community_id,application_id,stage_id,decision_actor_type,decision_source,outcome) "
             "VALUES (981001,985001,984002,'SYSTEM','VOTE_MAJORITY','APPROVE')",
             "system decision cannot cross Community stage boundary", error_code=1452)
    execute("UPDATE recruitment_stage_decisions SET decision_actor_type='HUMAN', "
            "decided_by_user_id=981001" + decision_where)
    count(
        "SELECT COUNT(*) FROM recruitment_stage_attempt_policies "
        "WHERE score_visibility='PRIVATE'",
        1, "private-by-default score policy",
    )
    execute(
        "UPDATE recruitment_stage_attempt_policies SET "
        "score_visibility='AFTER_SUBMISSION' "
        "WHERE community_id=981001 AND stage_id=984001"
    )
    rejected(
        "UPDATE recruitment_stage_attempt_policies SET "
        "score_visibility='PUBLIC_RESULT' "
        "WHERE community_id=981001 AND stage_id=984001",
        "final result cannot be exposed through exam-grade visibility",
        error_code=4025,
    )
    rejected(
        "INSERT INTO recruitment_exam_integrity_events "
        "(community_id,attempt_id,event_uuid,event_type,source) "
        "SELECT 981002,id,'00000000-0000-4000-8000-000000000001',"
        "'FOCUS_LOST','TAB_HIDDEN' FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "cross-Community exam events forbidden", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_exam_integrity_events "
        "(community_id,attempt_id,event_uuid,event_type,source) "
        "SELECT community_id,id,'00000000-0000-4000-8000-000000000002',"
        "'FOCUS_LOST','TAB_HIDDEN' FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1"
    )
    rejected(
        "INSERT INTO recruitment_exam_integrity_events "
        "(community_id,attempt_id,event_uuid,event_type,source) "
        "SELECT community_id,id,'00000000-0000-4000-8000-000000000002',"
        "'FOCUS_LOST','TAB_HIDDEN' FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "retries with same event UUID are idempotently unique", error_code=1062,
    )
    rejected(
        "INSERT INTO recruitment_exam_integrity_events "
        "(community_id,attempt_id,event_uuid,event_type,source) "
        "SELECT community_id,id,'00000000-0000-4000-8000-000000000003',"
        "'FOCUS_LOST','COPY' FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "focus event source must match its type", error_code=4025,
    )
    execute(
        "INSERT INTO user_community_status (community_id,user_id,member_since) "
        "VALUES (981001,981003,UTC_TIMESTAMP())"
    )
    rejected(
        "INSERT INTO recruitment_exam_reinstatements "
        "(community_id,attempt_id,application_id,stage_id,reviewed_by_user_id,"
        "reason,previous_focus_losses,original_started_at,original_expires_at,expires_at) "
        "SELECT 981002,id,application_id,stage_id,981002,"
        "'Erro de perda de foco reconhecido e documentado',3,started_at,expires_at,"
        "DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 60 MINUTE) "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "reinstatement cannot cross Community FK", error_code=1452,
    )
    rejected(
        "INSERT INTO recruitment_exam_reinstatements "
        "(community_id,attempt_id,application_id,stage_id,reviewed_by_user_id,"
        "reason,previous_focus_losses,original_started_at,original_expires_at,expires_at) "
        "SELECT community_id,id,application_id,stage_id,981003,"
        "'curto',3,started_at,expires_at,DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 60 MINUTE) "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "reinstatement reason minimum length enforced", error_code=4025,
    )
    # The audit default must be UTC even on a non-UTC SQL session.
    execute(
        "SET time_zone='+03:00'; "
        "INSERT INTO recruitment_exam_reinstatements "
        "(community_id,attempt_id,application_id,stage_id,reviewed_by_user_id,"
        "reason,previous_focus_losses,original_started_at,original_expires_at,expires_at) "
        "SELECT community_id,id,application_id,stage_id,981003,"
        "'Perda de foco causada por um alerta do sistema',3,started_at,expires_at,"
        "DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 60 MINUTE) "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1"
    )
    count(
        "SELECT COUNT(*) FROM recruitment_exam_reinstatements "
        "WHERE community_id=981001 "
        "AND ABS(TIMESTAMPDIFF(SECOND,reinstated_at,UTC_TIMESTAMP(6)))<5",
        1, "reinstatement audit remains UTC in non-UTC SQL sessions",
    )
    count(
        "SELECT COUNT(*) FROM recruitment_exam_reinstatements r "
        "JOIN recruitment_candidate_attempts a ON a.community_id=r.community_id "
        "AND a.id=r.attempt_id "
        "WHERE r.community_id=981001 "
        "AND r.original_started_at=a.started_at "
        "AND r.original_expires_at=a.expires_at",
        1, "original attempt timing is captured for later audit",
    )
    rejected(
        "INSERT INTO recruitment_exam_reinstatements "
        "(community_id,attempt_id,application_id,stage_id,reviewed_by_user_id,"
        "reason,previous_focus_losses,original_started_at,original_expires_at,expires_at) "
        "SELECT community_id,id,application_id,stage_id,981003,"
        "'Duplicação não autorizada da liberação administrativa',3,started_at,expires_at,"
        "DATE_ADD(UTC_TIMESTAMP(6),INTERVAL 60 MINUTE) "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "only one restoration per attempt", error_code=1062,
    )
    execute(
        "INSERT INTO recruitment_exam_incident_notices "
        "(community_id,application_id,stage_id,attempt_id,event_type) "
        "SELECT community_id,application_id,stage_id,id,'BLOCKED' "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1"
    )
    rejected(
        "INSERT INTO recruitment_exam_incident_notices "
        "(community_id,application_id,stage_id,attempt_id,event_type) "
        "SELECT 981002,application_id,stage_id,id,'BLOCKED' "
        "FROM recruitment_candidate_attempts "
        "WHERE community_id=981001 AND application_id=985001 LIMIT 1",
        "cross-Community notice forbidden", error_code=1452,
    )
    execute(
        "INSERT INTO recruitment_exam_notice_reads (community_id,notice_id,user_id) "
        "SELECT community_id,id,981001 FROM recruitment_exam_incident_notices "
        "WHERE community_id=981001 LIMIT 1"
    )
    rejected(
        "INSERT INTO recruitment_exam_notice_reads (community_id,notice_id,user_id) "
        "SELECT 981002,id,981003 FROM recruitment_exam_incident_notices "
        "WHERE community_id=981001 LIMIT 1",
        "cross-Community acknowledgement forbidden", error_code=1452,
    )

    # Frozen electorate is separate from legacy assessments and ballots. No
    # migration invents a roster from historical/live role assignments.
    count("SELECT COUNT(*) FROM recruitment_vote_electorates", 0,
          "no existing candidacy gets a fabricated electorate")
    count("SELECT COUNT(*) FROM recruitment_vote_electorate_members", 0,
          "no existing ballot gets a fabricated elector")
    count("SELECT COUNT(*) FROM flyway_schema_history WHERE success=1 AND version='20261215.003'",
          1, "electorate migration recorded once")
    header = "INSERT INTO recruitment_vote_electorates (community_id,application_id,stage_id,member_count) "
    member = "INSERT INTO recruitment_vote_electorate_members (community_id,application_id,stage_id,voter_user_id) "
    rejected(header + "VALUES (981002,985001,984001,1)", "electorate cannot cross Community", error_code=1452)
    rejected(header + "VALUES (981001,985001,984003,1)", "electorate cannot cross process version", error_code=1452)
    rejected(member + "VALUES (981001,985001,984001,981003)", "member requires existing electorate", error_code=1452)
    execute("SET time_zone='+03:00'; " + header + "VALUES (981001,985001,984001,1)")
    count("SELECT COUNT(*) FROM recruitment_vote_electorates WHERE community_id=981001 "
          "AND ABS(TIMESTAMPDIFF(SECOND,frozen_at,UTC_TIMESTAMP(6)))<5",
          1, "electorate timestamp remains UTC")
    rejected(header + "VALUES (981001,985001,984001,1)", "one snapshot per application stage", error_code=1062)
    rejected(member + "VALUES (981001,985001,984001,981002)", "voter requires same-Community membership", error_code=1452)
    execute(member + "VALUES (981001,985001,984001,981003)")
    rejected(member + "VALUES (981001,985001,984001,981003)", "one membership per voter", error_code=1062)
    rejected(member + "VALUES (981002,985001,984001,981002)", "member cannot cross snapshot Community", error_code=1452)
    rejected("DELETE FROM recruitment_vote_electorates WHERE community_id=981001 AND application_id=985001 AND stage_id=984001",
             "snapshot cannot be deleted while member evidence exists", error_code=1451)
    # An empty but explicitly frozen group is distinct from a missing snapshot.
    execute(header + "VALUES (981002,985002,984002,0)")
    count("SELECT COUNT(*) FROM recruitment_vote_electorates WHERE community_id=981002 AND member_count=0",
          1, "empty electorate can be recorded without fabricating voters")

    # Final deciders: exactly one target, always inside the same Community.
    count("SELECT COUNT(*) FROM recruitment_stage_deciders", 0,
          "no existing stage gets a fabricated decider")
    decider = ("INSERT INTO recruitment_stage_deciders "
               "(community_id,process_version_id,stage_id,user_id,role_id,created_by_user_id) ")
    rejected(decider + "VALUES (981001,983001,984001,NULL,NULL,981002)",
             "decider requires a person or role", error_code=4025)
    execute(decider + "VALUES (981001,983001,984001,981003,NULL,981002)")
    rejected(decider + "VALUES (981001,983001,984001,981003,NULL,981002)",
             "one decider designation per person and stage", error_code=1062)
    rejected(decider + "VALUES (981002,983001,984001,981003,NULL,981002)",
             "decider cannot cross Community", error_code=1452)

    compose(
        "run", "--rm", "--no-deps", "flyway",
        "-locations=filesystem:/flyway/baseline,filesystem:/flyway/official",
        "validate",
    )
    print("PASS: recruitment foundation migration + tenant/version isolation")


def main() -> int:
    result = 0
    preflight_accepted = False
    try:
        safety_preflight()
        preflight_accepted = True
        run()
    except SmokeFailure as error:
        print(f"Recruitment smoke failed: {error}", file=sys.stderr)
        result = 1
    finally:
        if preflight_accepted:
            down()
            try:
                assert_no_resources_remain()
            except SmokeFailure as error:
                print(f"Cleanup failed: {error}", file=sys.stderr)
                result = 1
    return result


if __name__ == "__main__":
    raise SystemExit(main())
