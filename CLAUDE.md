# DutchCart Analytics — notes for Claude

## Who I am and how I want to work
- I'm Puja, moving from test automation / data quality into Analytics Engineer and Data Engineer roles. This is my portfolio project.
- **I want to learn, not just get finished code.** Guide me step by step: explain, give me a skeleton with `???` blanks, and let me type it. Only write code yourself when I ask you to.
- Use very simple English, real-life analogies, and a short one-line takeaway at the end.
- Show the expected output at each step, so I can check my result.
- Keep messages short and direct.
- Honest framing: never write something into the README or my CV that the project doesn't actually do.

## What the project is
A simulated Dutch webshop. Business question from the CEO:
"Where are we losing money, and where should next quarter's budget go?"

Flow: Python generator -> RAW (DuckDB) -> dbt STAGING (11 views) -> MARTS (star schema) -> MetricFlow semantic layer -> CSV exports -> Tableau.

- `generator/live_feed.py` creates 11 source tables with deliberate data quality problems (`history --days 180` or `live --batches N`).
- `loader/load_to_duckdb.py` loads raw JSON into `raw.<table>` (record, file_name, loaded_at).
- `dutchcart/` is the dbt project.
  - Marts: `fct_orders`, `fct_order_items`, `fct_marketing_daily`, `fct_sessions`, `dim_customers`, `dim_products`, `dim_date`.
  - Tests in `models/marts/_marts.yml` (65 tests, all passing).
  - Semantic layer in `models/marts/_semantic.yml`: 16 metrics (revenue, aov, roas, return_rate, late_delivery_rate, conversion_rate, ...).
  - Cross-database macros in `macros/cross_db.sql` (the same models run on Snowflake and DuckDB).
  - Stakeholder SQL answers in `analyses/` (the answer is written in comments at the top of each file).
- `run_pipeline.sh` runs everything: generate -> load -> dbt build -> export CSVs (`--reset` starts fresh and backs up old data).
- CI: `.github/workflows/dbt.yml` generates 30 days of test data and runs `dbt build --target duckdb --profiles-dir ci` on every push and pull request.

## How to run things (gotchas we hit before)
- Run dbt from the `dutchcart/` folder: `cd dutchcart && uv run dbt build`. From the root you get "No dbt_project.yml found".
- Open DuckDB from the **project root**: `duckdb -ui dutchcart.duckdb`. From another folder DuckDB silently creates a new empty database.
- DuckDB allows one writer: close the UI (`.quit` or Ctrl+C) before `dbt build`, otherwise you get a lock error. To kill a stuck UI: `pkill -f "duckdb -ui"`.
- MetricFlow: `uv run mf query --metrics conversion_rate --group-by session__device` (needs `DBT_PROFILES_DIR=~/.dbt`).
- Never show or commit `~/.dbt/profiles.yml`, `.env` or `*.p8` files (they hold credentials).

## Findings so far (in the README)
1. Revenue +11% Jul->Oct, but AOV is slowly falling (EUR 346 -> 329).
2. Returns cost ~EUR 310K (~12% of revenue): Fashion 36% and Shoes 29% return rate; Electronics low rate but biggest loss.
3. DPD is late 15.9% vs DHL 8.6%; late orders get ~2.4 stars vs ~4.2 on time.
4. Mobile converts 3.2% vs desktop 5.5%.
5. TikTok/Instagram low ROAS is a cost-per-click problem, not a traffic quality problem.

## Status (Dec 2026): project wrapped up, agent paused
- Pipeline, marts, tests, semantic layer, analyses and findings are done.
- Agent building blocks in `agent/`: `tools.py` (`run_metric`, `list_dimensions` via `mf`), `menu.py` (`load_metrics` from `_semantic.yml`), `brain.py` (`ask()` via Ollama, model `qwen3:8b`; the Mac has 16 GB RAM, so keep models around 8B).
- Each metric only allows its own group-bys (e.g. `roas` -> `marketing_day__*`, `conversion_rate` -> `session__*`). Use `list_dimensions` and don't guess.

## Next steps (if the project is picked up again)
1. **AI analyst agent**: Ollama tool calling (the LLM picks a metric and group-by -> `run_metric` -> the LLM explains the answer), then an eval set of 10–15 questions with known correct answers.
2. Discounts / promo code analysis (does a promo code lower AOV?).
3. Tableau dashboard on the CSV exports, published on Tableau Public. Tableau Public is installed. Where we stopped (Dec 2026):
   - `scripts/export_marts.py` exports only 6 marts: add `fct_sessions` (and change "6" to "7" in the docstring).
   - First chart: `fct_orders.csv`, Month(Order Date) vs SUM(Net Revenue), with the filter Is Paid = True (expect ~EUR 500K/month).
   - Relationships: `fct_order_items`–`dim_products` on `product_id`, `fct_orders`–`dim_customers` on `customer_id`.
   - Open loose end: `agent/tools.py` `list_dimensions` still has `"???"` (should be `"dimensions"`) and `startswith("")` (should be `"•"`), plus a duplicate `if __name__` block.
4. Later: a separate QA project.
