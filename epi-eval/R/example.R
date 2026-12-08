# =============================================================
# epiEval / example.R — 自带合成示例与方法表
#
# 12 个地区 × 48 期，确定性基线（温和上升 + 年度季节波动）；
# inject = TRUE 时向 R09–R12（处理组）在 37 期起注入
# 「水平 1.40 + 每期斜率 1.012」的抬升——同一份注入同时被
# ITS（处理组加总序列）与 DiD（全面板 + 对照组）还原。
# 确定性算式，不改变调用方的随机数状态。
# =============================================================

#' 合成政策评估示例
#'
#' @param months 期数，默认 48
#' @param inject 是否注入干预效应（FALSE 返回无干预数据，用于
#'   演示「没有效果时两项检验都不显著」）
#' @return list(data = 契约列结构的面板 data.frame，
#'   treated_regions / intervention_period，
#'   result_its = 处理组序列的 eval_its() 结果，
#'   result_did = 面板的 eval_did() 结果)
#' @export
eval_example <- function(months = 48L, inject = TRUE) {
  months <- as.integer(months)
  if (months < 12L) .epi_stop("months 至少为 12")
  t0 <- 37L
  treated <- sprintf("R%02d", 9:12)

  g <- expand.grid(t = seq_len(months), ri = seq_len(12L),
                   stringsAsFactors = FALSE)
  g$region <- sprintf("R%02d", g$ri)
  g$m <- ((g$t - 1L) %% 12L) + 1L
  # 确定性基线：温和上升 + 年度季节波动 + 每地区固定的小偏移
  jit <- ((g$ri * 7L) %% 11L) - 5L   # 地区固定偏移（不含 t，避免与干预点相关的锯齿）
  g$rate <- (9 + 0.012 * g$t) * (1 + 0.22 * sin(2 * pi * g$m / 12)) +
    jit / 40
  if (isTRUE(inject)) {
    hit <- g$t >= t0 & g$region %in% treated
    g$rate[hit] <- g$rate[hit] * (1.40 + 0.012 * (g$t[hit] - t0))
  }
  g$count <- as.integer(pmax(1L, round(g$rate * g$ri * 1200 + jit * 3)))
  g$population <- g$ri * 1200
  g$disease <- "DEMO"
  g$date <- as.Date(sprintf("%04d-%02d-01", 2023L + (g$t - 1L) %/% 12L,
                            g$m))
  panel <- g[, c("date", "region", "count", "population", "disease", "t")]
  panel <- panel[order(panel$region, panel$t), , drop = FALSE]
  rownames(panel) <- NULL

  its_data <- panel[panel$region %in% treated, , drop = FALSE]
  res_its <- eval_its(its_data, intervention = t0, time = "t",
                      seasonal = TRUE)
  res_did <- eval_did(panel, treated = treated, intervention_time = t0,
                      time = "t")

  list(data = panel, treated_regions = treated,
       intervention_period = t0,
       result_its = res_its, result_did = res_did)
}

#' 方法适用范围
#'
#' @return data.frame(method, scope, note)
#' @export
eval_methods <- function() {
  data.frame(
    method = c("its", "did", "pre-trend"),
    scope = c("单组前后对比", "处理组 × 对照组", "识别假设体检"),
    note = c(
      "分段准泊松 GLM：水平变化 + 斜率变化 + 可选调和季节项",
      "双向固定效应（地区 + 时期）：对照组吸收共同冲击",
      "只用干预前数据检验 treat:trend 交互；p >= 0.05 不拒绝平行"),
    stringsAsFactors = FALSE)
}
