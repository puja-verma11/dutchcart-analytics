#!/bin/bash
# DutchCart pipeline: one command runs everything, in order.
# Usage:  ./run_pipeline.sh          -> add a new batch of data
#         ./run_pipeline.sh --reset  -> start fresh (old data is backed up, not deleted)

set -e    # stop at the first error, so bad data never reaches the dashboard

cd "$(dirname "$0")"    # always run from the project root

if [ "$1" == "--reset" ]; then
    echo "== Reset: backing up old data =="
    mv data "data_backup_$(date +%Y%m%d_%H%M%S)"
    echo "== 1. Generate 180 days of history =="
    uv run python generator/live_feed.py history --days 180
else
    echo "== 1. Generate a new live batch =="
    uv run python generator/live_feed.py live --batches 3 --interval 1
fi

echo "== 2. Load into DuckDB RAW =="
uv run python loader/load_to_duckdb.py

echo "== 3. dbt build (models + tests) =="
cd dutchcart
uv run dbt build
cd ..

echo "== 4. Export marts to CSV for Tableau =="
uv run python scripts/export_marts.py

echo "== Done! Refresh Tableau to see the new data =="