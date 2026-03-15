#!/bin/bash
set -euo pipefail

DB_URL="${DB_URL:-postgresql://postgres:password@localhost:5432/postgres?sslmode=disable}"

echo "=== Melange non-propagating relation bug reproduction ==="
echo ""
echo "Bug: list_*_objects recursive CTE propagates ALL base results through"
echo "parent TTU, including results from non-propagating relations."
echo ""

# Apply melange schema
echo "1. Applying melange schema..."
melange migrate --db "$DB_URL" --schema model.fga --force 2>&1 | tail -1

# Run test
echo "2. Running test..."
echo ""
psql "$DB_URL" -f test.sql 2>&1
