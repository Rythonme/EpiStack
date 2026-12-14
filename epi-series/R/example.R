# =============================================================
# epiSeries / example.R — 自带合成示例与方法表
#
# 12 个地区 × 48 期，确定性基线（温和上升 + 年度季节波动 +
# 地区固定偏移 + 短周期小幅锯齿——后者让 NB 的过散度估计有用
# 武之地）；inject = TRUE 时在最后 3 期向全体地区注入 2 倍上抬：
# 只用前 45 期拟合、前瞻 3 期，观测应整体越过 95% 区间上界。
# 确定性算式，不改变调用方的随机数状态。
# =============================================================

#' 合成前瞻预测示例
#'
#' @param months 期数，默认 48
#' @param inject 是否在最后 3 期注入 2 倍上抬（FALSE 返回平滑的
#'   零假设数据，用于演示「无异常时预测区间全部覆盖」）
#' @param fit_periods 用于拟合的期数；NULL 时为全部期数减去注入
#'   期（inject = TRUE 时 45，否则全部）
#' @return list(data = 契约列结构的面板 data.frame，
#'   result = series_forecast() 结果（inject 时），
#'   backtest = 平滑数据的滚动原点回测结果）
#' @export
series_example <- function(months = 48L, inject = TRUE, fit_periods = NULL) {
  months <- as.integer(months)
  if (months < 12L) .epi_stop("months 至少为 12")
  surge_start <- months - 2L

  g <- expand.grid(t = seq_len(months), ri = seq_len(12L),
                   stringsAsFactors = FALSE)
  g$region <- sprintf("R%02d", g$ri)
  g$m <- ((g$t - 1L) %% 12L) + 1L
  # 地区固定偏移（不含 t，避免与外推窗口相关的系统漂移）
  jit <- ((g$ri * 7L) %% 11L) - 5L
  # 短周期小幅锯齿：模拟「模型没建的周内节律」，由 NB 过散度吸收
  saw <- ((g$t * 5L) %% 7L - 3L) / 3 * 0.012
  g$rate <- (9 + 0.012 * g$t) * (1 + 0.22 * sin(2 * pi * g$m / 12)) *
    (1 + saw) + jit / 40
  if (isTRUE(inject)) {
    hit <- g$t >= surge_start
    g$rate[hit] <- g$rate[hit] * 2
  }
  g$count <- as.integer(pmax(1L, round(g$rate * g$ri * 1200 + jit * 3)))
  g$population <- g$ri * 1200
  g$disease <- "DEMO"
  g$date <- as.Date(sprintf("%04d-%02d-01", 2023L + (g$t - 1L) %/% 12L,
                            g$m))
  panel <- g[, c("date", "region", "count", "population", "disease", "t")]
  panel <- panel[order(panel$region, panel$t), , drop = FALSE]
  rownames(panel) <- NULL

  fp <- if (is.null(fit_periods))
    if (isTRUE(inject)) months - 3L else months
  else as.integer(fit_periods)
  if (fp < 12L || fp > months) .epi_stop("fit_periods 须在 12 与 months 之间")

  train <- panel[panel$t <= fp, , drop = FALSE]
  h <- months - fp
  res <- series_forecast(train, horizon = max(1L, h), time = "t")
  bt <- series_backtest(panel[panel$t <= if (isTRUE(inject)) surge_start - 1L
                              else months, , drop = FALSE],
                        n_test = 6L, horizon = 1L, time = "t")

  list(data = panel, surge_start = surge_start, fit_periods = fp,
       result = res, backtest = bt)
}

#' 方法适用范围
#'
#' @return data.frame(method, scope, note)
#' @export
series_methods <- function() {
  data.frame(
    method = c("forecast", "backtest", "nb-dispersion"),
    scope = c("向前点预测与区间", "先回测再可信", "过散度体检"),
    note = c(
      "NB2 均值外推（趋势 + 调和季节项），区间取负二项分位数",
      "滚动原点重演：MAE / RMSE / MAPE 与 80%/95% 覆盖率",
      "theta 由轮廓似然估计；散度 <= 1 自动退化为泊松"),
    stringsAsFactors = FALSE)
}
