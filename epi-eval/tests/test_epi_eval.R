# =============================================================
# epiEval 自测脚本（不依赖 testthat）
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

if (requireNamespace("epiEval", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiEval))
} else {
  for (ff in list.files(file.path(pkg_dir, "R"), pattern = "\\.R$",
                        full.names = TRUE))
    source(ff, encoding = "UTF-8")
}
options(encoding = "UTF-8")

cat("\n== eval_example（注入干预）==\n")
ex <- eval_example()
ok("example 返回契约列",
   all(c("date", "region", "count", "population", "disease", "t")
       %in% names(ex$data)))
ok("面板 12 地区 × 48 期",
   length(unique(ex$data$region)) == 12L && length(unique(ex$data$t)) == 48L)
ok("ITS 结果类", inherits(ex$result_its, "epi_eval_its"))
ok("DiD 结果类", inherits(ex$result_did, "epi_eval_did"))

cat("\n== ITS 还原注入效应 ==\n")
co <- ex$result_its$coefs
ok("ITS 系数表 3 行", nrow(co) == 3L)
ok("ITS 水平变化 RR ≈ 1.40（±8%）",
   abs(co$rr[2] - 1.40) < 0.08 * 1.40)
ok("ITS 水平变化显著（CI 不含 1）", co$rr_lo[2] > 1)
ok("ITS 斜率变化 RR ≈ 1.012（±30%）",
   abs(co$rr[3] - 1.012) < 0.30 * 1.012)
ok("ITS 干预前趋势温和（0.99–1.02）", co$rr[1] > 0.99 && co$rr[1] < 1.02)
ok("ITS 序列行数 = 48", nrow(ex$result_its$series) == 48L)
ok("ITS 拟合值非负且有限",
   all(is.finite(ex$result_its$series$fitted)) &&
     all(ex$result_its$series$fitted >= 0))
ok("ITS settings 记录干预期", ex$result_its$settings$t0 == 37L)

cat("\n== DiD 还原注入效应 ==\n")
ef <- ex$result_did$effect
ok("DiD 效应 RR 在 [1.3, 1.65]",
   ef$rr > 1.30 && ef$rr < 1.65)
ok("DiD 效应显著", ef$p_value < 0.05)
ok("DiD 平行趋势不拒绝", isTRUE(ex$result_did$pre_trend$parallel))
ok("DiD 平行趋势 p >= 0.05",
   !is.na(ex$result_did$pre_trend$p_value) &&
     ex$result_did$pre_trend$p_value >= 0.05)
ok("DiD 处理组地区记录正确",
   setequal(ex$result_did$treated_regions, ex$treated_regions))
ok("DiD 分组逐期率表行数 = 48", nrow(ex$result_did$group_period) == 48L)
ok("DiD 干预后处理组率高于对照",
   tail(ex$result_did$group_period, 1L)$rate_treated >
     tail(ex$result_did$group_period, 1L)$rate_control)

cat("\n== 零假设：无干预时不显著 ==\n")
ex0 <- eval_example(inject = FALSE)
ok("零假设 ITS 水平变化不显著",
   ex0$result_its$coefs$p_value[2] >= 0.05)
ok("零假设 ITS 水平 RR 温和（0.95–1.05）",
   ex0$result_its$coefs$rr[2] > 0.95 &&
     ex0$result_its$coefs$rr[2] < 1.05)
ok("零假设 DiD 效应不显著",
   ex0$result_did$effect$p_value >= 0.05)
ok("零假设 DiD RR 温和（0.95–1.05）",
   ex0$result_did$effect$rr > 0.95 &&
     ex0$result_did$effect$rr < 1.05)

cat("\n== 输入形态与校验 ==\n")
ok("契约 list 形态跑通（DiD）", inherits(
  eval_did(list(data = ex$data), treated = ex$treated_regions,
           intervention_time = 37L, time = "t"), "epi_eval_did"))
ok("0/1 列名指定处理组跑通", {
  d2 <- ex$data; d2$.grp <- as.integer(d2$region %in% ex$treated_regions)
  r2 <- eval_did(d2, treated = ".grp", intervention_time = 37L, time = "t")
  inherits(r2, "epi_eval_did") && abs(r2$effect$rr - ef$rr) < 0.01
})
ok("未干预时点不在时间列报错", inherits(
  try(eval_its(ex$data, intervention = 999L, time = "t"), silent = TRUE),
  "try-error"))
ok("干预前观测不足报错", inherits(
  try(eval_its(ex$data, intervention = 4L, time = "t"), silent = TRUE),
  "try-error"))
ok("未知处理组地区报错", inherits(
  try(eval_did(ex$data, treated = "NOPE", intervention_time = 37L,
               time = "t"), silent = TRUE), "try-error"))
ok("计数缺失报错", {
  db <- ex$data; db$count[1L] <- NA
  inherits(try(eval_its(db, intervention = 37L, time = "t"), silent = TRUE),
           "try-error")
})
ok("date 列按月聚合跑通", inherits(
  eval_its(ex$data[, setdiff(names(ex$data), "t")], intervention = "2026-01"),
  "epi_eval_its"))

cat("\n== print 与 methods ==\n")
out <- capture.output(print(ex$result_its))
ok("ITS print 含水平变化", any(grepl("水平变化", out)))
out2 <- capture.output(print(ex$result_did))
ok("DiD print 含平行趋势提示", any(grepl("平行趋势", out2)))
m <- eval_methods()
ok("methods 表 3 行", nrow(m) == 3L)

cat(sprintf("\n%d PASS / %d FAIL\n", ok_pass, ok_fail))
if (ok_fail > 0L) {
  cat("失败项：\n"); for (s in ok_msgs) cat(" -", s, "\n")
  quit(status = 1L)
}
