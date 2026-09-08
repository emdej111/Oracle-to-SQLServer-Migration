#!/usr/bin/env bash
# Trap 13: two sessions at the same time, a writer and a reader.
# Runs the pair on Oracle, on SQL Server without row versions and with them.
#
# READ_COMMITTED_SNAPSHOT is switched off for a few seconds, only in the database
# WarehouseOps. Other open transactions in this database are rolled back.
set -euo pipefail
cd "$(dirname "$0")/../.."
folder="06-Traps/13-Readers-And-Writers"
temp="$(mktemp -d)"

set_row_versions() {
    cat > "$temp/set.sql" <<SQL
ALTER DATABASE WarehouseOps SET READ_COMMITTED_SNAPSHOT $1 WITH ROLLBACK IMMEDIATE;
GO
SET NOCOUNT ON;
SELECT d.is_read_committed_snapshot_on AS ReadsRowVersions FROM sys.databases d WHERE d.name = 'WarehouseOps';
GO
SQL
    tools/run-sqlserver.sh "$temp/set.sql" 2>/dev/null
}

# The setting of the migration is restored, also after an error or Ctrl+C
restore() {
    set_row_versions ON > /dev/null
    rm -rf "$temp"
}
trap restore EXIT

run_pair() { # $1 = oracle or sqlserver, $2 = end of the file name
    "tools/run-$1.sh" "$folder/Writer-$2.sql" > "$temp/writer-$1.log" 2>&1 &
    local writer=$!
    sleep 2 # the writer has changed the row and still holds it for 4 seconds
    "tools/run-$1.sh" "$folder/Reader-$2.sql" 2>/dev/null
    wait "$writer" || { cat "$temp/writer-$1.log"; return 1; }
}

# Oracle runs at the same time as the first SQL Server pair, they do not share anything
run_pair oracle Oracle > "$temp/oracle.txt" &
oracle_pair=$!

set_row_versions OFF > /dev/null
run_pair sqlserver SQLServer > "$temp/off.txt"

wait "$oracle_pair"
echo "== 1 Oracle"
cat "$temp/oracle.txt"
echo "== 2 SQL Server, READ_COMMITTED_SNAPSHOT OFF"
cat "$temp/off.txt"

echo "== 3 SQL Server, READ_COMMITTED_SNAPSHOT ON"
set_row_versions ON > /dev/null
run_pair sqlserver SQLServer
