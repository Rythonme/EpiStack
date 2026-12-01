# =============================================================
# EpiStack · L5 epiReport 独立演示
# 一条命令展示报告层全部能力：四类内联 SVG 图、CSS 主题、
# 单文件报告装配、各层汇编、无 JS 交互看板与分享前脱敏。
# 全部数据来自 report_example()，确定性生成、无随机数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_report.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
report_mode <- epi_bootstrap_report(file.path(root, "epi-report"))

t_start <- Sys.time()
out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_report.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

ex <- report_example()

# ---- 1. 四类内联 SVG 图 ----
svg_ts    <- svg_line(paste0("第", ex$band$period, "期"), ex$band$upper - 16,
                      upper = ex$band$upper, caption = "第1期")
svg_rank  <- svg_bar(ex$grid$region, ex$grid$value, top = 8L)
svg_heat  <- svg_grid(ex$grid$region, ex$grid$row, ex$grid$col, ex$grid$value,
                      fmt = "%.2f / 万人", caption = "4×2 格网 · 颜色越深数值越高")
svg_curve <- svg_lorenz(ex$lorenz$cum_pop, ex$lorenz$cum_value)
stopifnot(all(vapply(list(svg_ts, svg_rank, svg_heat, svg_curve),
                     function(s) grepl("<svg", s, fixed = TRUE), logical(1))))

# ---- 2. KPI + 阶段卡 + 表格原语（汇编时使用） ----

# ---- 3. 汇编 + 一站式页面 ----
b <- report_bundle("epiReport 能力演示报告", kpis = list(
       rec = list(value = nrow(ex$counts), label = "模拟记录", tone = "g"),
       peak = list(value = max(ex$counts$count), label = "单期峰值", tone = "o")),
     stages = list(list(name = "L0", detail = "epiCore 契约；数据就绪"),
                   list(name = "L5", detail = "epiReport 装配；四类图齐全")),
     sections = list(
       trend = list(title = "L2 演示 · 时序与基线带", html = svg_ts,
                    note = "蓝色为演示计数，浅蓝带为演示基线带上界。"),
       rank  = list(title = "L3 演示 · 地区排名与格网",
                    html = paste0('<div class="two"><div>', svg_rank,
                                  '</div><div>', svg_heat, '</div></div>')),
       ineq  = list(title = "L4 演示 · 集中曲线", html = svg_curve,
                    note = "虚线为完全平等线；实线在上方表示负担偏向低 SES 一侧。")),
     privacy = "本报告全部为确定性合成数据（report_example 生成），不含任何真实观测记录，不可直接作为公共卫生决策依据。")
p_bundle <- report_bundle_page(b, file.path(out_dir, "能力演示报告.html"))

# ---- 4. 无 JS 交互看板 ----
items <- data.frame(
  name = c("L0 epiCore", "L1 epiIngest", "L2 epiAlert", "L3 epiSpace",
           "L3.5 epiRobust", "L4 epiIneq", "L5 epiReport", "L6 epiFlow"),
  status = c("done", "done", "done", "done", "done", "done", "done", "backlog"),
  detail = c("契约层已发布", "接入与质控已发布", "基线与预警已发布",
             "Moran / LISA 已发布", "空间稳健性体检已发布", "健康不平等已发布",
             "图表与报告装配（本层）", "编排层计划中"),
  stringsAsFactors = FALSE)
p_dash <- report_dashboard(items, title = "EpiStack 各层状态看板（epiReport 生成）",
                           file.path(out_dir, "看板.html"))

# ---- 5. 分享前脱敏 ----
qc_demo <- data.frame(
  检查项 = c("重复行", "缺失值"),
  处理 = c("剔除张三分诊记录 1 行", "剔除朝阳区缺失行 1 行"),
  stringsAsFactors = FALSE)
qc_masked <- report_redact(qc_demo, c("张三", "朝阳"))
stopifnot(!grepl("张三|朝阳", paste(unlist(qc_masked), collapse = " ")))

p_tab <- report_page("脱敏演示 · 质控记录",
                     subtitle = "report_redact() 在报告出口统一掩码，处理列保留可读性",
                     cards = report_card("脱敏后的质控记录",
                             paste0('<table>', report_table(qc_masked), '</table>'),
                             "原文含人名与地区名，输出已被掩码替换。"),
                     file = file.path(out_dir, "脱敏演示.html"), theme = "compact")

cat(sprintf("[L5 epi-report] 四类 SVG 断言通过；脱敏断言通过；%s 模式\n", report_mode))
cat("产物：\n")
for (p in c(p_bundle, p_dash, p_tab)) cat(sprintf("  %s（%d 字节）\n", basename(p), file.info(p)$size))
cat(sprintf("总耗时 %.2f 秒\n", as.numeric(difftime(Sys.time(), t_start, units = "secs"))))
