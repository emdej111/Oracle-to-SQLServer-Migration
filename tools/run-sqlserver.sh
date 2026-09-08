#!/usr/bin/env bash
# Runs one or more SQL files in the SQL Server container, in the given order.
# Usage: tools/run-sqlserver.sh <file.sql> [<file.sql> ...]
#
# The password is read from the environment of the container, so it is never
# written on the screen, in the repository or in the list of processes.
set -euo pipefail

CONTAINER="${SQLSERVER_CONTAINER:-sql2022}"

for file in "$@"; do
    echo ">>> SQL Server: ${file}" >&2
    # -b stops at the first error, -I turns on QUOTED_IDENTIFIER (needed by the
    # filtered index), -x keeps $(...) inside the data from being replaced.
    docker exec -i "$CONTAINER" bash -c '
        SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd \
            -S localhost -U sa -C -b -I -x -W -s "|"' < "$file"
done
