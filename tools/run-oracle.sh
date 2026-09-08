#!/usr/bin/env bash
# Runs one or more SQL files in the Oracle container, in the given order.
# Usage: tools/run-oracle.sh <file.sql> [<file.sql> ...]
#
# The password is read from the environment of the container, so it is never
# written on the screen, in the repository or in the list of processes.
set -euo pipefail

CONTAINER="${ORACLE_CONTAINER:-oracle-warehouse}"

for file in "$@"; do
    echo ">>> Oracle: ${file}" >&2
    # NLS_LANG keeps letters such as é intact, SQLBLANKLINES allows an empty
    # line inside a statement, DEFINE OFF stops & from asking for a value.
    docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 "$CONTAINER" bash -c '
        { printf "WHENEVER OSERROR EXIT FAILURE\nWHENEVER SQLERROR EXIT FAILURE ROLLBACK\n"
          printf "CONNECT %s/%s@//localhost/FREEPDB1\n" "$APP_USER" "$APP_USER_PASSWORD"
          printf "SET SQLBLANKLINES ON\nSET DEFINE OFF\nSET LINESIZE 200\nSET PAGESIZE 100\nSET TAB OFF\n"
          cat
        } | sqlplus -s /nolog' < "$file"
done
