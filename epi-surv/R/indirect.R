# =============================================================
# epiSurv / indirect.R — 间接法年龄标化（SMR）
#
# 期望数 E_g = Σ_i n_{g,i} * λ_i（λ_i 为参照年龄别率）
# SMR_g = D_g / E_g；SMR 区间用精确 Poisson（stats::poisson.test）。
# 参照率可由参照数据（通常为低风险对照组）现场估计。
# =============================================================

#' 间接法年龄标化（SMR）
#'
#' 以参照年龄别率计算各地区期望数与 SMR，附精确 Poisson 区间。
#' 参照率两种给法：\code{ref_rates}（age / rate 两列，率为每人发病率）
#' 或 \code{ref}（参照数据长表，与 x 同构，现场估计年龄别率——
#' 典型做法是用未干预 / 低风险地区作参照）。
#'
#' @param x 契约对象或 data.frame（region / age / count / population）。
#' @param ref_rates data.frame（age / rate），参照年龄别率（每人）。
#' @param ref 参照数据长表，与 x 同构；与 ref_rates 二选一，ref 优先。
#' @param level 区间置信水平，默认 0.95。
#' @return list：\code{$table}（逐地区 SMR 与区间）、\code{$ref_rates}、
#'   \code{$meta}。
#' @export
surv_indirect <- function(x, ref_rates = NULL, ref = NULL, level = 0.95) {
  prep <- .surv_prep(x)
  if (any(prep$d$population <= 0))
    .epi_stop("population 必须为正数（年龄组人口为 0 时无法计算期望数）")

  ref_rates_used <- NULL
  if (!is.null(ref)) {
    prep_ref <- .surv_prep(ref)
    if (any(prep_ref$d$population <= 0))
      .epi_stop("参照数据的 population 必须为正数")
    mref <- .surv_matrix(prep_ref, prep$ages)
    C_ref <- colSums(mref$C); N_ref <- colSums(mref$N)
    if (any(N_ref <= 0))
      .epi_stop("参照数据存在人口为 0 的年龄组，无法估计参照率")
    ref_rates_used <- data.frame(age = prep$ages, rate = C_ref / N_ref,
                                 stringsAsFactors = FALSE)
  } else if (!is.null(ref_rates)) {
    rr <- as.data.frame(ref_rates, stringsAsFactors = FALSE)
    if (!all(c("age", "rate") %in% names(rr)))
      .epi_stop("ref_rates 必须是含 age / rate 两列的 data.frame")
    rr$age <- trimws(as.character(rr$age)); rr$rate <- as.numeric(rr$rate)
    miss <- setdiff(prep$ages, rr$age)
    if (length(miss))
      .epi_stop("ref_rates 缺少年龄组 %s", paste(miss, collapse = ", "))
    ref_rates_used <- rr[match(prep$ages, rr$age), c("age", "rate")]
    if (anyNA(ref_rates_used$rate) || any(ref_rates_used$rate < 0))
      .epi_stop("ref_rates 的 rate 必须为非负数")
  } else {
    .epi_stop("必须提供 ref_rates（age / rate）或 ref（参照数据长表）之一")
  }

  m <- .surv_matrix(prep, prep$ages)
  lam <- ref_rates_used$rate
  E <- as.numeric(m$N %*% lam)              # 期望数
  D <- as.numeric(rowSums(m$C))             # 观察数
  smr <- ifelse(E > 0, D / E, NA_real_)

  lo <- rep(NA_real_, length(D)); hi <- rep(NA_real_, length(D))
  ok <- E > 0 & D > 0
  for (g in which(ok)) {
    pt <- stats::poisson.test(D[g], T = E[g], conf.level = level)
    lo[g] <- pt$conf.int[1L]; hi[g] <- pt$conf.int[2L]
  }
  # D = 0 时精确区间退化为 [0, qgamma 上界]：用 qgamma 手工给出
  za <- (1 - level) / 2
  for (g in which(E > 0 & D == 0)) {
    lo[g] <- 0
    hi[g] <- stats::qgamma(1 - za, shape = 1) / E[g]   # qgamma(0.975, 1) = 3.689
  }

  tab <- data.frame(
    region = m$regions,
    observed = as.integer(D),
    expected = round(E, 2),
    smr = round(smr, 3),
    lo = round(lo, 3), hi = round(hi, 3),
    stringsAsFactors = FALSE)
  tab$flag <- ifelse(is.na(tab$smr), "无期望数",
              ifelse(tab$lo > 1, "高于参照",
              ifelse(tab$hi < 1, "低于参照", "与参照相容")))

  out <- list(
    table = tab,
    ref_rates = ref_rates_used,
    meta = list(
      package   = "epiSurv",
      version   = .surv_version(),
      method    = "indirect",
      ref_source = if (!is.null(ref)) "ref 数据现场估计" else "ref_rates 直接给定",
      level     = level,
      n_regions = length(m$regions),
      n_ages    = length(m$ages),
      interval  = "exact Poisson (stats::poisson.test)",
      created_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    ))
  class(out) <- "epi_surv_smr"
  out
}

#' @export
print.epi_surv_smr <- function(x, ...) {
  mt <- x$meta
  cat(sprintf("<epiSurv 间接法标化> %d 地区 × %d 年龄组 ｜ 参照：%s\n",
              mt$n_regions, mt$n_ages, mt$ref_source))
  cat("  SMR = 观察数 / 期望数；区间为精确 Poisson\n")
  tab <- x$table
  cat(sprintf("  %-*s %8s %10s %8s %22s\n", 12, "地区", "观察", "期望", "SMR",
              "95% CI"))
  for (i in seq_len(nrow(tab)))
    cat(sprintf("  %-*s %8d %10.2f %8.3f [%6.3f, %6.3f]  %s\n",
                12, tab$region[i], tab$observed[i], tab$expected[i],
                tab$smr[i], tab$lo[i], tab$hi[i], tab$flag[i]))
  invisible(x)
}
