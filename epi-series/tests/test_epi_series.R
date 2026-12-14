# =============================================================
# epiSeries 自测脚本（不依赖 testthat）
#   ok(条件, 标签)：PASS / FAIL 计数，末尾汇总
# =============================================================
ok_pass <- 0L; ok_fail <- 0L; ok_msgs <- character(0)
ok <- function(label, cond) {
  if (isTRUE(cond)) {
    ok_pass <<- ok_pass + 1L; cat("PASS ", label, "\n")
  } else {
    ok_fail <<- ok_fail + 1L; ok_msgs <<- c(ok_msgs, label)
    cat("FAIL ", label, "\n")
  }
  invisible(NULL)
}

a <- commandArgs(trailingOnly = FALSE)
f <- sub("^--file=", "", a[grep("^--file=", a)])
here <- if (length(f)) dirname(normalizePath(f[1L])) else getwd()
pkg_dir <- normalizePath(file.path(here, ".."))

if (requireNamespace("epiSeries", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiSeries))
} else {
  for (ff in list.files(file.path(pkg_dir, "R"), pattern = "\\.R$",
                        full.names = TRUE))
    source(ff, encoding = "UTF-8")
}
options(encoding = "UTF-8")

cat("\n== series_example（注入末期上抬）==\n")
ex <- series_example()
ok("example 返回契约列",
   all(c("date", "region", "count", "population", "disease", "t")
       %in% names(ex$data)))
ok("面板 12 地区 × 48 期",
   length(unique(ex$data$region)) == 12L && length(unique(ex$data$t)) == 48L)
ok("forecast 结果类", inherits(ex$result, "epi_series_forecast"))
ok("backtest 结果类", inherits(ex$backtest, "epi_series_backtest"))

cat("\n== 前瞻预测还原注入 ==\n")
fc <- ex$result$forecast
obs <- tapply(ex$data$count[ex$data$t > ex$fit_periods], 
              ex$data$t[ex$data$t > ex$fit_periods], sum)
ok("预测期数 = 3", nrow(fc) == 3L)
ok("点预测为正且递增（延续上升趋势）",
   all(fc$mean > 0) && all(diff(fc$mean) > 0))
ok("区间有序（lo80 <= lo <= mean <= hi <= hi80 不必成立，但 lo < hi）",
   all(fc$lo < fc$hi) && all(fc$lo80 < fc$hi80))
ok("95% 区间包含 80% 区间",
   all(fc$lo <= fc$lo80) && all(fc$hi >= fc$hi80))
ok("注入后 3 期全部越过 95% 上界（2 倍上抬被前瞻识别）",
   sum(obs > fc$hi) == 3L)
ok("theta 有限（过散度被估计）", is.finite(ex$result$theta))
ok("theta > 10（锯齿噪声进入方差而非均值）", ex$result$theta > 10)
ok("series 历史行数 = 45", nrow(ex$result$series) == 45L)
ok("settings 记录 horizon", ex$result$settings$horizon == 3L)
ok("系数表含趋势项", any(grepl("trend", ex$result$coefs$term)))
ok("趋势 RR > 1（温和上升被还原）", ex$result$coefs$rr[2] > 1)

cat("\n== 零假设：无注入时区间覆盖 ==\n")
ex0 <- series_example(inject = FALSE, fit_periods = 45L)  # 前 45 期拟合，前瞻 46–48
agg0 <- tapply(ex0$data$count, ex0$data$t, sum)
ok("零假设 3 期预测全部覆盖（不误报）",
   sum(agg0[46:48] > ex0$result$forecast$hi) == 0L)
ok("零假设点预测接近观测（相对误差 < 3%）",
   all(abs(ex0$result$forecast$mean - agg0[46:48]) /
         agg0[46:48] < 0.03))

cat("\n== 滚动原点回测 ==\n")
bt <- ex0$backtest
m <- bt$metrics
ok("回测原点数 = 6", m$n_origins == 6L)
ok("回测 results 行数 = 6", nrow(bt$results) == 6L)
ok("95% 覆盖率 >= 5/6", m$coverage95 >= 5 / 6)
ok("80% 覆盖率 >= 3/6", m$coverage80 >= 3 / 6)
ok("MAPE < 2%", m$mape < 2)
ok("指标齐全", all(c("mae", "rmse", "mape", "coverage80",
                     "coverage95", "bias") %in% names(m)))
ok("逐原点含观测与预测",
   all(c("origin", "tlabel", "actual", "forecast") %in%
         names(bt$results)))

cat("\n== 多步预测与月度标签续推 ==\n")
exm <- series_example(inject = FALSE, fit_periods = 36L)
ok("12 期前瞻行数 = 12", nrow(exm$result$forecast) == 12L)
ok("指数标签正确续推（37 → 48）",
   exm$result$forecast$tlabel[1L] == "37" &&
     exm$result$forecast$tlabel[12L] == "48")
# 月度标签续推：走 date 列（自动按月聚合）
exd <- series_forecast(ex$data[, setdiff(names(ex$data), "t")],
                       horizon = 12L)
ok("月度标签正确续推（2027-01）",
   exd$forecast$tlabel[1L] == "2027-01")
ok("月度标签跨年连续（2027-12）",
   exd$forecast$tlabel[12L] == "2027-12")
ok("区间有效（上界 > 点预测 > 下界，全为正）",
   all(exm$result$forecast$hi > exm$result$forecast$mean) &&
     all(exm$result$forecast$lo < exm$result$forecast$mean) &&
     all(exm$result$forecast$lo > 0))

cat("\n== 输入校验 ==\n")
ok("horizon 非法报错", inherits(
  try(series_forecast(ex$data, horizon = 0L, time = "t"), silent = TRUE),
  "try-error"))
ok("未知时间列报错", inherits(
  try(series_forecast(ex$data, time = "nope"), silent = TRUE), "try-error"))
ok("缺失 population 报错", inherits(
  try(series_forecast(ex$data[, setdiff(names(ex$data), "population")],
                      time = "t"), silent = TRUE), "try-error"))
ok("契约 list 形态跑通", inherits(
  series_forecast(list(data = ex$data), horizon = 2L, time = "t"),
  "epi_series_forecast"))
ok("n_test 过小报错", inherits(
  try(series_backtest(ex0$data, n_test = 1L, time = "t"), silent = TRUE),
  "try-error"))
ok("date 列按月聚合跑通", inherits(
  series_forecast(ex$data[, setdiff(names(ex$data), "t")], horizon = 2L),
  "epi_series_forecast"))

cat("\n== print 与 methods ==\n")
out <- capture.output(print(ex$result))
ok("forecast print 含点预测列", any(grepl("点预测", out)))
out2 <- capture.output(print(bt))
ok("backtest print 含覆盖率", any(grepl("覆盖率", out2)))
mth <- series_methods()
ok("methods 表 3 行", nrow(mth) == 3L)

cat(sprintf("\n%d PASS / %d FAIL\n", ok_pass, ok_fail))
if (ok_fail > 0L) {
  cat("失败项：\n"); for (s in ok_msgs) cat(" -", s, "\n")
  quit(status = 1L)
}
