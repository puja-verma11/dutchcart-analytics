# DutchCart Analytics

**An end-to-end e-commerce analytics project for a (simulated) Dutch online shop.**
Python → Snowflake / DuckDB → dbt (staging, marts, tests) → SQL analysis → semantic layer → dashboard

---

## The business problem

DutchCart is a fictional Dutch online shop selling Fashion, Shoes, Electronics, Home, Beauty and Sports, delivered by PostNL, DHL and DPD.

Sales are coming in, but management suspects **profit is leaking**:

- many **returns**, especially in Fashion and Shoes
- rising **ad spend** across Google, Instagram, TikTok, TV and radio, with no clear view of what pays off
- complaints about **late parcels**
- many website visitors **leave without buying**

The CEO's question:

> **"Where are we losing money, and where should we put next quarter's budget?"**

## Stakeholders and the questions this project answers

| Stakeholder | Question | KPI |
|---|---|---|
| CEO / Finance | Are we growing? Where does revenue come from? | Revenue, orders, average order value (AOV) |
| Marketing | Which channel is worth the money? | ROAS (revenue ÷ ad spend) per channel |
| Customer / CRM | Do customers come back? | Repeat customer rate, customer value segments |
| Operations | Which carrier is late, and what does it cost us? | Late delivery %, returns and bad reviews after late delivery |
| Category / Buying | Which categories lose money through returns? | Return rate and revenue lost per category |
| E-commerce / Web | Where do visitors drop off? | Funnel conversion: view → cart → checkout → purchase |

## Architecture

![DutchCart data flow: RAW, STAGING, MARTS](docs/architecture.svg)

<details>
<summary>Detailed lineage: which staging views feed each mart</summary>

```mermaid
flowchart LR
    GEN["Python generator<br/>history + live batches"] --> FILES["Landing files<br/>JSON lines"]
    FILES -->|"load_to_snowflake.py<br/>PUT + COPY INTO"| RAW
    FILES -->|"load_to_duckdb.py"| RAW

    subgraph RAW["RAW: 11 tables, JSON as-is"]
        r1["orders, order_items, products,<br/>customers, payments, shipments,<br/>returns, reviews, web_events,<br/>inventory_snapshots, marketing_spend"]
    end

    RAW -->|"dbt: unpack, rename,<br/>clean, flag"| STAGING

    subgraph STAGING["STAGING: 11 views, one per source"]
        s_orders[stg_orders]
        s_items[stg_order_items]
        s_products[stg_products]
        s_customers[stg_customers]
        s_shipments[stg_shipments]
        s_returns[stg_returns]
        s_reviews[stg_reviews]
        s_web[stg_web_events]
        s_spend[stg_marketing_spend]
        s_pay[stg_payments]
        s_inv[stg_inventory_snapshots]
    end

    subgraph MARTS["MARTS: 7 tables, star schema"]
        f_orders[fct_orders]
        f_items[fct_order_items]
        f_mkt[fct_marketing_daily]
        f_sess[fct_sessions]
        d_customers[dim_customers]
        d_products[dim_products]
        d_date[dim_date]
    end

    s_orders --> f_orders
    s_items --> f_orders
    s_shipments --> f_orders
    s_returns --> f_orders
    s_reviews --> f_orders

    s_items --> f_items
    s_returns --> f_items
    f_orders --> f_items

    s_spend --> f_mkt
    s_web --> f_mkt
    f_orders --> f_mkt

    s_web --> f_sess

    s_customers --> d_customers
    f_orders --> d_customers
    s_products --> d_products

    MARTS --> OUT["SQL analysis, semantic layer,<br/>dashboard"]

    classDef fact fill:#FAECE7,stroke:#993C1D,color:#712B13
    classDef dim fill:#E1F5EE,stroke:#0F6E56,color:#085041
    class f_orders,f_items,f_mkt,f_sess fact
    class d_customers,d_products,d_date dim
```

</details>

Facts (coral) record **what happened** (orders, items, marketing days, website visits). Dimensions (green) describe **who, what and when** (customers, products, dates). `dim_date` is generated (a calendar), and `stg_payments` / `stg_inventory_snapshots` are ready for later analyses.

**Why 11 staging models but only 7 marts?** Staging follows the *sources* (one view per source table). Marts follow the *business questions*, and one mart often combines several staging views.

| Layer | Schema (Snowflake and DuckDB) | What happens |
|---|---|---|
| **Raw** (bronze) | `RAW` | Files loaded as-is into a JSON column (`VARIANT` in Snowflake), with file name and load time |
| **Staging** (silver) | `STAGING` | One view per source: JSON unpacked, columns renamed and typed, bad data fixed or flagged |
| **Marts** (gold) | `MARTS` | Business-ready tables in a star schema: facts (events) and dimensions (who / what) |

## Data

The data is **simulated with realistic business patterns** by `generator/live_feed.py`: 11 source tables (orders, order items, products, customers, payments, shipments, returns, reviews, web events, inventory snapshots, marketing spend), 180 days of history, plus "live" batches on demand.

Data-quality problems are added **on purpose**, so the pipeline has real issues to solve:

| Problem | How it is handled |
|---|---|
| Prices stored as text (`"€19,99"`) | **Fixed** in staging: cleaned and cast to a number |
| Duplicate web events | **Removed** with `row_number()` + `qualify` |
| Orders dated in the future | **Flagged** in staging, **excluded** from marts |
| Missing email, postcode or delivery date | **Flagged** (`is_missing_...`), not deleted |

Rule used: *fix what is certain, flag what is not.*

## Data quality and testing

Every model is tested with dbt (all passing):

- `unique` / `not_null` on every key, which also guards against join fan-out in the marts
- `relationships`, e.g. every order item belongs to an existing order and product
- `accepted_values` for statuses, channels, carriers, payment methods and so on
- **Reconciliation test**: the sum of order-item revenue must match each order's subtotal (source-to-target check)

## dbt models

**Staging (11):** `stg_orders`, `stg_order_items`, `stg_products`, `stg_customers`, `stg_payments`, `stg_shipments`, `stg_returns`, `stg_reviews`, `stg_web_events`, `stg_inventory_snapshots`, `stg_marketing_spend`

**Marts:**

| Model | Type | Grain (one row =) | Answers |
|---|---|---|---|
| `fct_orders` | fact | one order (items, delivery, return, review) | revenue, AOV, late delivery, returns |
| `fct_order_items` | fact | one product in a paid order | best sellers, return rate per category |
| `fct_marketing_daily` | fact | one channel per day (spend, visits, orders, revenue) | ROAS, cost per order |
| `dim_customers` | dimension | one customer (lifetime orders, revenue, segment) | repeat rate, best customers |
| `dim_products` | dimension | one product (category, price, margin) | category and margin analysis |
| `dim_date` | dimension | one calendar day | trends by month, weekday, TV days |
| `fct_sessions` | fact | one website visit (session) | conversion funnel: visit → cart → checkout → purchase |

**Semantic layer (MetricFlow):** 16 metrics defined once in `models/marts/_semantic.yml`, including revenue, AOV, ROAS, return rate, late delivery rate and conversion rate. Example:

```bash
uv run mf query --metrics conversion_rate --group-by session__device
```

**Analyses:** stakeholder questions answered in SQL, with the answer written at the top of each file, in `dutchcart/analyses/`.

## AI analyst agent (prototype, paused)

Goal: a manager asks a question in plain English ("Which device converts worst?"), and an LLM answers it **only through the semantic layer**. The LLM picks a metric and a group-by, MetricFlow calculates the number, and the LLM explains the result. Because the LLM can only choose from the 16 defined metrics, it cannot invent its own SQL or numbers.

The LLM runs locally with [Ollama](https://ollama.com) (`qwen3:8b`): free, and no data leaves the machine.

| Part | File | Status |
|---|---|---|
| Tool: run a MetricFlow query from Python | `agent/tools.py` | done |
| Menu: read the metric list from `_semantic.yml` | `agent/menu.py` | done |
| Local LLM connection (Ollama) | `agent/brain.py` | done |
| Allowed group-bys per metric | `agent/tools.py` | done |
| LLM picks metric + group-by (tool calling) and explains the answer | | next step |
| Eval set: 10–15 questions with known correct answers | | next step |

The building blocks work on their own; the agent does not yet answer questions end to end.

**Runs on two databases:** the same models build on **Snowflake** and on **DuckDB** (free, local). Small adapter-aware macros in `macros/cross_db.sql` write the right SQL for each, e.g. `{{ json_field('order_id', 'string') }}` becomes `record:order_id::string` on Snowflake and `cast(record->>'order_id' as varchar)` on DuckDB.

## Project structure

```
dutchcart-analytics/
├── generator/live_feed.py         # simulates the shop (history + live batches)
├── loader/load_to_snowflake.py    # PUT + COPY INTO Snowflake RAW, then archives files
├── loader/load_to_duckdb.py       # same RAW tables in a local DuckDB file
├── dutchcart/                     # dbt project
│   ├── models/staging/            # 11 staging models + sources + tests
│   ├── models/marts/              # facts and dimensions
│   ├── macros/                    # schema naming + cross-database helpers
│   ├── ci/profiles.yml            # connection settings for CI (no secrets)
│   └── tests/                     # custom data tests (reconciliation)
├── agent/                         # AI analyst agent (prototype): tools, metric menu, local LLM
├── snowflake/sql/                 # exploration queries
├── pyproject.toml / uv.lock       # Python dependencies (uv)
└── README.md
```

## How to run

Requirements: Python 3.13 and [uv](https://docs.astral.sh/uv/). Snowflake is optional: the project runs fully on DuckDB.

```bash
# 1. install dependencies
uv sync

# 2. generate data
uv run python generator/live_feed.py history --days 180
uv run python generator/live_feed.py live --batches 10 --interval 5   # optional: new data
```

**Option A: DuckDB (free, local, no account)**

```bash
uv run python loader/load_to_duckdb.py
cd dutchcart
uv run dbt build --target duckdb        # needs a "duckdb" target in ~/.dbt/profiles.yml
```

Query the result in a browser with the DuckDB UI: `duckdb -ui dutchcart.duckdb` (close it before the next build: DuckDB allows one writer at a time).

**Option B: Snowflake**

```bash
# .env with SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, SNOWFLAKE_PASSWORD (never committed)
uv run python loader/load_to_snowflake.py
cd dutchcart
uv run dbt build --target dev
```

## Roadmap

- [x] Data generator with realistic dirty data
- [x] Snowflake loader (internal stage, COPY INTO)
- [x] dbt staging layer with tests
- [x] Marts: 4 facts + 3 dimensions in a star schema
- [x] Portable: runs on Snowflake and DuckDB (cross-database macros)
- [x] Website funnel mart (`fct_sessions`)
- [x] Semantic layer: 16 metrics defined once in dbt (MetricFlow)
- [x] CI with GitHub Actions: generates test data and runs all models and tests on every push and pull request
- [x] One-command pipeline (`run_pipeline.sh`)
- [x] SQL analysis: CEO and Operations questions
- [ ] SQL analysis: discounts and promo codes
- [ ] Tableau dashboard on top of the marts
- [ ] AI analyst agent that answers questions through the semantic layer, with an eval set (building blocks done: see [AI analyst agent](#ai-analyst-agent-prototype-paused))

## Key findings

Based on 180 days of simulated data (June – November 2026).

1. **Revenue is growing, basket size is not.** Revenue grew 11% from July to October (~€500K/month), driven by more orders. Average order value is slowly falling (€346 → €329).
2. **Returns cost ~€310K (~12% of revenue).** Fashion (36%) and Shoes (29%) have the highest return rates, pointing to a sizing problem. Electronics is returned rarely (6.6%) but is the biggest loss (€107K) because items are expensive.
3. **DPD is late twice as often as DHL** (15.9% vs 8.6%) and is a day slower. Late orders get ~2.4 review stars vs ~4.2 on time, for every carrier.
4. **Mobile converts badly.** 60% of visits are on mobile, but mobile converts at 3.2% vs 5.5% on desktop.
5. **Low ROAS on TikTok and Instagram is a cost problem, not a traffic problem.** Their visitors convert about as well as Google's (~3.7%), but their clicks cost much more.

**Recommendations:** add size guides and fit reviews for Fashion and Shoes; move volume from DPD to DHL or renegotiate DPD's delivery promise; improve the mobile shopping experience; lower cost per click on TikTok and Instagram or shift budget to Google and affiliate.

---

**Author:** Puja Verma · [LinkedIn](https://linkedin.com/in/puja-verma-19b668103) · [GitHub](https://github.com/puja-verma11)
