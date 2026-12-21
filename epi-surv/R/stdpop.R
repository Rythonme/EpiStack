# =============================================================
# epiSurv / stdpop.R — 内置世界标准人口
#
# Segi(1960) 世界标准（亦称 Segi-Doll 标准）：18 个五岁组，
# 每千人权重 12/10/9/9/8/8/6/6/6/6/5/4/4/3/2/1/0.5/0.5，合计恰为 100。
# 自定义年龄分组时传 weights = data.frame(age, weight)。
# =============================================================

#' 标准人口权重
#'
#' 返回标准人口权重表（归一前为每千人口径，便于阅读）。
#' 内置 Segi(1960) 世界标准；自定义分组时传 \code{weights}。
#'
#' @param std 标准人口名称，当前内置 \code{"segi1960"}。
#' @param scale 输出口径：\code{"per1000"}（每千人，原值）或
#'   \code{"proportion"}（归一比例，和为 1）。
#' @param weights 自定义权重 data.frame（age / weight 两列），优先于 std。
#' @return data.frame：age / weight。
#' @export
surv_stdpop <- function(std = "segi1960", scale = c("per1000", "proportion"),
                        weights = NULL) {
  scale <- match.arg(scale)
  if (!is.null(weights)) {
    w <- as.data.frame(weights, stringsAsFactors = FALSE)
    if (!all(c("age", "weight") %in% names(w)))
      .epi_stop("weights 必须是含 age / weight 两列的 data.frame")
    w <- w[, c("age", "weight")]
    w$weight <- as.numeric(w$weight)
  } else {
    std <- match.arg(std, c("segi1960"))
    w <- data.frame(
      age = c("0-4", "5-9", "10-14", "15-19", "20-24", "25-29", "30-34",
              "35-39", "40-44", "45-49", "50-54", "55-59", "60-64", "65-69",
              "70-74", "75-79", "80-84", "85+"),
      weight = c(12, 10, 9, 9, 8, 8, 6, 6, 6, 6, 5, 4, 4, 3, 2, 1, 0.5, 0.5),
      stringsAsFactors = FALSE)
  }
  if (scale == "proportion") w$weight <- w$weight / sum(w$weight)
  class(w) <- c("epi_surv_stdpop", "data.frame")
  w
}

#' @export
print.epi_surv_stdpop <- function(x, ...) {
  cat(sprintf("<标准人口> %d 个年龄组 ｜ 权重和 %.4f\n",
              nrow(x), sum(x$weight)))
  print(as.data.frame(x), row.names = FALSE)
  invisible(x)
}
