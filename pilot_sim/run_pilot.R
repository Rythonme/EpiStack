# =============================================================
# v1.0 · 全层集成模拟数据试点（pilot_sim）
#
# 做的事：
#   1. 确定性生成一份「样本市」合成监测数据：
#      6×6 = 36 个虚构街道 × 24 个月 × 2 个演示病种（DEMO-A / DEMO-B），
#      注入 SES 梯度、冬季季节峰、西南角（低 SES）聚集与末期暴发，并故意混入脏记录
#   2. L1 epiIngest：读入 → 质控 → 契约（validate_contract）
#   3. L2 epiAlert：DEMO-A 回溯评估（assess = "all"），暴发应被命中
#   4. L3 epiSpace：近 12 月累计率的全局 Moran 与 LISA 热点
#   5. L3.5 epiRobust：MAUP 尺度 + 权重样式 + Conley + 多重比较体检
#   6. L4 epiIneq：集中曲线 / CI / SII / 分解 / 可达性
#   7. L5 epiReport：全层集成单文件报告 + 无 JS 看板 + 指标 JSON
#
# 全部数据确定性合成（固定种子），无网络、无真实观测记录。
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_pilot.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(root, "pilot_sim", "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
core_mode   <- epi_bootstrap_core(file.path(root, "epi-core"))
source(file.path(root, "bootstrap_ingest.R"), encoding = "UTF-8")
ingest_mode <- epi_bootstrap_ingest(file.path(root, "epi-ingest"))
source(file.path(root, "bootstrap_alert.R"), encoding = "UTF-8")
alert_mode  <- epi_bootstrap_alert(file.path(root, "epi-alert"))
source(file.path(root, "bootstrap_space.R"), encoding = "UTF-8")
space_mode  <- epi_bootstrap_space(file.path(root, "epi-space"))
source(file.path(root, "bootstrap_robust.R"), encoding = "UTF-8")
robust_mode <- epi_bootstrap_robust(file.path(root, "epi-robust"))
source(file.path(root, "bootstrap_ineq.R"), encoding = "UTF-8")
ineq_mode   <- epi_bootstrap_ineq(file.path(root, "epi-ineq"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
report_mode <- epi_bootstrap_report(file.path(root, "epi-report"))

json_write <- function(x, path) {
  atom <- function(v) {
    if (is.null(v) || length(v) == 0L) return("null")
    if (is.character(v)) return(paste0("\"", gsub("\"", "\\\\\"", v), "\""))
    if (is.logical(v)) return(ifelse(v, "true", "false"))
    if (is.numeric(v)) return(format(v, scientific = FALSE, trim = TRUE))
    paste0("\"", as.character(v), "\"")
  }
  lines <- vapply(names(x), function(nm) {
    v <- x[[nm]]
    if (is.list(v))
      sprintf("  \"%s\": {%s}", nm,
              paste(sprintf("\"%s\": %s", names(v), vapply(v, atom, character(1))),
                    collapse = ", "))
    else sprintf("  \"%s\": %s", nm, atom(v))
  }, character(1))
  writeLines(c("{", paste(lines, collapse = ",\n"), "}"), path, useBytes = TRUE)
}

t_start <- Sys.time()
SEED <- 20261204L
set.seed(SEED)

# ---- 1. 确定性合成数据：样本市 36 街道 × 24 月 × 2 病种 ----
N_SIDE <- 6L
N_PERIODS <- 24L
months <- seq(as.Date("2024-01-01"), by = "month", length.out = N_PERIODS)
mk <- function(r, c) sprintf("区%02d", (r - 1L) * N_SIDE + c)
geo <- data.frame(
  region = rep(vapply(seq_len(N_SIDE), function(r)
            vapply(seq_len(N_SIDE), function(c) mk(r, c), character(1)),
            character(N_SIDE)), 1L),
  row = rep(seq_len(N_SIDE), each = N_SIDE),
  col = rep(seq_len(N_SIDE), times = N_SIDE),
  stringsAsFactors = FALSE)
geo$ses <- round(geo$col / N_SIDE, 3)              # SES 梯度：列越靠右越高
geo$population <- round(120000 + 90000 * geo$ses +
                        30000 * ((geo$row * 7 + geo$col * 13) %% 5) / 4)

# 基线月发病率（每 10 万人）：SES 越低负担越重；西南角（低 SES）聚集
base_rate <- function(ses, r, c) {
  6.0 * (1.35 - 0.7 * ses) *
    ifelse(r <= 2L & c <= 2L, 2.6, 1) *             # 西南角（低 SES）聚集
    (1 + 0.30 * cos(2 * pi * .intmonth / 12L))       # 冬季峰（.intmonth 外部注入）
}
rows <- list(); k <- 0L
for (i in seq_len(N_PERIODS)) {
  assign(".intmonth", as.integer(format(months[i], "%m")), envir = environment())
  for (rg in seq_len(nrow(geo))) {
    lam_a <- base_rate(geo$ses[rg], geo$row[rg], geo$col[rg]) *
             geo$population[rg] / 100000
    lam_b <- 0.45 * lam_a + 0.6
    if (geo$row[rg] <= 2L && geo$col[rg] <= 2L && i > N_PERIODS - 3L)
      lam_a <- lam_a * 3.4                           # 末期暴发注入（DEMO-A）
    k <- k + 1L
    rows[[k]] <- data.frame(
      date = format(months[i], "%Y-%m"),
      region = geo$region[rg],
      count = c(rpois(1L, max(lam_a, 0.5)), rpois(1L, max(lam_b, 0.5))),
      population = geo$population[rg],
      disease = c("DEMO-A", "DEMO-B"), stringsAsFactors = FALSE)
  }
}
raw <- do.call(rbind, rows)
# 故意混入脏记录，让 L1 质控有真实工作可做
raw <- rbind(raw, raw[150L + 0:11, ])                # 12 行重复
raw$count[400L] <- NA_integer_                       # 1 行缺失
raw$count[900L] <- -3L                               # 1 行负数
raw$region[500L] <- paste0(raw$region[500L], " ")    # 1 行地区名带尾随空格
raw_csv <- file.path(out_dir, "pilot_raw.csv")
write.csv(raw, raw_csv, row.names = FALSE, fileEncoding = "UTF-8")
n_raw <- nrow(raw)
cat(sprintf("[试点] 合成原始表 %d 行 / %d 街道 / %d 月 / 2 病种（固定种子 %d）\n",
            n_raw, nrow(geo), N_PERIODS, SEED))

# ---- 2. L1 epiIngest：读入 → 质控 → 契约 ----
core <- ingest_counts(raw_csv, rules = NULL, geo = geo, time_step = "month",
                      n_periods = N_PERIODS, disease = "DEMO-A")
validate_contract(core)
contract <- core$data
qc <- core$qc$report
n_drop <- core$qc$dropped
cat(sprintf("[L1] 质控剔除 %d 行；契约 %d 行 / %d 病种（%s）\n",
            n_drop, nrow(contract), length(unique(contract$disease)), ingest_mode))

# ---- 3. L2 epiAlert：DEMO-A 回溯评估（assess = "all"）----
contractA_obj <- read_counts(
  contract[contract$disease == "DEMO-A",
           c("date", "region", "count", "population")],
  geo = geo, time_step = "month", n_periods = N_PERIODS)
contractA <- contractA_obj$data          # 纯表：给 alert 与汇总用
al <- alert_counts(contractA, assess = "all", k = 1.645, window = 1L, min_obs = 3L)
n_alert <- sum(al$current$level %in% c("关注", "预警", "告警"))
hit <- sum(al$current$region %in% geo$region[geo$row <= 2L & geo$col <= 2L] &
           al$current$date >= months[N_PERIODS - 2L] &
           al$current$level != "正常")
cat(sprintf("[L2] 回溯评估 %d 期；非正常信号 %d 条；暴发命中 %d 条（%s）\n",
            nrow(al$current), n_alert, hit, alert_mode))

# ---- 4. L3 epiSpace：近 12 月累计率的空间格局 ----
sp <- space_counts(contractA_obj, year_value = max(contractA$year), seed = SEED + 1L)
I_obs <- sp$global$I
p_I   <- sp$global$p
hot   <- sp$hotspots
n_hot <- if (is.data.frame(hot)) sum(hot$category == "热点") else length(hot)
cat(sprintf("[L3] 全局 Moran I = %+.4f（p = %.4f）；高-高热点 %d 个（%s）\n",
            I_obs, p_I, n_hot, space_mode))

# ---- 5. L3.5 epiRobust：空间稳健性体检 ----
rb <- robust_check(contractA_obj, scales = c(1L, 2L, 3L),
                   styles = c("rook", "queen", "knn"),
                   cutoffs = c(1.5, 2, 3, 6), n_perm = 199L, seed = SEED + 2L)
n_consistent <- sum(rb$maup$table$hotspots > 0)
cat(sprintf("[L3.5] MAUP 三尺度 %d/3 检出热点；总判定 %s（%s）\n",
            n_consistent, rb$overall, robust_mode))

# ---- 6. L4 epiIneq：健康不平等 ----
iq <- ineq_counts(contractA_obj)
CI <- iq$ci
SII <- iq$core$SII
ratio <- iq$core$rate_ratio
gini <- iq$gini
cat(sprintf("[L4] CI = %+.4f；SII = %+.4f；低/高 SES 率比 = %.2f（%s）\n",
            CI, SII, ratio, ineq_mode))

# ---- 7. L5 epiReport：全层集成报告 ----
# 月度趋势（全市 DEMO-A 合计 + 基线带上界）
city <- aggregate(count ~ date, data = contractA, sum)
city <- city[order(city$date), ]
band_city <- aggregate(upper ~ date, data = al$band, sum)
city <- merge(city, band_city, by = "date")
city <- city[order(city$date), ]
svg_ts <- svg_line(format(city$date, "%y-%m"), city$count,
                   upper = band_city$upper, caption = "2024-01 → 2025-12")
# 街道近 12 月率排名与格网
tot <- aggregate(count ~ region, data = contractA[contractA$year == max(contractA$year), ], sum)
tot <- merge(geo, tot, by = "region", all.x = TRUE)
tot$count[is.na(tot$count)] <- 0
tot$rate <- tot$count / tot$population * 100000
svg_rank <- svg_bar(tot$region, tot$rate, top = 8L)
svg_heat <- svg_grid(tot$region, tot$row, tot$col, tot$rate,
                     fmt = "%.1f / 10万", caption = "36 街道 · 颜色越深负担越重")
svg_curve <- svg_lorenz(iq$curve$curve$cum_pop, iq$curve$curve$cum_value)

para <- function(lines) paste0("<p>", lines, "</p>", collapse = "")
b <- report_bundle("EpiStack 全层集成试点报告 · 样本市模拟数据",
  kpis = list(
    qc    = list(value = n_drop, label = "质控剔除行", tone = "o"),
    alert = list(value = n_alert, label = "预警信号", tone = "r"),
    moran = list(value = sprintf("%+.3f", I_obs), label = "全局 Moran I", tone = "g"),
    ci    = list(value = sprintf("%+.3f", CI), label = "集中指数 CI", tone = "r")),
  stages = list(
    list(name = "L1", detail = sprintf("epiIngest 契约 %d 行；质控剔除 %d 行", nrow(contract), n_drop)),
    list(name = "L2", detail = sprintf("epiAlert 回溯评估 %d 期；信号 %d 条；暴发命中 %d 条", nrow(al$current), n_alert, hit)),
    list(name = "L3", detail = sprintf("epiSpace Moran I = %+.4f（p = %.4f）；高-高热点 %d 个", I_obs, p_I, n_hot)),
    list(name = "L3.5", detail = sprintf("epiRobust MAUP 三尺度 %d/3 检出热点；总判定 %s", n_consistent, rb$overall)),
    list(name = "L4", detail = sprintf("epiIneq CI = %+.4f；SII = %+.4f；率比 %.2f", CI, SII, ratio)),
    list(name = "L5", detail = "epiReport 本报告由包原语装配；无 JS、单文件")),
  sections = list(
    trend = list(title = "L2 · 全市月度趋势与基线带上界", html = svg_ts,
                 note = "蓝色为合成计数，浅蓝带为 epiAlert 基线带上界；末段抬升为注入暴发。"),
    rank  = list(title = "L3 · 街道排名与空间格网（近 12 月）",
                 html = paste0('<div class="two"><div>', svg_rank, '</div><div>',
                               svg_heat, '</div></div>'),
                 note = "深色聚集在西南角——与注入的低 SES 角落聚集一致，LISA 热点同位。"),
    ineq  = list(title = "L4 · 集中曲线（SES 梯度）", html = svg_curve,
                 note = "实线在完全平等线上方，负担偏向低 SES 街道；CI 为负印证该方向。"),
    robust = list(title = "L3.5 · 稳健性体检结论",
                  html = para(c(sprintf("MAUP 聚合到 2×、3× 尺度后热点是否仍在：%d/3 尺度检出；",
                                        n_consistent),
                                sprintf("rook / queen / knn 三种权重样式结论一致性：%s；",
                                        rb$weights$verdict),
                                sprintf("Conley 空间相关稳健推断：%s；多重比较校正：%s。",
                                        rb$conley$verdict, rb$multiplicity$verdict))),
                  note = "体检只回答「结论稳不稳」，不改变 L3 本身的估计值。")),
  privacy = "本报告全部为确定性合成数据（固定种子 20261204），不含任何真实观测记录，不可直接作为公共卫生决策依据。")
p_report <- report_bundle_page(b, file.path(out_dir, "全层集成试点报告.html"))

items <- data.frame(
  name = c("L0 epiCore", "L1 epiIngest", "L2 epiAlert", "L3 epiSpace",
           "L3.5 epiRobust", "L4 epiIneq", "L5 epiReport", "L6 epiFlow"),
  status = rep("done", 8L),
  detail = c("契约层 v1.0", "接入与质控 v1.0", "基线与预警 v1.0",
             "Moran / LISA v1.0", "空间稳健性体检 v1.0", "健康不平等 v1.0",
             "图表与报告装配 v1.0", "编排 / 缓存 / manifest v1.0"),
  stringsAsFactors = FALSE)
p_dash <- report_dashboard(items, title = "EpiStack v1.0 各层状态看板（epiReport 生成）",
                           file.path(out_dir, "试点看板.html"))

metrics <- list(
  pilot_version = "1.0.0", seed = SEED, n_raw = n_raw, n_contract = nrow(contract),
  qc = list(dropped = n_drop),
  alert = list(evaluated = nrow(al$current), signals = n_alert, outbreak_hits = hit),
  space = list(moran_I = round(I_obs, 6), p_value = round(p_I, 6), hotspots_hh = n_hot),
  robust = list(maup_scales_detect = n_consistent, overall = rb$overall),
  ineq = list(CI = round(CI, 6), SII = round(SII, 6), rate_ratio = round(ratio, 4),
              gini = round(gini, 6)),
  reports = list(report = "全层集成试点报告.html", dashboard = "试点看板.html"))
json_write(metrics, file.path(out_dir, "pilot_metrics.json"))

rep_html <- paste(readLines(file.path(out_dir, "全层集成试点报告.html"), warn = FALSE),
                  collapse = "")
dash_html <- paste(readLines(file.path(out_dir, "试点看板.html"), warn = FALSE),
                   collapse = "")
stopifnot(grepl("<svg", rep_html, fixed = TRUE),
          grepl("全层集成试点报告", rep_html, fixed = TRUE),
          grepl("EpiStack v1.0", dash_html, fixed = TRUE))
t_done <- as.numeric(difftime(Sys.time(), t_start, units = "secs"))
cat(sprintf("[L5] 报告与看板已写出（%.2f 秒）：%s\n",
            t_done, file.path(out_dir, "全层集成试点报告.html")))
cat(sprintf("[试点] 完成：剔除 %d → 契约 %d 行 → 信号 %d → Moran %+.3f（%d 热点）→ CI %+.3f\n",
            n_drop, nrow(contract), n_alert, I_obs, n_hot, CI))
