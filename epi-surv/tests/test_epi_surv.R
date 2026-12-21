# =============================================================
# epiSurv 单元测试（base R，零第三方依赖）
# 运行：Rscript tests/test_epi_surv.R
# =============================================================
a <- commandArgs(trailingOnly = FALSE)
f <- sub("^--file=", "", a[grep("^--file=", a)])
here <- if (length(f)) dirname(normalizePath(f[1L])) else getwd()
pkg_dir <- normalizePath(file.path(here, ".."))
if (requireNamespace("epiSurv", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiSurv))
} else {
  for (ff in list.files(file.path(pkg_dir, "R"), pattern = "\\.R$", full.names = TRUE))
    source(ff, encoding = "UTF-8")
}

pass <- 0L
check <- function(label, expr) {
  ok <- isTRUE(tryCatch(expr, error = function(e) FALSE))
  cat(sprintf("  %s  %s\n", if (ok) "OK " else "FAIL", label))
  if (!ok) stop(sprintf("测试失败: %s", label), call. = FALSE)
  pass <<- pass + 1L
  invisible(TRUE)
}

cat("== 标准人口 ==\n")
w <- surv_stdpop()
check("返回 stdpop 类", inherits(w, "epi_surv_stdpop"))
check("Segi 每千人权重和 = 100", abs(sum(w$weight) - 100) < 1e-9)
check("18 个五岁组", nrow(w) == 18L)
check("proportion 口径和 = 1",
      abs(sum(surv_stdpop(scale = "proportion")$weight) - 1) < 1e-12)
check("自定义 weights 透传",
      nrow(surv_stdpop(weights = data.frame(age = c("0-14", "60+"),
                                            weight = c(2, 1)))) == 2L)
check("weights 缺列报错", inherits(tryCatch(
  surv_stdpop(weights = data.frame(a = 1, b = 2)), error = function(e) e), "error"))

cat("\n== 输入准备与校验 ==\n")
ex <- surv_example(verbose = FALSE)
check("example 返回年龄别长表", all(c("region", "age", "count", "population") %in% names(ex$data)))
check("年龄组 4 个", length(unique(ex$data$age)) == 4L)
check("地区 12 个", length(unique(ex$data$region)) == 12L)
check("注入区 D09-D12", identical(ex$truth$injected_regions,
                                  c("D09", "D10", "D11", "D12")))
# 报错路径全部走公开 API（R CMD check 下内部函数不可见）
bad <- ex$data; bad$count[1] <- -1
check("负计数报错", inherits(tryCatch(
  surv_standardize(bad, weights = ex$std_w), error = function(e) e), "error"))
bad2 <- ex$data; bad2$age[1] <- ""
check("空年龄标签报错", inherits(tryCatch(
  surv_standardize(bad2, weights = ex$std_w), error = function(e) e), "error"))
bad3 <- ex$data; bad3$population[1] <- NA
check("缺失人口报错", inherits(tryCatch(
  surv_standardize(bad3, weights = ex$std_w), error = function(e) e), "error"))
# 同键重复行自动聚合：追加一行 (D01, 首年龄组) 后病例数相应增加
dup <- rbind(ex$data, ex$data[1, ])
asr_dup <- surv_standardize(dup, weights = ex$std_w)
check("同键重复行自动聚合", asr_dup$table$cases[asr_dup$table$region == "D01"] ==
        ex$asr$table$cases[ex$asr$table$region == "D01"] + as.integer(ex$data$count[1]))

cat("\n== 直接法 ASR ==\n")
asr <- ex$asr
check("ASR 结果类", inherits(asr, "epi_surv_asr"))
check("12 行结果表", nrow(asr$table) == 12L)
check("方法标记 direct/custom", asr$meta$method == "direct" &&
        asr$meta$std == "custom")
check("每十万人口径", asr$meta$per == 1e5)
t <- asr$table
check("病例数为整数且与数据一致",
      all(t$cases == as.integer(tapply(ex$data$count, ex$data$region, sum))))
# 手工核对一个地区（D01）
d01 <- ex$data[ex$data$region == "D01", ]
w <- ex$std_w
asr_hand <- sum(w$weight[match(d01$age, w$age)] * d01$count / d01$population) * 1e5
check("D01 ASR 与手算一致", abs(t$asr[t$region == "D01"] - asr_hand) < 0.01)
check("ASR 区间包含点估计", all(t$lo < t$asr & t$asr < t$hi))

cat("\n== 还原验证：粗率悖论与注入识别 ==\n")
young_crude <- mean(t$crude[t$region %in% c("D01", "D02", "D03")])
old_crude <- mean(t$crude[t$region %in% c("D07", "D08")])
check("粗率悖论存在：老年区粗率显著更高（比值 > 1.4）",
      old_crude / young_crude > 1.4)
young_asr <- mean(t$asr[t$region %in% c("D01", "D02", "D03")])
old_asr <- mean(t$asr[t$region %in% c("D07", "D08")])
check("ASR 消除结构差：未注入区新旧结构 ASR 比值接近 1（< 1.15）",
      old_asr / young_asr < 1.15)
inj_ratio <- t$asr[t$region %in% c("D09", "D10", "D11", "D12")] / young_asr
check("注入 1.5× 被 ASR 还原（比值 1.35–1.65）",
      all(inj_ratio > 1.35 & inj_ratio < 1.65))

cat("\n== 间接法 SMR ==\n")
smr <- ex$smr
check("SMR 结果类", inherits(smr, "epi_surv_smr"))
check("参照为现场估计", grepl("现场估计", smr$meta$ref_source))
check("参照率 4 组且为正", nrow(smr$ref_rates) == 4L && all(smr$ref_rates$rate > 0))
s <- smr$table
check("注入区 SMR ≈ 1.5（1.35–1.65）",
      all(s$smr[s$region %in% c("D09", "D10", "D11", "D12")] > 1.35 &
            s$smr[s$region %in% c("D09", "D10", "D11", "D12")] < 1.65))
check("注入区全部标记高于参照",
      all(s$flag[s$region %in% c("D09", "D10", "D11", "D12")] == "高于参照"))
check("未注入区全部与参照相容",
      all(s$flag[!s$region %in% c("D09", "D10", "D11", "D12")] == "与参照相容"))
check("SMR = 观察 / 期望（D09 核对）",
      abs(s$smr[s$region == "D09"] -
            s$observed[s$region == "D09"] / s$expected[s$region == "D09"]) < 0.01)
check("精确区间包含 SMR",
      all(s$lo < s$smr & s$smr < s$hi, na.rm = TRUE))

ex0 <- surv_example(inject = FALSE, verbose = FALSE)
s0 <- ex0$smr$table
check("零假设：全部 SMR 区间覆盖 1", all(s0$lo < 1 & s0$hi > 1))
check("零假设：ASR 无地区高于参照",
      all(ex0$smr$table$flag == "与参照相容"))

cat("\n== 输入形态与防御 ==\n")
check("ref_rates 直接给定（age/rate）可用",
      inherits(tryCatch(
        surv_indirect(ex$data,
                      ref_rates = data.frame(age = unique(ex$data$age),
                                             rate = c(5e-5, 1.5e-4, 6e-4, 2e-3))),
        error = function(e) e), "epi_surv_smr"))
check("ref 与 ref_rates 均缺省报错", inherits(tryCatch(
  surv_indirect(ex$data), error = function(e) e), "error"))
check("ref_rates 缺年龄组报错", inherits(tryCatch(
  surv_indirect(ex$data, ref_rates = data.frame(age = "0-14", rate = 1e-4)),
  error = function(e) e), "error"))
check("未知年龄组在标准人口中报错", inherits(tryCatch(
  surv_standardize(ex$data, std = "segi1960"), error = function(e) e), "error"))
check("x 类型错误报错", inherits(tryCatch(
  surv_standardize(42), error = function(e) e), "error"))
check("契约对象可直接传入", inherits(surv_example(verbose = FALSE)$asr, "epi_surv_asr"))
check("方法表打印不报错", is.null(surv_methods()))

cat(sprintf("\nepiSurv 全部 %d 项测试通过\n", pass))
