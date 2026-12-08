# =============================================================
# epiEval / its.R — 中断时间序列（ITS）
#
# 模型：分段准泊松 GLM（stats::glm），
#   count ~ t + post + t:post + offset(log(pop)) [+ 调和季节项]
# 系数解读（取指数为率比 RR）：
#   trend_pre   干预前每期相对变化（基线趋势）
#   level_change 干预首期的瞬时水平变化
#   slope_change 干预后每期趋势的额外变化
# 过散度由准泊松的尺度参数吸收；95% CI 用残差自由度的 t 分位。
# =============================================================

#' 中断时间序列（ITS）
#'
#' 在按时期加总的计数序列上拟合分段准泊松模型，回答「干预之后
#' 计数发生了多大的水平变化与趋势变化」：干预前趋势、干预首期
#' 水平跳变、干预后斜率改变三项都给出率比与置信区间。
#'
#' @param x 契约表 data.frame（多地区时自动按时期加总），或
#'   `epiCore::read_counts()` 的返回值
#' @param intervention 干预时点：时间列中的一个取值（期号或
#'   "YYYY-MM"），或 Date
#' @param time 时间列名；默认依次取 period / year / date（date 按月）
#' @param seasonal 是否加入两阶调和季节项（sin/cos，周期 12 期）
#' @param alpha 显著性水平，默认 0.05
#' @param region, count, population 列名映射
#' @return 类 `epi_eval_its` 的列表：coefs（三项效应表）、fit（glm
#'   对象）、series（观测与拟合值）、settings、meta
#' @export
eval_its <- function(x, intervention, time = NULL, seasonal = FALSE,
                     alpha = 0.05, region = "region", count = "count",
                     population = "population") {
  t0_time <- Sys.time()
  p <- .eval_prep(x, region = region, count = count,
                  population = population, time = time)
  t0 <- .eval_t0(p, intervention)
  ser <- p$series
  n <- nrow(ser)
  tc <- ser$t - t0                       # 以干预首期为 0 的时间轴
  df <- data.frame(count = ser$count, pop = ser$pop,
                   tc = tc, post = as.numeric(ser$t >= t0))
  fml <- count ~ tc + post + tc:post + offset(log(pop))
  if (isTRUE(seasonal)) {
    if (n < 24L) .epi_stop("加入季节项至少需要 24 个时期（当前 %d 个）", n)
    df$sin1 <- sin(2 * pi * ser$t / 12)
    df$cos1 <- cos(2 * pi * ser$t / 12)
    df$sin2 <- sin(4 * pi * ser$t / 12)
    df$cos2 <- cos(4 * pi * ser$t / 12)
    fml <- count ~ tc + post + tc:post + sin1 + cos1 + sin2 + cos2 +
      offset(log(pop))
  }
  fit <- stats::glm(fml, family = stats::quasipoisson, data = df)
  terms <- c("tc", "post", "tc:post")
  coefs <- .eval_coef_table(fit, terms, alpha = alpha)
  coefs$label <- c("干预前每期趋势", "干预首期水平变化",
                   "干预后斜率变化")[seq_len(nrow(coefs))]
  out <- structure(
    list(coefs = coefs[, c("term", "label", "estimate", "se", "rr",
                           "rr_lo", "rr_hi", "p_value")],
         fit = fit,
         series = data.frame(t = ser$t, tlabel = ser$tlabel,
                             observed = ser$count,
                             population = ser$pop,
                             fitted = as.numeric(fitted(fit)),
                             post = df$post,
                             stringsAsFactors = FALSE),
         settings = list(intervention = as.character(intervention),
                         t0 = t0, n = n, n_pre = t0 - 1L,
                         n_post = n - t0 + 1L, seasonal = isTRUE(seasonal),
                         alpha = alpha, time_col = p$spec$col),
         meta = list(package = "epiEval", version = .eval_version(),
                     method = "ITS 分段准泊松 GLM（水平 + 斜率变化）",
                     dispersion = summary(fit)$dispersion,
                     elapsed_sec = as.numeric(difftime(Sys.time(), t0_time,
                                                       units = "secs"))),
         inputs = list(panel = p$panel, regions = p$regions),
         call = match.call()),
    class = "epi_eval_its")
  out
}

#' @export
print.epi_eval_its <- function(x, ...) {
  s <- x$settings
  cat(sprintf("epiEval 中断时间序列 ｜ %d 期（干预 %s，前 %d / 后 %d）｜ %s\n",
              s$n, s$intervention, s$n_pre, s$n_post, x$meta$method))
  cat("  效应                        RR      95% CI          p\n")
  for (i in seq_len(nrow(x$coefs))) {
    r <- x$coefs[i, ]
    cat(sprintf("  %-24s %s  [%s, %s]  %s\n",
                r$label,
                formatC(r$rr, format = "f", digits = 3, width = 6),
                formatC(r$rr_lo, format = "f", digits = 2),
                formatC(r$rr_hi, format = "f", digits = 2),
                formatC(r$p_value, format = "g", digits = 3)))
  }
  invisible(x)
}
