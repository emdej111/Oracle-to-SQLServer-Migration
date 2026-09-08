#!/usr/bin/env bash
# Copies the rows from Oracle to SQL Server. Run it after files 01 to 06.
# The target tables must be empty. If one row fails, nothing is loaded.
set -euo pipefail
cd "$(dirname "$0")/.."

load_file="$(mktemp)"
trap 'rm -f "$load_file"' EXIT

# The export goes to a file first. In a direct pipe a broken export would end the
# input early, and SQL Server could not tell this from a complete one.
tools/run-oracle.sh 03-Target-SQLServer/07-Export-From-Oracle.sql > "$load_file"
echo "Exported rows: $(grep -c '^INSERT' "$load_file")"

tools/run-sqlserver.sh "$load_file"
tools/run-sqlserver.sh 03-Target-SQLServer/08-Restart-Sequences.sql
