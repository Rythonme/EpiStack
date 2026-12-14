# =============================================================
# EpiStack · L9 epiSeries 独立演示
# 一条命令展示负二项前瞻预测核心能力：NB2 拟合（趋势 + 调和季节
# 项）、预测区间取 NB 分位数、滚动原点回测。对注入数据验证「末期
# 上抬被前瞻识别」（观测越过 95% 上界），对零假设数据验证「区间
# 全部覆盖、不误报」。报告用 epiReport 装配成单文件 HTML。
# 全部数据确定性生成，无随机数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_series.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_series.R"), encoding = "UTF-8")
epi_bootstrap_series(file.path(root, "epi-series"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
epi_bootstrap_report(file.path(root, "epi-report"), verbose = FALSE)

out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_series.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. 注入末期上抬：前瞻 3 期应整体越过 95% 上界 ----
ex <- series_example()                    # 12 地区 × 48 期，末 3 期 ×2
fc <- ex$result$forecast
obs <- tapply(ex$data$count, ex$data$t, sum)[as.character(
  (ex$fit_periods + 1L):48L)]
exceed <- sum(obs > fc$hi)
theta <- ex$result$theta
fc_ok <- exceed == 3L && is.finite(theta)

# ---- 2. 零假设：无注入时区间应覆盖 ----
ex0 <- series_example(inject = FALSE, fit_periods = 45L)
agg0 <- tapply(ex0$data$count, ex0$data$t, sum)
fc0 <- ex0$result$forecast
null_exceed <- sum(agg0[46:48] > fc0$hi)
null_ok <- null_exceed == 0L &&
  all(abs(fc0$mean - agg0[46:48]) / agg0[46:48] < 0.03)

# ---- 3. 回测：先回测再可信 ----
bt <- ex0$backtest
m <- bt$metrics
bt_ok <- m$coverage95 >= 5 / 6 && m$mape < 2

cat(sprintf("前瞻 3 期（注入 ×2）：点预测 %s；观测 %s\n",
            paste(round(fc$mean), collapse = " / "),
            paste(obs, collapse = " / ")))
cat(sprintf("越过 95%% 上界：%d/3 ｜ NB theta = %.0f\n", exceed, theta))
cat(sprintf("零假设越界：%d/3 ｜ 回测：MAPE %.2f%%、95%% 覆盖 %d/6\n",
            null_exceed, m$mape, round(m$coverage95 * 6)))
ok_all <- fc_ok && null_ok && bt_ok

# ---- 4. 图表 ----
hist <- ex$result$series
hist_line <- svg_line(hist$tlabel, hist$observed,
                      caption = "全市逐期计数（前 45 期为拟合窗口）：末 3 期注入 2 倍上抬")
fc_line <- svg_line(c(hist$tlabel[(45 - 11L):45], fc$tlabel),
                    c(hist$observed[(45 - 11L):45], fc$mean),
                    upper = c(rep(NA, 12), fc$hi),
                    caption = "近 12 期观测 + 3 期前瞻点预测（虚线为 95% 区间上界）：注入期整体越界")
bt_line <- svg_line(bt$results$tlabel, bt$results$actual,
                    caption = paste0("回测逐原点：观测 vs 预测（95% 覆盖 ",
                                     round(m$coverage95 * 6), "/6、MAPE ",
                                     sprintf("%.2f%%", m$mape), "）"))

para <- function(lines) paste0("<p>", lines, "</p>", collapse = "")
fc_tbl <- fc[, c("tlabel", "mean", "lo80", "hi80", "lo", "hi")]
names(fc_tbl) <- c("期", "点预测", "80% 下界", "80% 上界",
                   "95% 下界", "95% 上界")
fc_tbl[, -1] <- round(fc_tbl[, -1])

cards <- c(
  report_card("为什么需要前瞻预测？",
              para(c("预警的基线带是「同期对照」（历史上这个月通常多少），",
                     "前瞻预测是「自身趋势外推」（照现在的走势接下来多少）。",
                     "两者超界可以互相印证：基线带告诉你「比往年同期高」，",
                     "外推告诉你「比自己的惯性高」。epiSeries 用负二项回归",
                     "建模趋势与季节，纯 base R，不依赖外部预测库。"))),
  report_card("注入事实与还原结果",
              para(c(paste0("向最后 3 期注入 2 倍上抬，只用前 45 期拟合、",
                            "前瞻 3 期：3 期观测全部越过 95% 区间上界（",
                            "点预测与观测差约 1 倍）。NB 离散参数 theta = ",
                            sprintf("%.0f", theta),
                            "——数据里的短周期小幅锯齿被吸进方差而非均值，",
                            "因此区间宽度诚实反映剩余不确定性。")))),
  report_card("零假设不误报",
              para(c(paste0("无注入数据同样流程前瞻 3 期：",
                            if (null_exceed == 0L)
                              "0 期越界，点预测相对误差均 < 3%。"
                            else paste0(null_exceed, " 期越界。"),
                            "「区间覆盖但异常被识别」是前瞻预测做信号检测",
                            "的最低门槛。")))),
  report_card("先回测再可信",
              para(c(paste0("滚动原点回测 6 个原点：MAPE ",
                            sprintf("%.2f%%", m$mape), "、95% 覆盖 ",
                            round(m$coverage95 * 6), "/6、80% 覆盖 ",
                            round(m$coverage80 * 6), "/6。点预测 MAPE 低",
                            "于 2% 时才有资格进入下一步决策。")))),
  report_card("与现有层的关系",
              para(c("上游：epiCore 契约（人口自动作 offset）；同层：epiAlert",
                     "基线带（同期对照）与 epiSeries（自身外推）互补印证，",
                     "epiEval 在干预后回答「效果多大」；下游：$forecast 与",
                     "$backtest$metrics 直接进 epiReport 卡片与站点。"))))

page <- report_page(
  title = "前瞻预测演示报告",
  subtitle = "12 地区 × 48 月合成序列 · NB2 前瞻 3 期 · 注入上抬被整体识别、零假设全部覆盖",
  kpis = list(
    "注入期越界" = list(value = paste0(exceed, "/3"), tone = "good"),
    "零假设越界" = list(value = paste0(null_exceed, "/3"),
                        tone = if (null_exceed == 0L) "good" else "bad"),
    "回测 MAPE" = list(value = sprintf("%.2f%%", m$mape), tone = "good"),
    "95% 回测覆盖" = list(value = paste0(round(m$coverage95 * 6), "/6"),
                          tone = "good")),
  cards = c(
    paste0('<section class="card"><h2>历史序列</h2>', hist_line, "</section>",
           '<section class="card"><h2>前瞻 3 期</h2>', fc_line, "</section>",
           '<section class="card"><h2>滚动回测</h2>', bt_line, "</section>"),
    cards,
    report_card("前瞻明细（95% + 80% 区间）",
                paste0("<table>", report_table(fc_tbl), "</table>"),
                "区间取负二项分布分位数与正态近似的包络。")),
  footer = paste0("epiSeries ", epiSeries:::.series_version(),
                  " · 生成于 ", format(Sys.time(), "%Y-%m-%d %H:%M")),
  privacy = "本页全部数据为确定性合成；真实监测数据不入库、不上传。",
  file = file.path(out_dir, "前瞻预测演示.html"))

page_txt <- paste(readLines(page, warn = FALSE), collapse = "")
stopifnot(ok_all, file.exists(page),
          nchar(page_txt) > 5000L,
          grepl("<svg", page_txt, fixed = TRUE),
          grepl("前瞻预测演示报告", page_txt, fixed = TRUE))
cat("验证通过：注入被前瞻识别、零假设覆盖、回测达标\n")
cat("报告：", page, "\n")
