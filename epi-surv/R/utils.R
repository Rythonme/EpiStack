# =============================================================
# epiSurv / utils.R — 内部工具与输入准备
#
# 设计底线：Imports 只有 stats / utils。直接法 ASR、间接法 SMR、
# 精确 Poisson 区间全部在 base R 里算完，不引 epitools / popEpi。
# 输入统一：契约对象（v0.2 by_age 模式）或带 age 列的长表。
# =============================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

.epi_stop <- function(...) stop(sprintf(...), call. = FALSE)

.surv_version <- function() {
  tryCatch(as.character(utils::packageVersion("epiSurv")),
           error = function(e) "0.0.0-dev")
}

# 统一入口：接受 data.frame（region/age/count/population）或
# epiCore::read_counts(..., by_age = TRUE) 的契约对象。
# 校验年龄组与人口分母的对应关系，按地区 × 年龄组聚合（同键重复行求和）。
.surv_prep <- function(x, region = "region", age = "age",
                       count = "count", population = "population") {
  if (inherits(x, "epi_contract")) {
    d <- x$data
    if (!"age" %in% names(d))
      .epi_stop("契约对象未携带年龄层：请用 read_counts(..., by_age = TRUE) 重新读入")
    if ("age" %in% names(d) && age != "age" && age %in% names(d)) d$age <- d[[age]]
  } else if (is.data.frame(x)) {
    d <- as.data.frame(x, stringsAsFactors = FALSE)
  } else {
    .epi_stop("x 必须是 data.frame 或 epi_contract 对象（by_age = TRUE 模式）")
  }

  for (f in c(region, age, count, population))
    if (!f %in% names(d))
      .epi_stop("缺少列 %s；年龄别数据必须含地区 / 年龄组 / 计数 / 人口四列", f)

  d <- d[, c(region, age, count, population)]
  names(d) <- c("region", "age", "count", "population")
  d$count <- suppressWarnings(as.numeric(d$count))
  d$population <- suppressWarnings(as.numeric(d$population))
  d$age <- trimws(as.character(d$age))
  d$region <- trimws(as.character(d$region))

  if (anyNA(d$count) || any(d$count < 0))
    .epi_stop("count 列含缺失或负数；年龄别计数必须为非负数")
  if (anyNA(d$age) || any(!nzchar(d$age)))
    .epi_stop("age 列含缺失或空标签；请补全年龄组")
  if (anyNA(d$population) || any(d$population < 0))
    .epi_stop("population 列含缺失或负数；携带 age 列时 population 必须为该年龄组人口")

  # 同键重复行（例如多期数据未预先加总）按地区 × 年龄组聚合
  agg <- aggregate(cbind(count, population) ~ region + age, data = d, FUN = sum)
  agg <- agg[order(agg$region, agg$age), , drop = FALSE]
  rownames(agg) <- NULL
  list(d = agg,
       regions = sort(unique(agg$region)),
       ages    = sort(unique(agg$age)),
       n_periods = length(unique(d$region)) == nrow(agg))
}

# 解析标准人口权重：内置 Segi(1960) 世界标准，或用户提供的
# data.frame(age, weight)。权重内部归一到和为 1。
.surv_weights <- function(std, weights, ages) {
  if (!is.null(weights)) {
    w <- as.data.frame(weights, stringsAsFactors = FALSE)
    if (!all(c("age", "weight") %in% names(w)))
      .epi_stop("weights 必须是含 age / weight 两列的 data.frame")
    w$age <- trimws(as.character(w$age))
    w$weight <- as.numeric(w$weight)
    if (anyNA(w$weight) || any(w$weight < 0))
      .epi_stop("weights 中的权重必须为非负数")
  } else {
    std <- match.arg(std, c("segi1960"))
    segi <- data.frame(
      age = c("0-4", "5-9", "10-14", "15-19", "20-24", "25-29", "30-34",
              "35-39", "40-44", "45-49", "50-54", "55-59", "60-64", "65-69",
              "70-74", "75-79", "80-84", "85+"),
      weight = c(12, 10, 9, 9, 8, 8, 6, 6, 6, 6, 5, 4, 4, 3, 2, 1, 0.5, 0.5),
      stringsAsFactors = FALSE)              # Segi(1960) 世界标准，每千人
    w <- segi
  }
  miss <- setdiff(ages, w$age)
  if (length(miss))
    .epi_stop("年龄组 %s 不在标准人口中；请提供与数据年龄组一致的 weights",
              paste(miss, collapse = ", "))
  out <- w[match(ages, w$age), , drop = FALSE]
  out$weight <- out$weight / sum(out$weight)  # 归一（内置标准含未覆盖段时截断归一）
  rownames(out) <- NULL
  out
}

# 分年龄组对齐：把数据整理为 地区 × 年龄组 的计数与人口矩阵
.surv_matrix <- function(prep, ages) {
  regs <- prep$regions
  i <- match(prep$d$region, regs); j <- match(prep$d$age, ages)
  C <- matrix(0, nrow = length(regs), ncol = length(ages),
              dimnames = list(regs, ages))
  N <- matrix(0, nrow = length(regs), ncol = length(ages),
              dimnames = list(regs, ages))
  C[cbind(i, j)] <- prep$d$count
  N[cbind(i, j)] <- prep$d$population
  list(regions = regs, ages = ages, C = C, N = N)
}
