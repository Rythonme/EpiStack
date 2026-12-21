# EpiStack

Turn raw infectious disease surveillance data into aberration alerts, spatial risk maps and health-inequality reports. Pure R, no third-party dependencies, runs offline.

[中文说明](README.md) · Version `v1.4.0` · [Changelog](CHANGELOG.md) · [Roadmap](ROADMAP.md)

## What it is

A layered analysis chain. Each layer does one job, and layers talk to each other only through the same data contract, so you can use any layer on its own or run the whole chain.

| Layer | Package | Responsibility | Input → output |
|---|---|---|---|
| L0 | `epiCore` | Data contract, region codes, adjacency weights | raw table → contract table |
| L1 | `epiIngest` | Multi-source readers and QC | CSV / Excel / database / API → clean table |
| L2 | `epiAlert` | Seasonal baselines, aberration signals | table → alert list |
| L3 | `epiSpace` | Moran / LISA / BYM2 | table + weights → risk map |
| L3.5 | `epiRobust` | MAUP / weights / spatial SE / multiplicity | table + weights → robustness report |
| L4 | `epiIneq` | Concentration index / SII / decomposition | table + SES → inequality metrics |
| L5 | `epiReport` | Single-file HTML reports | layer results → shareable output |
| L6 | `epiFlow` | Orchestration and manifest | everything → one-command rerun |
| L7 | `epiCluster` | Poisson space-time scan | table + weights → space-time clusters |
| L8 | `epiEval` | Intervention evaluation (ITS + DiD) | table + intervention time → effects with CI |
| L9 | `epiSeries` | Negative binomial forecasting with backtest | table → point forecasts, intervals, coverage |
| L10 | `epiSurv` | Age standardization (ASR + SMR) | age-stratified table → standardized rates, SMR, intervals |

L0 (`epiCore`), L1 (`epiIngest`), L2 (`epiAlert`), L3 (`epiSpace`), L3.5 (`epiRobust`), L4 (`epiIneq`), L5 (`epiReport`), L6 (`epiFlow`), L7 (`epiCluster`), L8 (`epiEval`), L9 (`epiSeries`) and L10 (`epiSurv`) are released. All twelve layers install independently.

The contract — every layer reads and writes only these:

```r
# long table
date · region · count · population · disease

# geographic and socio-economic coding
geo   # region, population, ses, row/col or admin code

# adjacency weights (row-standardized, symmetric, no islands)
W
```

## Install

```r
# v1.4.0: install all twelve layers in one loop (or one by one)
base <- "https://github.com/Rythonme/EpiStack/releases/download/v1.4.0"
pkgs <- c(epiCore = "1.1.0", epiIngest = "1.0.0", epiAlert = "1.0.0",
          epiSpace = "1.0.0", epiRobust = "1.0.0", epiIneq = "1.0.0",
          epiReport = "1.0.0", epiFlow = "1.0.0", epiCluster = "1.0.0",
          epiEval = "1.0.0", epiSeries = "1.0.0", epiSurv = "1.0.0")
for (pkg in names(pkgs))
  install.packages(sprintf("%s/%s_%s.tar.gz", base, pkg, pkgs[[pkg]]),
                   repos = NULL, type = "source")

library(epiCore); library(epiIngest); library(epiAlert); library(epiSpace); library(epiRobust); library(epiIneq); library(epiReport); library(epiFlow); library(epiCluster); library(epiEval); library(epiSeries); library(epiSurv)
```

Plain R, no compiler or Rtools needed. For the development version see [epi-core/README.md](epi-core/README.md), [epi-ingest/README.md](epi-ingest/README.md), [epi-alert/README.md](epi-alert/README.md), [epi-space/README.md](epi-space/README.md), [epi-robust/README.md](epi-robust/README.md), [epi-ineq/README.md](epi-ineq/README.md), [epi-report/README.md](epi-report/README.md), [epi-flow/README.md](epi-flow/README.md), [epi-cluster/README.md](epi-cluster/README.md), [epi-eval/README.md](epi-eval/README.md), [epi-series/README.md](epi-series/README.md) and [epi-surv/README.md](epi-surv/README.md).

## Quickstart

```bash
git clone https://github.com/Rythonme/EpiStack.git
cd EpiStack

Rscript pipeline.R --check     # run the full chain and verify results (incl. the v1.0 integrated pilot)
Rscript pipeline.R --list      # show the layer plan only
```

Results land in `pipeline_out/`:

- `site/index.html` — report site, open in any browser
- `pilot_v1/全层集成试点报告.html` — the v1.0 integrated pilot: a synthetic panel of 36 districts × 24 months × 2 diseases flowing through L1 QC → L2 retrospective alerts → L3 hotspots → L3.5 robustness audit → L4 inequity → L5 integrated report
- `pipeline_manifest.json` — what ran, how long it took, contract version
- `<stage>/` — layer reports, alert CSV, stage caches

Run one chain on its own (from the repository root):

```bash
Rscript vertical_slice/run_e2e.R      # six-layer example, synthetic data
Rscript pilot_sim/run_pilot.R         # v1.0 integrated pilot, synthetic data
Rscript alert_demo/run_alert.R        # alerting demo: baseline → grading → retrospective scan
Rscript space_demo/run_space.R        # spatial demo: Moran → LISA → hotspots
Rscript series_demo/run_series.R      # forecasting demo: NB2 extrapolation + surge detection
Rscript surv_demo/run_surv.R          # standardization demo: crude-rate paradox + SMR recovery
Rscript case_panel/run_panel.R        # panel example, built-in synthetic data
```

None of them needs external data.

## Reading your own data with `epiCore`

```r
library(epiCore)

core <- read_counts(
  "counts.csv",
  geo       = geo,                 # region, population, ses, row, col
  time_step = "month",             # week / month / quarter / year / auto
  graph     = "provinces.graph",   # optional INLA adjacency; row/col builds a grid
  mapping   = list(date = "date", region = "province", count = "cases")
)

core$data                # date region count population disease year period
core$geo                 # normalized region codes
core$W                   # adjacency weights
core$qc$report           # rows flagged by each QC check
validate_contract(core)  # TRUE on success
```

`read_counts()` handles column aliases, BOM/whitespace/administrative suffixes, date parsing (`YYYY`, `YYYY-MM`, `YYYY-MM-DD`), duplicate keys and dirty rows, population denominators, period mapping, adjacency construction and contract validation.

| Function | Purpose |
|---|---|
| `read_counts()` | main reader and contract entry point, returns an `epi_contract` |
| `validate_contract()` / `epi_contract_check()` | strict / non-strict contract validation |
| `epi_schema()` | versioned contract definition (mirrors `inst/contract/schema.json`) |
| `normalize_region()` / `epi_region_codes()` | region normalization and code tables |
| `epi_adjacency()` / `epi_read_graph()` | grid rook/queen weights, INLA `.graph` adjacency |
| `epi_qc()` | standalone QC checker |
| `epi_period()` / `epi_wrap_period()` / `epi_period_label()` | week / month / quarter / year mapping |

Switch granularity with one argument:

```r
read_counts(x, time_step = "week")     # 52 periods
read_counts(x, time_step = "month")    # 12 periods
read_counts(x, time_step = "quarter")  # 4 periods
read_counts(x, time_step = "year")     # annual index
read_counts(x, time_step = "auto")     # inferred from date spacing
```

## Cleaning messy inputs with `epiIngest`

```r
library(epiIngest)

src <- ingest_source("csv", "counts.csv",
                     mapping = list(date = "date", region = "province", count = "cases"))

ingest_profile(ingest_read(src))   # column types, missingness, date range, duplicate keys

rules <- ingest_qc_default(geo)    # default rules + region whitelist
res   <- qc_apply(src, rules)      # errors dropped, warnings flagged, every row traced
qc_report(res, "qc_report.html")   # single-file report you can send back to the data owner

core <- ingest_counts(src, rules = rules, geo = geo, time_step = "month")
core$ingest$n_dropped              # rows removed by the rules
```

Rules can be stored as JSON next to your project and reused with `qc_apply(src, "config/qc_rules.json")`. Excel, databases, HTTP endpoints and raster covariates go through optional adapters; `epi_ingest_capabilities()` tells you exactly which ones the current machine can run.

## Alerting with `epiAlert`

```r
library(epiAlert)

x <- alert_counts(core)                 # contract table → baseline → exceedance → grading
x$alerts                                # date / region / count / upper / run length / level
x$summary                               # per region: counts by level, peak level, last signal

alert_report(x, "alerts.html")          # single-file report, ready to forward
alert_counts(core, assess = "latest")   # operational view: latest period only
```

Baselines use only history before the period being evaluated (same seasonal window, earlier
years only), so a retrospective scan never feeds a period into its own baseline. Four methods
(`seasonal` / `pooled` / `moving` / `poisson`) are picked automatically by granularity;
`alert_methods()` lists when each applies.

Thresholds are data, not code: `alert_rules(warn_ratio = 2, alarm_ratio = 3)` changes the
calibration, `alert_rules_write()` stores it as JSON with your project.

## Spatial patterns with `epiSpace`

```r
library(epiSpace)

x <- space_counts(core)                 # contract + weights → global → local → hotspots
x$global                                # Moran's I and permutation p-value
x$hotspots                              # per region: local I, p, HH/LL/HL/LH, category
space_report(x, "spatial-report.html")  # single-file report, ready to forward
```

Weights come from the upstream contract; `epiCore::epi_read_graph()` reads an
adjacency graph exported from real boundaries, and `space_weights(geo, style = "rook")`
builds one from grid coordinates.

Global Moran uses 999 permutations; local LISA labels a hotspot (HH), coldspot (LL)
or spatial outlier (HL/LH) only when the permutation p-value is significant.
Observations are aligned by the region names in the weight matrix — changing the
neighbourhood definition changes what the result means. For Bayesian modelling,
`space_bym2_template()` emits INLA data and code; this package does not fit models
and does not require INLA.

## Health inequality with `epiIneq`

```r
library(epiIneq)

d <- ineq_example()                  # 4×4 fictional grid, SES low→high
x <- ineq_counts(d)                  # curve → CI → SII → decomposition → accessibility
x$summary                            # seven metrics and how to read them
x$groups                             # low/high SES rates and shares
x$decompose                          # between / within / residual
ineq_report(x, "inequality-report.html")
```

CI = 1 − 2×(population-weighted concentration area); negative means the burden
falls on low-SES regions. SII is the predicted rate difference between the two ends.
CI, SII and the rate ratio must agree in direction before calling it evidence.
SES and coordinates are matched from the upstream `core$geo`; without coordinates
accessibility is skipped and the other metrics still compute. `ineq_methods()` lists
where each method applies.

## Robustness audit with `epiRobust`

```r
library(epiRobust)

d <- robust_example(n_side = 6L)   # 6x6 synthetic grid, no real cases
x <- robust_check(d, scales = c(1L, 2L, 3L),
                  styles = c("rook", "queen", "knn"),
                  n_perm = 199L, seed = 20261124L)
x$verdicts                         # four audit verdicts
x$maup$table                       # Moran / LISA / hotspots at each scale
robust_report(x, "robustness-report.html")
```

The audit asks whether a conclusion survives analyst choices: does the Moran sign flip under aggregation, do hotspots survive alternative adjacency definitions, does spatial dependence shrink standard errors, and how many hotspots survive multiplicity correction. In the demo, I = +0.9055 becomes -0.0009 at 3x aggregation and 12 raw hotspots drop to one. Only `stats` / `utils` are required.

## Turn results into a shareable one-page report with `epiReport`

```r
library(epiReport)

ex <- report_example()              # deterministic synthetic data, no RNG
b <- report_bundle("Weekly brief", kpis = list(
       rec = list(value = nrow(ex$counts), label = "records", tone = "g")),
     sections = list(
       trend = list(title = "Counts and baseline band",
                    html = svg_line(ex$band$period,
                                    ex$band$upper - 16, upper = ex$band$upper))))
report_bundle_page(b, "weekly.html")  # single-file HTML, no external assets, no JS
report_dashboard(project_items, file = "board.html")  # JS-free interactive board
report_redact(df, c("real-region-or-facility"))       # mask before sharing
```

Four chart primitives (line / bar / grid / concentration curve) each return a self-contained inline SVG; `report_page()` assembles header, KPIs, cards and footer into one HTML file ready to send by chat or email. Every text exit is escaped, and `report_redact()` masks sensitive strings before assembly; `report_methods()` lists the intended scope of each primitive.

## Incremental orchestration with `epiFlow`

```r
library(epiFlow)

plan <- flow_plan(".")               # load the declarative layer plan
res  <- flow_run_all(plan, out_dir = "pipeline_out")   # synthetic chains only (CI safe)
flow_summary(res)                    # ran / cached / skipped / failed counts
flow_changes(plan, out_dir = "pipeline_out")           # dry run: what would rerun

flow_manifest(res, plan)             # unified manifest with plan/contract versions
flow_site("pipeline_out/site", files = files, cards = cards, results = res)
flow_check("tests/smoke_e2e.R")      # end-to-end smoke-test hook
```

Each stage fingerprints its own script plus shared inputs with MD5; if the
fingerprint is unchanged and outputs exist, the stage is skipped entirely
(the same skip-if-unchanged semantics as mainstream pipeline tools). Pure base R — incremental reruns work offline.

## Space-time clusters with `epiCluster`

```r
library(epiCluster)

ex <- cluster_example()      # built-in deterministic demo with an injected cluster
ex$result                   # top cluster: O/E, LLR, p-value, time window

r <- cluster_scan(contract, W = W, n_mc = 999, seed = 42)
r$clusters                  # rank / regions / window / O/E / LLR / p
```

Kulldorff's Poisson space-time scan: every connected zone × every consecutive
window is evaluated in one vectorised pass; 999 Monte Carlo simulations run
in seconds in pure base R. Spatial layers answer "where"; this layer also
answers "when". A smooth null panel raises no alarm (see the built-in control).

## Intervention evaluation with `epiEval`

```r
library(epiEval)

ex <- eval_example()      # built-in deterministic demo: 12 regions × 48 periods
ex$result_its             # ITS: level-change RR ≈ 1.40, slope-change RR ≈ 1.01
ex$result_did             # DiD: post-intervention RR ≈ 1.46, parallel trends hold

# Your own data: ITS with only an intervention date, DiD with treated/control
its <- eval_its(contract, intervention = "2026-01")
did <- eval_did(panel, treated = c("A", "B"), intervention_time = "2026-01")
did$pre_trend             # pre-period parallel-trend test
```

Alerting answers "is anything abnormal", scanning answers "when and where",
and evaluation answers the final question: "did the intervention actually
change the counts, and by how much?" Both models run through `stats::glm`
in pure base R. For DiD, read the parallel-trend test first — the print
method flags an explicit warning when it fails.

## Age standardization with `epiSurv`

```r
library(epiSurv)

ex <- surv_example()      # deterministic demo: 12 regions × 4 age bands
ex$asr                    # direct method: older regions have ~2× crude rates → ASR equalizes
ex$smr                    # indirect method: injected regions get SMR ≈ 1.5

# Your own data: contract v0.2 reads the age column automatically
core <- read_counts(raw, geo = geo, by_age = TRUE)
asr <- surv_standardize(core, per = 100000)
smr <- surv_indirect(core, ref = core_low_risk)
smr$table$flag            # above / below / consistent with reference
```

Comparing crude rates across regions is a classic trap: different age
structures alone can produce a 2× gap. Direct standardization levels the
structure (region-to-region comparison); the indirect method answers
"how many times above the reference" (more robust for small counts).
Pure base R, no epitools / popEpi.

## Prospective forecasting with `epiSeries`

```r
library(epiSeries)

ex <- series_example()    # deterministic demo: 12 regions × 48 periods,
                          # last 3 periods injected with a 2× surge
ex$result                 # fit on 45 periods, forecast 3 ahead:
                          # all 3 observations exceed the 95% upper bound
ex$backtest               # rolling-origin backtest on smooth data

# Your own data:
fc <- series_forecast(contract, horizon = 3)
bt <- series_backtest(contract, n_test = 6, horizon = 1)
bt$metrics$coverage95     # below 0.9? do not trust the point forecast yet
```

Alerting baselines compare "this period vs the same period in past years";
prospective forecasting extrapolates the series' own trend and seasonality,
so the two exceedances can corroborate each other. The negative binomial
dispersion is estimated by profile likelihood and feeds directly into the
prediction intervals — pure base R, no MASS / forecast.

## Data and privacy

The repository contains synthetic data only: `demo/make_demo_data.R` generates a fixed-seed panel of 31 fictional regions (`D01`–`D31`). Every example and default run uses it.

Real surveillance data is never shipped or uploaded. Point an ignored local config (`case_panel/data_paths.local.R`, template in `data_paths.example.R`) or the `EPISTACK_PANEL_*` environment variables at your files; data stays read-only and outputs stay on your machine.

## Layout

```
EpiStack/
├── epi-core/                  # L0: formal R package (source, docs, tests, schema)
├── epi-ingest/                # L1: formal R package (readers, QC, reports, masking)
├── epi-alert/                 # L2: formal R package (baselines, grading, alert sheet)
├── epi-space/                 # L3: formal R package (Moran / LISA / hotspots / BYM2 template)
├── epi-robust/                # L3.5: formal R package (MAUP / weights / Conley SE / multiplicity)
├── epi-ineq/                  # L4: formal R package (curve / CI / SII / decomposition / access)
├── epi-report/                # L5: formal R package (SVG charts / assembly / board / masking)
├── epi-flow/                  # L6: formal R package (plan / fingerprint cache / manifest / site)
├── epi-cluster/               # L7: formal R package (connected zones / space-time scan / Monte Carlo)
├── epi-eval/                  # L8: formal R package (ITS / DiD / parallel-trend test)
├── epi-series/                # L9: formal R package (NB2 forecasting / rolling backtest)
├── epi-surv/                  # L10: formal R package (direct ASR / indirect SMR / standard pop)
├── ingest_demo/               # L1 demo: synthetic data → QC report → contract check
├── alert_demo/                # L2 demo: injected outbreak → retrospective scan → alert sheet
├── space_demo/                # L3 demo: injected cluster → hotspot detection → analysis sheet
├── ineq_demo/                 # L4 demo: disadvantaged grid → CI/SII → decomposition → access
├── robust_demo/               # L3.5 demo: multi-scale / multi-adjacency → robustness report
├── report_demo/               # L5 demo: four SVG charts → assembly → board → masking
├── flow_demo/                 # L6 demo: fingerprint cache → incremental rerun → manifest
├── cluster_demo/              # L7 demo: injected space-time cluster → scan → null control
├── eval_demo/                 # L8 demo: injected intervention effect → ITS/DiD recovery → null control
├── series_demo/               # L9 demo: injected end-period surge → prospective detection → null control
├── surv_demo/                 # L10 demo: crude-rate paradox leveled → SMR recovery → null control
├── demo/                      # synthetic data generator
├── vertical_slice/            # six-layer end-to-end example
├── case_panel/                # panel case (synthetic by default, --local for private data)
├── pipeline.R                 # orchestration entry point
└── tests/                     # end-to-end self-checks and baselines
```

## Documentation

- Online demo: [rythonme.github.io/EpiStack](https://rythonme.github.io/EpiStack/) (reports and board)
- [ROADMAP.md](ROADMAP.md) — layer release status
- [CHANGELOG.md](CHANGELOG.md) — change log
- [epi-core/README.md](epi-core/README.md) — L0 package usage and install details
- [epi-ingest/README.md](epi-ingest/README.md) — L1 package usage and install details
- [epi-alert/README.md](epi-alert/README.md) — L2 package usage and install details
- [epi-space/README.md](epi-space/README.md) — L3 package usage and install details
- [epi-robust/README.md](epi-robust/README.md) — L3.5 package usage and install details
- [epi-ineq/README.md](epi-ineq/README.md) — L4 package usage and install details
- [epi-report/README.md](epi-report/README.md) — L5 package usage and install details
- [epi-flow/README.md](epi-flow/README.md) — L6 package usage and install details
- [epi-cluster/README.md](epi-cluster/README.md) — L7 package usage and install details
- [epi-eval/README.md](epi-eval/README.md) — L8 package usage and install details
- [epi-series/README.md](epi-series/README.md) — L9 package usage and install details
- [epi-surv/README.md](epi-surv/README.md) — L10 package usage and install details

## License

MIT. Thresholds and definitions must be calibrated to the local disease and reporting system; outputs are not public-health decisions.
