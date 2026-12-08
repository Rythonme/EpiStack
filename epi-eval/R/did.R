# =============================================================
# epiEval / did.R — 双重差分（DiD）
#
# 模型：双向固定效应准泊松 GLM（stats::glm），
#   count ~ treated_post + factor(region) + factor(t) + offset(log(pop))
# treated_post 的率比即「处理组在干预后的相对抬升」，地区与时期
# 固定效应分别吸收地区基线差异与全市共同冲击。
# 平行趋势检验：只用干预前数据拟合 treat:trend 交互，p >= 0.05
# 视为前期趋势平行（无法拒绝）。
# =============================================================

#' 双重差分（DiD）
#'
#' 在地区 × 时期计数面板上拟合双向固定效应准泊松模型，估计
#' 「处理组相对对照组在干预后的率比变化」，并附干预前平行趋势
#' 检验。
#'
#' @param x 契约表 data.frame（地区 × 时期面板），或
#'   `epiCore::read_counts()` 的返回值
#' @param treated 处理组：地区名向量，或数据中的 0/1 列名
#' @param intervention_time 干预时点：时间列中的一个取值（期号或
#'   "YYYY-MM"），或 Date
#' @param time 时间列名；默认依次取 period / year / date（date 按月）
#' @param alpha 显著性水平，默认 0.05
#' @param region, count, population 列名映射
#' @return 类 `epi_eval_did` 的列表：effect（效应表）、pre_trend
#'   （平行趋势检验）、group_period（分组逐期率）、fit、settings、meta
#' @export
eval_did <- function(x, treated, intervention_time, time = NULL,
                     alpha = 0.05, region = "region", count = "count",
                     population = "population") {
  t0_time <- Sys.time()
  p <- .eval_prep(x, region = region, count = count,
                  population = population, time = time)
  pan <- p$panel
  t0 <- .eval_t0(p, intervention_time)

  # 处理组解析：0/1 列名 或 地区名向量
  used_column <- FALSE
  if (length(treated) == 1L && treated %in% names(
      if (is.data.frame(x)) x else as.data.frame(x$data)) &&
      !treated %in% c(p$regions)) {
    d0 <- if (is.data.frame(x)) x else as.data.frame(x$data)
    tmap <- tapply(as.integer(as.numeric(d0[[treated]]) > 0), d0[[region]],
                   function(z) z[1L])[p$regions]
    tmap <- ifelse(is.na(tmap), 0L, tmap)
    treat_vec <- as.integer(tmap[pan$region])
    used_column <- TRUE
  } else {
    tr <- as.character(treated)
    miss <- setdiff(tr, p$regions)
    if (length(miss))
      .epi_stop("以下处理组地区不在数据中：%s", paste(miss, collapse = ", "))
    treat_vec <- as.integer(pan$region %in% tr)
  }
  if (!any(treat_vec == 1L) || !any(treat_vec == 0L))
    .epi_stop("处理组与对照组都必须非空，DiD 才能识别")
  pan$.treated <- treat_vec
  pan$.post <- as.integer(pan$t >= t0)
  pan$.treated_post <- pan$.treated * pan$.post

  fit <- stats::glm(count ~ .treated_post + factor(region) + factor(t) +
                      offset(log(population)),
                    family = stats::quasipoisson, data = pan)
  eff <- .eval_coef_table(fit, ".treated_post", alpha = alpha)
  eff$label <- "处理组干预后相对抬升"

  # 平行趋势检验：仅用干预前数据，检验 treat:trend 交互
  pre <- pan[pan$.post == 0L, , drop = FALSE]
  pre_p <- NA_real_; pre_est <- NA_real_
  n_pre_grp <- length(unique(pre$t))
  if (n_pre_grp >= 4L) {
    pre$tc <- pre$t - 1L
    pre$.treat_trend <- pre$.treated * pre$tc
    fit_pre <- try(stats::glm(
      count ~ .treat_trend + factor(region) + factor(t) +
        offset(log(population)),
      family = stats::quasipoisson, data = pre), silent = TRUE)
    if (!inherits(fit_pre, "try-error")) {
      tb <- .eval_coef_table(fit_pre, ".treat_trend", alpha = alpha)
      pre_est <- tb$estimate; pre_p <- tb$p_value
    }
  }

  gp <- aggregate(cbind(count, population) ~ t + .treated, data = pan, sum)
  gp <- gp[order(gp$t, gp$.treated), , drop = FALSE]
  gp$rate <- gp$count / gp$population
  group_period <- data.frame(
    t = gp$t[gp$.treated == 1L],
    tlabel = as.character(p$spec$labels[gp$t[gp$.treated == 1L]]),
    rate_treated = gp$rate[gp$.treated == 1L],
    rate_control = gp$rate[gp$.treated == 0L],
    stringsAsFactors = FALSE)

  out <- structure(
    list(effect = eff[, c("term", "label", "estimate", "se", "rr",
                          "rr_lo", "rr_hi", "p_value")],
         pre_trend = list(estimate = pre_est, p_value = pre_p,
                          n_pre_periods = n_pre_grp,
                          parallel = is.na(pre_p) || pre_p >= alpha),
         group_period = group_period, fit = fit,
         treated_regions = if (used_column) {
           ur <- unique(pan$region)
           ur[tapply(pan$.treated, pan$region, mean)[ur] > 0]
         } else as.character(treated),
         settings = list(intervention = as.character(intervention_time),
                         t0 = t0, n_regions = length(p$regions),
                         n = length(p$spec$labels), alpha = alpha,
                         time_col = p$spec$col),
         meta = list(package = "epiEval", version = .eval_version(),
                     method = "DiD 双向固定效应准泊松 GLM",
                     dispersion = summary(fit)$dispersion,
                     elapsed_sec = as.numeric(difftime(Sys.time(), t0_time,
                                                       units = "secs"))),
         inputs = list(panel = p$panel),
         call = match.call()),
    class = "epi_eval_did")
  out
}

#' @export
print.epi_eval_did <- function(x, ...) {
  s <- x$settings
  e <- x$effect
  pt <- x$pre_trend
  cat(sprintf("epiEval 双重差分 ｜ %d 地区 × %d 期（干预 %s）｜ %s\n",
              s$n_regions, s$n, s$intervention, x$meta$method))
  fmt_p <- function(p) if (is.na(p)) "NA" else if (p < 2e-16) "<2e-16"
    else formatC(p, format = "g", digits = 3)
  cat(sprintf("  处理组干预后 RR = %s  95%% CI [%s, %s]  p = %s\n",
              formatC(e$rr, format = "f", digits = 3),
              formatC(e$rr_lo, format = "f", digits = 2),
              formatC(e$rr_hi, format = "f", digits = 2),
              fmt_p(e$p_value)))
  cat(sprintf("  平行趋势（前 %d 期交互 p = %s）：%s\n",
              pt$n_pre_periods, fmt_p(pt$p_value),
              if (pt$parallel) "不拒绝平行" else "拒绝平行，慎读效应"))
  invisible(x)
}
