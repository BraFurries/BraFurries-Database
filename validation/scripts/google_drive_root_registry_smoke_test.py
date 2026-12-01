#!/usr/bin/env python3
"""Verify the root registry migration and existing grants in disposable MariaDB."""
from __future__ import annotations

import sys
from smoke_test import (
    SmokeFailure, assert_no_resources_remain, compose, down,
    expect_sql_failure, query, require_equal, safety_preflight, start_empty_database,
)

TABLE = "platform_google_drive_managed_folders"
GRANTS = "platform_google_drive_role_grants"
COLUMNS = "(google_subject,root_folder_id,folder_id,parent_folder_id,folder_name,registered_by_user_id,verified_by_user_id)"


def insert_folder(folder: str, parent: str) -> str:
    return f"INSERT INTO {TABLE} {COLUMNS} VALUES ('subject_fixture','root_fixture','{folder}',{parent},'Fixture',9011,9011)"


def main() -> int:
    preflight = False
    result = 0
    try:
        safety_preflight()
        preflight = True
        for preapplied in (False, True):
            down()
            start_empty_database()
            compose("run", "--rm", "flyway", "-target=20261201.003", "migrate")
            query("INSERT INTO users (id,display_name) VALUES (9011,'Owner fixture')")
            query("INSERT INTO communities (id,name) VALUES (9011,'Community fixture')")
            query("INSERT INTO community_team_roles (id,community_id,name,active) VALUES (9011,9011,'Role fixture',1)")
            query(insert_folder("child_fixture", "'root_fixture'"))
            query(f"INSERT INTO {GRANTS} (google_subject,root_folder_id,folder_id,role_id,permission_code,granted_by_user_id) VALUES ('subject_fixture','root_fixture','child_fixture',9011,'VIEW',9011)")
            expect_sql_failure(insert_folder("root_fixture", "'provider_parent'"), "old root restriction")
            if preapplied:
                query("""
                    ALTER TABLE platform_google_drive_managed_folders
                        DROP CONSTRAINT ck_pgd_folder_not_root,
                        DROP CONSTRAINT ck_pgd_folder_not_self,
                        MODIFY COLUMN parent_folder_id VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NULL,
                        ADD CONSTRAINT ck_pgd_folder_parent CHECK (
                            (folder_id = root_folder_id AND parent_folder_id IS NULL)
                            OR (folder_id <> root_folder_id AND parent_folder_id IS NOT NULL AND folder_id <> parent_folder_id)
                        )
                """)
                require_equal(query("SELECT COUNT(*) FROM flyway_schema_history WHERE version='20261201.004'"), "0", "manual ALTER is not recorded by Flyway")
            compose("run", "--rm", "flyway", "migrate")
            require_equal(query("SELECT COUNT(*) FROM flyway_schema_history WHERE version='20261201.004' AND success=1"), "1", "Flyway records migration once")
            require_equal(query(f"SELECT COUNT(*) FROM {TABLE}"), "1", "no implicit root registration")
            require_equal(query(f"SELECT parent_folder_id FROM {TABLE} WHERE folder_id='child_fixture'"), "root_fixture", "existing parent preserved")
            require_equal(query(f"SELECT CONCAT(folder_id,'|',role_id,'|',permission_code) FROM {GRANTS}"), "child_fixture|9011|VIEW", "existing role grant preserved")
            expect_sql_failure(insert_folder("root_fixture", "'provider_parent'"), "root must have no local parent")
            expect_sql_failure(insert_folder("bad_child", "NULL"), "non-root requires parent")
            expect_sql_failure(insert_folder("bad_child", "'bad_child'"), "self-parent rejected")
            query(insert_folder("root_fixture", "NULL"))
            require_equal(query(f"SELECT COUNT(*) FROM {TABLE} WHERE folder_id=root_folder_id AND parent_folder_id IS NULL"), "1", "explicit root registry")
            require_equal(query(f"SELECT COUNT(*) FROM {GRANTS} WHERE folder_id=root_folder_id"), "0", "root starts without grants")
            query(f"INSERT INTO {GRANTS} (google_subject,root_folder_id,folder_id,role_id,permission_code,granted_by_user_id) VALUES ('subject_fixture','root_fixture','root_fixture',9011,'VIEW',9011)")
            expect_sql_failure(f"INSERT INTO {GRANTS} (google_subject,root_folder_id,folder_id,role_id,permission_code,granted_by_user_id) VALUES ('other_subject','root_fixture','root_fixture',9011,'VIEW',9011)", "foreign subject must have its own registry")
            compose("run", "--rm", "flyway", "validate")
            print(f"PASS: root registration, existing grants, constraints and subject binding (preapplied={preapplied})")
    except SmokeFailure as error:
        print(f"Drive root registry smoke failed: {error}", file=sys.stderr)
        result = 1
    finally:
        if preflight:
            down()
            try:
                assert_no_resources_remain()
            except SmokeFailure as error:
                print(f"Teardown failed: {error}", file=sys.stderr)
                result = 1
    return result


if __name__ == "__main__":
    raise SystemExit(main())
