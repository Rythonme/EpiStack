# =============================================================
# epiSeries / forecast.R — 负二项前瞻预测（一站式入口）
#
# 在按时期加总的计数序列上拟合 NB2 回归（趋势 + 调和季节项 +
# 人口 offset），向前外推 horizon 期：点预测 = NB 均值，
# 预测区间直接取负二项分布的分位数（过散度进入区间宽度）。
# =============================================================

#' 负二项前瞻预测
#'
#' 在契约计数序列上拟合 NB2 回归（对数尺度：线性趋势 + 调和季节项 +
#' 人口 offset），向前预测 horizon 期并给出预测区间。当序列的
#' Pearson 散度 <= 1 时自动退化为泊松（theta = Inf）。
#'
#' @param x 契约表 data.frame（多地区时自动按时期加总），或
#'   `epiCore::read_counts()` 的返回值
#' @param horizon 向前预测的期数，默认 3
#' @param period 季节周期（期），默认 12（月度数据）
#' @param n_harmonics 调和阶数，默认 2
#' @param level 预测区间置信水平，默认 0.95（另附 80% 区间）
#' @param time 时间列名；默认依次取 period / year / date（date 按月）
#' @param alpha 系数表置信水平，默认 0.05
#' @param region, count, population 列名映射
#' @return 类 `epi_series_forecast` 的列表：forecast（data.frame：
#'   t / tlabel / mean / lo80 / hi80 / lo / hi）、coefs、theta、
#'   dispersion、series（历史观测与拟合值）、settings、meta
#' @export
series_forecast <- function(x, horizon = 3L, period = 12L,
                            n_harmonics = 2L, level = 0.95,
                            time = NULL, alpha = 0.05,
                            region = "region", count = "count",
                            population = "population") {
  t0_time <- Sys.time()
  horizon <- as.integer(horizon)
  if (length(horizon) != 1L || horizon < 1L)
    .epi_stop("horizon 必须为正整数")
  period <- as.integer(period)
  n_harmonics <- as.integer(n_harmonics)
  if (period < 2L) .epi_stop("period 至少为 2")
  if (n_harmonics < 0L || n_harmonics > 6L)
    .epi_stop("n_harmonics 取值范围 0–6")

  p <- .series_prep(x, region = region, count = count,
                    population = population, time = time)
  ser <- p$series
  n <- nrow(ser)
  if (n < 3L * period)
    warning(sprintf("序列只有 %d 期，短于 3 个季节周期（%d 期），季节项估计偏弱",
                    n, 3L * period), call. = FALSE)
  y <- ser$count
  off <- log(ser$population)
  X <- .series_design(ser$t, n_harmonics = n_harmonics, period = period)
  nb <- .series_nb(X, y, off)
  coefs <- .series_coef_table(X, y, nb$beta, nb$mu, nb$theta, alpha)

  # 向前外推：把未来期与历史期拼在一起构造设计矩阵，
  # 保证趋势中心与谐波相位和历史完全一致
  t_new <- seq(n + 1L, length.out = horizon)
  X_all <- .series_design(c(ser$t, t_new), n_harmonics = n_harmonics,
                          period = period)
  X_new <- X_all[(n + 1L):(n + horizon), , drop = FALSE]
  eta_new <- as.numeric(X_new %*% nb$beta)
  mu_new <- as.numeric(exp(eta_new + off[n]))
  zq <- stats::qnorm(0.5 + level / 2)
  zq80 <- stats::qnorm(0.5 + 0.80 / 2)
  nb_quant <- function(p, mu) {
    if (is.finite(nb$theta)) stats::qnbinom(p, size = nb$theta, mu = mu)
    else stats::qpois(p, lambda = mu)
  }
  # NB 分位数在 mu 很大时因离散跳变可能偏窄；与正态近似取包络
  sd_new <- sqrt(mu_new + ifelse(is.finite(nb$theta),
                                 mu_new^2 / nb$theta, 0))
  fc <- data.frame(
    t = t_new,
    tlabel = .series_next_labels(p$spec, horizon),
    mean = round(mu_new, 1),
    lo80 = pmin(nb_quant(0.10, mu_new), floor(mu_new - zq80 * sd_new)),
    hi80 = pmax(nb_quant(0.90, mu_new), ceiling(mu_new + zq80 * sd_new)),
    lo = pmin(nb_quant((1 - level) / 2, mu_new),
              floor(mu_new - zq * sd_new)),
    hi = pmax(nb_quant(1 - (1 - level) / 2, mu_new),
              ceiling(mu_new + zq * sd_new)),
    stringsAsFactors = FALSE)

  out <- structure(
    list(forecast = fc,
         coefs = coefs,
         theta = nb$theta, dispersion = nb$phi,
         series = data.frame(t = ser$t, tlabel = ser$tlabel,
                             observed = y, population = ser$population,
                             fitted = round(nb$mu, 1),
                             stringsAsFactors = FALSE),
         settings = list(horizon = horizon, period = period,
                         n_harmonics = n_harmonics, level = level,
                         alpha = alpha, n = n,
                         time_col = p$spec$col),
         meta = list(package = "epiSeries", version = .series_version(),
                     method = "NB2 前瞻预测（趋势 + 调和季节项）",
                     n_regions = p$regions,
                     iterations = nb$iterations,
                     elapsed_sec = as.numeric(difftime(Sys.time(), t0_time,
                                                       units = "secs"))),
         inputs = list(series = ser),
         call = match.call()),
    class = "epi_series_forecast")
  out
}

#' @export
print.epi_series_forecast <- function(x, ...) {
  s <- x$settings
  th <- if (is.finite(x$theta)) sprintf("%.0f", x$theta) else "Inf（泊松）"
  cat(sprintf("epiSeries 前瞻预测 ｜ 历史 %d 期（%s → %s）｜ 预测 %d 期 ｜ NB2 theta = %s\n",
              s$n, x$series$tlabel[1L],
              x$series$tlabel[s$n], s$horizon, th))
  cat("  期           点预测    80% 区间         95% 区间\n")
  for (i in seq_len(nrow(x$forecast))) {
    r <- x$forecast[i, ]
    cat(sprintf("  %-12s %8.0f  [%6.0f, %6.0f]  [%6.0f, %6.0f]\n",
                r$tlabel, r$mean, r$lo80, r$hi80, r$lo, r$hi))
  }
  invisible(x)
}
