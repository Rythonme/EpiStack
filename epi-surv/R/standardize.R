# =============================================================
# epiSurv / standardize.R — 直接法年龄标化（ASR）
#
# ASR_g = Σ_i w_i * c_{g,i} / n_{g,i}
# 方差（delta 法）：Var(ASR) = Σ_i w_i^2 * c_{g,i} / n_{g,i}^2
# （各年龄组计数独立 Poisson；组内计数为 0 时该组方差贡献为 0。）
# =============================================================

#' 直接法年龄标化率（ASR）
#'
#' 对每个地区计算直接法年龄标化率及 Wald 区间。
#' 输入为带年龄层的契约对象（\code{read_counts(..., by_age = TRUE)}）
#' 或含 region / age / count / population 的长表。
#'
#' @param x 契约对象或 data.frame（region / age / count / population）。
#' @param std 标准人口名称，内置 \code{"segi1960"}；与 weights 二选一。
#' @param weights 自定义标准权重 data.frame（age / weight），
#'   优先于 std；须覆盖数据中出现的全部年龄组。
#' @param per 结果缩放基数，默认 100000（每十万人）。
#' @param level 区间置信水平，默认 0.95。
#' @return list：\code{$table}（逐地区 ASR 与区间）、\code{$weights}、
#'   \code{$meta}；打印时展示方法说明与逐地区结果。
#' @export
surv_standardize <- function(x, std = "segi1960", weights = NULL,
                             per = 100000, level = 0.95) {
  prep <- .surv_prep(x)
  if (any(prep$d$population <= 0))
    .epi_stop("population 必须为正数（年龄组人口为 0 时无法计算年龄别率）")
  wtab <- .surv_weights(std, weights, prep$ages)
  m <- .surv_matrix(prep, prep$ages)
  w <- wtab$weight

  # 逐地区：r_i = c_i / n_i；ASR = Σ w_i r_i；Var = Σ w_i^2 c_i / n_i^2
  N <- m$N; C <- m$C
  N[N == 0] <- NA
  R <- C / N                                # 年龄别率矩阵
  asr <- as.numeric(R %*% w) * per
  var_asr <- as.numeric((C / N^2) %*% (w^2)) * per^2
  zq <- stats::qnorm(0.5 + level / 2)
  lo <- asr - zq * sqrt(var_asr)
  hi <- asr + zq * sqrt(var_asr)
  total_d <- as.numeric(rowSums(C))
  total_n <- as.numeric(rowSums(m$N))
  crude <- ifelse(total_n > 0, total_d / total_n * per, NA_real_)
  ok <- !is.na(asr)
  lo[!ok] <- NA_real_; hi[!ok] <- NA_real_

  tab <- data.frame(
    region = m$regions,
    cases = as.integer(total_d),
    population = as.numeric(total_n),
    crude = round(crude, 2),
    asr = round(asr, 2),
    lo = round(lo, 2), hi = round(hi, 2),
    stringsAsFactors = FALSE)

  out <- list(
    table   = tab,
    weights = wtab,
    meta = list(
      package   = "epiSurv",
      version   = .surv_version(),
      method    = "direct",
      std       = if (is.null(weights)) std else "custom",
      per       = per,
      level     = level,
      n_regions = length(m$regions),
      n_ages    = length(m$ages),
      var_kind  = "delta（Wald，各年龄组独立 Poisson）",
      created_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    ))
  class(out) <- "epi_surv_asr"
  out
}

#' @export
print.epi_surv_asr <- function(x, ...) {
  mt <- x$meta
  cat(sprintf("<epiSurv 直接法标化> %d 地区 × %d 年龄组 ｜ 标准人口 %s ｜ 每 %s 人\n",
              mt$n_regions, mt$n_ages, mt$std,
              formatC(mt$per, format = "d", big.mark = ",")))
  cat("  ASR = Σ w_i · c_i / n_i；区间为 delta 法 Wald 区间\n")
  tab <- x$table
  cat(sprintf("  %-*s %8s %12s %10s %22s\n", 12, "地区", "病例", "人口", "粗率",
              "ASR (95% CI)"))
  for (i in seq_len(nrow(tab)))
    cat(sprintf("  %-*s %8d %12.0f %10.2f %10.2f [%6.2f, %6.2f]\n",
                12, tab$region[i], tab$cases[i], tab$population[i],
                tab$crude[i], tab$asr[i], tab$lo[i], tab$hi[i]))
  invisible(x)
}
