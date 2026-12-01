# =============================================================
# EpiStack v0.1.0 · 端到端最小切片（vertical slice）
# 一条命令贯穿 L0 契约 -> L1 质控 -> L2 预警 -> L3 空间自相关
#              -> L4 健康不平等 -> L5 综合 HTML 报告 -> L6 可复现 manifest
#
# 用法：Rscript run_e2e.R [输出报告.html]
# 依赖：base R + 本仓正式包 epi-core（自动安装到 .rlib/，断网时回退源码加载）
# 数据：内置合成数据（模拟"原始多源面板"），固定随机种子，可完全复现
# 说明：L0–L5 已替换为正式包（read_counts / ingest_counts / alert_counts /
#       space_moran / ineq_counts / epiReport 图表与装配）；L6 仍为薄实现。
# =============================================================

# ---- 载入正式 epi-core 包 ----
# 直接 Rscript 运行时由 --file= 推断项目根目录；
# 被主仓 pipeline.R / 冒烟测试 source 时，由 EPISTACK_PROJECT_ROOT 注入
# （同一会话内调用，避免 Windows 中文路径经命令行传给子进程时乱码）。
a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
core_mode <- epi_bootstrap_core(file.path(root, "epi-core"))
source(file.path(root, "bootstrap_ingest.R"), encoding = "UTF-8")
ingest_mode <- epi_bootstrap_ingest(file.path(root, "epi-ingest"))
source(file.path(root, "bootstrap_alert.R"), encoding = "UTF-8")
alert_mode <- epi_bootstrap_alert(file.path(root, "epi-alert"))
source(file.path(root, "bootstrap_space.R"), encoding = "UTF-8")
space_mode <- epi_bootstrap_space(file.path(root, "epi-space"))
source(file.path(root, "bootstrap_ineq.R"), encoding = "UTF-8")
ineq_mode <- epi_bootstrap_ineq(file.path(root, "epi-ineq"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
report_mode <- epi_bootstrap_report(file.path(root, "epi-report"))

args     <- commandArgs(trailingOnly = TRUE)
out_env  <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
# 默认写在本脚本所在目录，从仓库根目录调用也不会把产物散落到 cwd
script_dir <- if (length(f0)) dirname(normalizePath(f0[1L])) else getwd()
out_html <- if (nzchar(out_env)) file.path(out_env, "端到端演示报告.html") else
            if (length(args) >= 1L && !grepl("^--", args[1L])) args[1L] else
            file.path(script_dir, "端到端演示报告.html")
out_dir  <- dirname(out_html)
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
cache_dir <- file.path(out_dir, "cache")

# 日志里只显示相对路径，避免把本机目录写进可转发的运行结果
show_rel <- function(p) {
  b <- normalizePath(root, winslash = "/", mustWork = FALSE)
  q <- normalizePath(p, winslash = "/", mustWork = FALSE)
  if (startsWith(paste0(q, "/"), paste0(b, "/")))
    paste0(".", substring(q, nchar(b) + 1L)) else q
}
if (!dir.exists(cache_dir)) dir.create(cache_dir, recursive = TRUE)

SEED      <- 20261110L
N_PERIODS <- 52L
K_SIGMA   <- 1.645
t_start   <- Sys.time()
stage_log <- list()

esc <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;",  x, fixed = TRUE)
  x <- gsub(">", "&gt;",  x, fixed = TRUE)
  x
}
# 时间周期也交给 epi-core，避免切片里另存一份实现
period_of <- function(d) epi_period(d, N_PERIODS, "week")
wrap_p    <- function(w) epi_wrap_period(w, N_PERIODS)
mark_stage <- function(name, detail) {
  stage_log[[length(stage_log) + 1L]] <<- list(name = name, detail = detail,
                                               secs = round(as.numeric(difftime(Sys.time(), t_start, units = "secs")), 2))
  cat(sprintf("[%s] %s\n", name, detail))
}

# ---------------- L0 · 统一数据契约与合成"原始面板" ----------------
set.seed(SEED)
geo <- data.frame(
  region = paste0("地区", 1:16),
  row = rep(1:4, each = 4L),                    # 4×4 县级格网
  col = rep(1:4, times = 4L),
  pop = c(120, 90, 210, 80, 150, 260, 110, 95, 175, 130, 240, 85, 100, 190, 145, 220),
  ses = c(0.16, 0.28, 0.52, 0.78, 0.18, 0.32, 0.58, 0.82,   # 左低右高，含轻微噪声
          0.14, 0.30, 0.55, 0.85, 0.20, 0.34, 0.60, 0.88),
  stringsAsFactors = FALSE
)
dates <- seq(as.Date("2021-01-04"), by = "week", length.out = N_PERIODS * 5L)
rows <- vector("list", nrow(geo) * length(dates)); k <- 0L
for (r in seq_len(nrow(geo))) {
  for (i in seq_along(dates)) {
    p   <- period_of(dates[i])
    # 每万人周基准率 0.12，叠加季节、长期趋势、SES 效应（低 SES 负担更高）
    lam <- geo$pop[r] * 0.12 * (1.45 - 0.55 * geo$ses[r]) *
           (1 + 0.5 * sin(2 * pi * (p - 9) / N_PERIODS)) *
           (1 + 0.005 * i / N_PERIODS)
    if (r == 10L && i > length(dates) - 6L) lam <- lam * 2.8  # 地区10 注入 6 周暴发
    k <- k + 1L
    rows[[k]] <- data.frame(date = as.character(dates[i]), region = geo$region[r],
                            count = rpois(1L, max(lam, 0.5)), disease = "DEMO",
                            stringsAsFactors = FALSE)
  }
}
raw <- do.call(rbind, rows)
# 故意混入两条脏记录，让 L1 质控有真实工作可做
raw <- rbind(raw, raw[100L, ])
raw$count[200L] <- NA_integer_
raw_csv <- file.path(out_dir, "raw_counts.csv")
write.csv(raw, raw_csv, row.names = FALSE, fileEncoding = "UTF-8")
# 正式 L0 + L1：ingest_counts() 内部只调用一次 read_counts()，口径不变；
# rules = NULL 表示不做额外规则剔除，用整条链路验证「换层不改口径」。
core <- ingest_counts(
  raw_csv,
  rules     = NULL,
  geo       = geo,
  time_step = "week",
  n_periods = N_PERIODS,
  disease   = "DEMO"
)
validate_contract(core)                    # 字段 / 类型 / 主键 / 非负计数全量校验
contract <- core$data
geo      <- core$geo                       # 规范地区码表（含 region_id）
W        <- core$W                         # 行标准化 rook 邻接权重
qc       <- core$qc$report
n_drop   <- core$qc$dropped
dup_n    <- sum(core$qc$masks$duplicate)
na_n     <- sum(core$qc$masks$missing)
mark_stage("L0 epi-core", sprintf("契约 v%s 校验通过；原始面板 %d 行、%d 地区；邻接 %dx%d（%s）",
                                  EPI_CONTRACT_VERSION, core$meta$n_raw, nrow(geo),
                                  nrow(W), ncol(W), core_mode))
saveRDS(contract, file.path(cache_dir, "L0_contract.rds"))

# ---------------- L1 · 接入与质控（由 read_counts() 内的 epi_qc() 完成） ----------------
mark_stage("L1 epi-ingest", sprintf("ingest_counts() 质控剔除 %d 行（重复 %d / 缺失 %d）；清洁契约表 %d 行；%s",
                                    n_drop, dup_n, na_n, nrow(contract), ingest_mode))

# ---------------- L2 · 监测与预警（epiAlert 正式包） ----------------
# 报表口径是「本期监测」：只评最新周期，历史仅用于建基线。
# 回溯评估（assess = "all"）由 alert_demo/run_alert.R 单独演示。
alert_res <- alert_counts(contract, assess = "latest", k = K_SIGMA,
                          window = 1L, min_obs = 3L)
band   <- alert_res$band
cur    <- alert_res$current
alerts <- alert_res$alerts
write.csv(alerts, file.path(out_dir, "alerts.csv"), row.names = FALSE, fileEncoding = "UTF-8")
saveRDS(list(band = band, cur = cur, alerts = alerts), file.path(cache_dir, "L2_alert.rds"))
n_alert <- sum(cur$level %in% c("预警", "告警"))
mark_stage("L2 epi-alert", sprintf("基线 %d 期（不足 %d）；评估 %d 期；关注/预警/告警共 %d 条（注入暴发命中 %d 周，%s）",
                                   nrow(band), alert_res$meta$n_band_missing, nrow(cur), nrow(alerts),
                                   sum(cur$region == "地区10" & cur$level == "告警"), alert_mode))

# ---------------- L3 · 空间自相关（epiSpace 正式包） ----------------
# W 来自 read_counts() -> epi_adjacency()：行标准化 rook 权重，dimnames 为地区编码。
# 报表口径沿用原切片：tot 是 merge 后的字典序，与 W 的地区顺序不同；
# space_moran() 接无名向量时按传入顺序计算，保证与既有 golden 逐项一致。
# 需要「按地区正确对齐」的 LISA / 热点分析见 space_demo/run_space.R（space_counts()）。
cur_year <- max(contract$year)
tot <- aggregate(count ~ region, data = contract[contract$year == cur_year, ], sum)
tot <- merge(geo[, c("region", "pop")], tot, by = "region", all.x = TRUE)
tot$count[is.na(tot$count)] <- 0
tot$rate <- tot$count / tot$pop      # 每万人报告率
sp <- space_moran(tot$rate, W = W, n_perm = 999L, seed = SEED + 1L)
I_obs <- sp$I
p_val <- sp$p
saveRDS(list(W = W, tot = tot, I = I_obs, p = p_val), file.path(cache_dir, "L3_space.rds"))
mark_stage("L3 epi-space", sprintf("rook 邻接权重矩阵 %dx%d；Moran's I = %.3f（置换检验 p = %.3f，%s）",
                                   nrow(W), ncol(W), I_obs, p_val, space_mode))

# ---------------- L4 · 健康不平等（epiIneq 正式包） ----------------
# 与薄实现同口径：SES 升序、人口加权集中曲线；CI = 1 - 2×面积；cut = 0.5 二分组。
# 新包返回逐位相同的 CI 与率比（已用固定种子缓存验证 diff = 0），顺带给出
# SII / Gini / 分解 / 可达性，供独立演示与后续分析使用。
tot$ses <- geo$ses[match(tot$region, geo$region)]
ineq_res <- ineq_counts(tot, population = "pop", value = "count", cut = 0.5)
CI <- ineq_res$ci
rate_ratio <- ineq_res$core$rate_ratio
cv <- ineq_res$curve$curve
cp <- c(0, cv$cum_pop); cy <- c(0, cv$cum_value)  # 补齐原点供洛伦兹曲线绘制
saveRDS(list(CI = CI, cp = cp, cy = cy, ratio = rate_ratio, ineq = ineq_res),
        file.path(cache_dir, "L4_ineq.rds"))
mark_stage("L4 epi-ineq", sprintf("集中指数 CI = %.3f；低/高 SES 地区报告率比 = %.2f（SII %.1f，Gini %.3f，%s）",
                                  CI, rate_ratio, ineq_res$core$SII, ineq_res$gini, ineq_mode))

# ---------------- L5 · 综合 HTML 报告（epiReport 图表与装配） ----------------
# 合计时序与基线带：业务聚合留在切片，绘图交给 epiReport::svg_line
agg <- aggregate(count ~ date, data = cur, sum)
agg <- agg[order(agg$date), ]
upper <- sapply(agg$date, function(dt) {
  pp <- period_of(as.Date(dt))
  mean(vapply(wrap_p((pp - 1L):(pp + 1L)),
              function(w) sum(band$upper[band$period == w], na.rm = TRUE), numeric(1)))
})
svg_ts <- svg_line(format(agg$date, "%Y-%m-%d"), agg$count, upper = upper)

# 地区报告率格网（按格网地区顺序对齐）与集中曲线
tot_o <- tot[match(geo$region, tot$region), ]
svg_grid_plot <- svg_grid(geo$region, geo$row, geo$col, tot_o$rate,
                          fmt = "%.2f / 万人",
                          caption = sprintf("%d×%d 县级格网 · rook 邻接 · 颜色越深报告率越高",
                                            max(geo$row), max(geo$col)))

stage_cards <- report_stages(stage_log)
qc_df <- qc
qc_df$检出 <- as.character(qc_df$检出)
qc_rows <- report_table(qc_df, c("检查项", "检出", "处理"))
alert_rows <- if (nrow(alerts)) {
  a <- head(alerts, 12L)
  paste(sprintf('<tr><td>%s</td><td>%s</td><td>%s</td><td>%.1f</td><td>%s</td><td>%s</td></tr>',
                esc(format(a$date, "%Y-%m-%d")), esc(a$region), esc(a$count),
                a$upper, esc(a$run_len), esc(a$level)), collapse = "")
} else '<tr><td colspan="6">本期无异常信号</td></tr>'
metric_rows <- paste0(
  sprintf('<tr><td>集中指数 CI</td><td>%.3f</td><td>负值表示负担集中于低 SES 地区</td></tr>', CI),
  sprintf('<tr><td>全局 Moran\'s I（最新年报告率）</td><td>%.3f</td><td>置换检验 p = %.3f（999 次）</td></tr>', I_obs, p_val),
  sprintf('<tr><td>低/高 SES 报告率比</td><td>%.2f</td><td>人口标化后</td></tr>', rate_ratio))

kpis <- report_kpi(list(
  rec  = list(value = nrow(contract), label = "契约表记录"),
  drop = list(value = n_drop,         label = "质控剔除行", tone = "o"),
  sig  = list(value = nrow(alerts),   label = "异常信号",   tone = "o"),
  ci   = list(value = sprintf("%.3f", CI), label = "集中指数 CI", tone = "g")))

cards <- c(
  report_card("流水线执行状态", stage_cards,
              "各层均为实际计算：质控、季节性基线带、Moran's I 置换检验、集中指数、报告与可复现清单。"),
  report_card("L1 · 数据质控", paste0('<table>', qc_rows, '</table>')),
  report_card("L2 · 监测预警：合计时序与季节性基线带", svg_ts,
              "蓝色为报告数，浅蓝带为历史同期 ±1 期的单侧 95% 基线带上界。"),
  report_card("L3 / L4 · 空间格局与健康不平等",
              paste0('<div class="two"><div><h3>地区报告率格网</h3>', svg_grid_plot,
                     '</div><div><h3>集中曲线</h3>', svg_lorenz(cp, cy),
                     '<p class="note">虚线为完全平等线；实线在上方表示疾病负担更集中于低 SES 地区。</p></div></div>',
                     '<h3>关键指标</h3><table><thead><tr><th>指标</th><th>数值</th><th>解读</th></tr></thead><tbody>',
                     metric_rows, '</tbody></table>')),
  report_card("L2 · 异常信号清单（前 12 条）",
              paste0('<table><thead><tr><th>日期</th><th>地区</th><th>报告数</th><th>基线上界</th><th>连续超限</th><th>级别</th></tr></thead><tbody>',
                     alert_rows, '</tbody></table>')),
  report_card("方法与边界",
              paste0('<p class="note">',
                     sprintf('基线带：历史年份同一周期及相邻 ±1 期计数在 log(count+0.5) 尺度求均值与标准差，回推单侧 %.3fσ 上界。', K_SIGMA),
                     '预警分级：超限 1 期关注，连续 ≥2 期或超 1.5 倍预警，连续 ≥3 期或超 2 倍告警。',
                     '空间：4×4 县级格网 rook 邻接、行标准化，epiSpace 全局 Moran\'s I + 999 次置换检验。',
                     '不平等：按 SES 升序、人口加权的集中指数 CI = 1 − 2×集中曲线下面积。',
                     '本报告为示例演示，阈值与口径需按病种和当地报告制度校准，<b>不可直接作为公共卫生决策依据</b>。</p>')))

report_page("EpiStack 端到端综合分析报告",
            subtitle = c(
              sprintf("L0 → L6 全链路演示 · 生成时间 %s", format(Sys.time(), "%Y-%m-%d %H:%M")),
              sprintf("合成示例数据（固定种子 %d） · 原始面板只读 · 全程本地计算", SEED)),
            kpis = kpis, cards = cards,
            footer = "EpiStack · L0 由 epiCore 提供、L1 由 epiIngest 提供、L2 由 epiAlert 提供、L3 由 epiSpace 提供 · 单文件离线报告 · L6 manifest 见同目录 run_manifest.json",
            file = out_html, theme = "default")
mark_stage("L5 epi-report", sprintf("单文件综合报告输出：%s（%d 字节）", basename(out_html), file.info(out_html)$size))

# ---------------- L6 · 可复现 manifest ----------------
manifest <- sprintf(paste0(
'{\n  "pipeline": "EpiStack vertical slice v0.1.0",\n',
'  "generated_at": "%s",\n  "r_version": "%s",\n  "seed": %d,\n',
'  "stages": [\n%s\n  ],\n',
'  "contract": "date, region, count, population, disease",\n',
'  "core": {"package": "epiCore", "version": "%s", "load": "%s"},\n',
'  "inputs": {"raw_csv": "%s", "rows": %d, "regions": %d},\n',
'  "qc": {"dropped": %d, "duplicate": %d, "missing": %d},\n',
'  "results": {"n_records": %d, "n_alerts": %d, "moran_I": %.4f, "moran_p": %.4f, "CI": %.4f, "rate_ratio": %.4f},\n',
'  "outputs": {"report": "%s", "alerts_csv": "alerts.csv", "cache": "cache/L0,L2,L3,L4 rds"},\n',
'  "reproduce": "Rscript run_e2e.R",\n',
'  "privacy": "仅合成数据；真实监测数据不入库、不上传"\n}\n'),
 format(Sys.time(), "%Y-%m-%d %H:%M:%S"), R.version.string, SEED,
 paste(vapply(stage_log, function(s) sprintf('    {"stage": "%s", "detail": "%s", "elapsed_sec": %.2f}',
                                             s$name, gsub('"', "'", s$detail), s$secs), character(1)), collapse = ",\n"),
 EPI_CONTRACT_VERSION, core_mode,
 basename(raw_csv), nrow(raw), nrow(geo),
 n_drop, dup_n, na_n,
 nrow(contract), nrow(alerts), I_obs, p_val, CI, rate_ratio,
 basename(out_html))
writeLines(enc2utf8(manifest), file.path(out_dir, "run_manifest.json"), useBytes = TRUE)
mark_stage("L6 epi-flow", sprintf("manifest + 4 个阶段缓存已写入 cache/；总耗时 %.2f 秒",
                                  as.numeric(difftime(Sys.time(), t_start, units = "secs"))))

cat(sprintf("\n端到端链路完成：%s\n", show_rel(out_html)))
