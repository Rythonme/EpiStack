# =============================================================
# epiSeries / backtest.R — 滚动原点回测
#
# 前瞻预测先回测再可信：对序列最后 n_test 期逐个「只看过去」
# 拟合并向前预测 horizon 期，汇总 MAE / RMSE / MAPE 与
# 80% / 95% 区间覆盖率。
# =============================================================

#' 滚动原点回测
#'
#' 对序列尾部的 n_test 个原点逐个重演「只用过去数据拟合、向前
#' 预测 horizon 期」的流程，返回逐原点结果与汇总指标，供在信任
#' 点预测之前评估模型。
#'
#' @param x 契约表 data.frame 或 `epiCore::read_counts()` 的返回值
#' @param n_test 参与回测的末尾原点数，默认 6
#' @param horizon 每个原点向前预测的期数，默认 1
#' @param period 季节周期（期），默认 12
#' @param n_harmonics 调和阶数，默认 2
#' @param level 区间置信水平，默认 0.95（另附 80% 覆盖率）
#' @param time, region, count, population 列名映射
#' @return 类 `epi_series_backtest` 的列表：results（逐原点
#'   data.frame）、metrics（MAE / RMSE / MAPE / coverage80 /
#'   coverage95）、settings、meta
#' @export
series_backtest <- function(x, n_test = 6L, horizon = 1L, period = 12L,
                            n_harmonics = 2L, level = 0.95, time = NULL,
                            region = "region", count = "count",
                            population = "population") {
  t0_time <- Sys.time()
  n_test <- as.integer(n_test); horizon <- as.integer(horizon)
  if (n_test < 2L) .epi_stop("n_test 至少为 2")
  if (horizon < 1L) .epi_stop("horizon 至少为 1")

  p <- .series_prep(x, region = region, count = count,
                    population = population, time = time)
  ser <- p$series
  n <- nrow(ser)
  if (n - n_test - horizon + 1L < 12L)
    .epi_stop("每个原点的训练数据至少 12 期：n - n_test - horizon + 1 = %d",
              n - n_test - horizon + 1L)

  rows <- list(); k <- 0L
  for (i in seq_len(n_test)) {
    end_fit <- n - n_test + i - 1L          # 训练终点（只看过去）
    cut_raw <- p$data[p$data$..t <= end_fit, , drop = FALSE]
    cut_raw$..t <- NULL
    fc <- series_forecast(cut_raw, horizon = horizon, period = period,
                          n_harmonics = n_harmonics, level = level,
                          time = p$spec$col, region = region,
                          count = count, population = population)
    actual_idx <- end_fit + seq_len(horizon)
    if (any(actual_idx > n)) break
    act <- ser[actual_idx, , drop = FALSE]
    fc2 <- fc$forecast
    k <- k + 1L
    rows[[k]] <- data.frame(
      origin = ser$tlabel[end_fit],
      tlabel = fc2$tlabel,
      actual = act$count,
      forecast = fc2$mean,
      lo80 = fc2$lo80, hi80 = fc2$hi80,
      lo = fc2$lo, hi = fc2$hi,
      stringsAsFactors = FALSE)
  }
  res <- do.call(rbind, rows)

  err <- res$actual - res$forecast
  mape <- 100 * mean(abs(err) / pmax(res$actual, 1))
  metrics <- list(
    n_origins = k, horizon = horizon,
    mae = mean(abs(err)), rmse = sqrt(mean(err^2)), mape = mape,
    coverage80 = mean(res$actual >= res$lo80 & res$actual <= res$hi80),
    coverage95 = mean(res$actual >= res$lo & res$actual <= res$hi),
    bias = mean(err))

  out <- structure(
    list(results = res, metrics = metrics,
         settings = list(n_test = n_test, horizon = horizon,
                         period = period, n_harmonics = n_harmonics,
                         level = level, n = n,
                         time_col = p$spec$col),
         meta = list(package = "epiSeries", version = .series_version(),
                     method = "滚动原点回测（NB2）",
                     elapsed_sec = as.numeric(difftime(Sys.time(), t0_time,
                                                       units = "secs"))),
         call = match.call()),
    class = "epi_series_backtest")
  out
}

#' @export
print.epi_series_backtest <- function(x, ...) {
  m <- x$metrics
  cat(sprintf("epiSeries 回测 ｜ %d 个原点 × 每点 %d 期 ｜ %s\n",
              m$n_origins, m$horizon, x$meta$method))
  cat(sprintf("  MAE = %.1f ｜ RMSE = %.1f ｜ MAPE = %.2f%% ｜ 偏差 = %.1f\n",
              m$mae, m$rmse, m$mape, m$bias))
  cat(sprintf("  覆盖率：80%% = %d/%d ｜ 95%% = %d/%d\n",
              round(m$coverage80 * m$n_origins), m$n_origins,
              round(m$coverage95 * m$n_origins), m$n_origins))
  invisible(x)
}
