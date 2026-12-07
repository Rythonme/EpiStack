# =============================================================
# epiCluster / utils.R — 内部工具与输入准备
#
# 设计底线：Imports 只有 stats / utils。时空扫描（Kulldorff 泊松
# 模型）、连通 zone 生长、蒙特卡洛 p 值全在 base R 里算完，不引
# rsatscan / sf，避免「装不上就整层跑不起来」。
# 核心加速：把「zone × 时间窗」的所有候选窗口一次算成一个
# 似然比矩阵（t(Z) %*% M %*% TW），999 次模拟也只需 999 次矩阵乘。
# =============================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

.epi_stop <- function(...) stop(sprintf(...), call. = FALSE)

.cluster_version <- function() {
  tryCatch(as.character(utils::packageVersion("epiCluster")),
           error = function(e) "0.0.0-dev")
}

# 统一入口：接受 data.frame、契约 list（含 data / W / geo）或
# epiCore::read_counts() 的返回值。只校验与准备，不改数据。
# 返回：地区×时期的计数矩阵 M、各地区人口 pop、时期向量 periods。
.cluster_prepare <- function(x, region = "region", count = "count",
                             population = "population", time = NULL) {
  d <- NULL; W <- NULL; geo <- NULL
  if (is.data.frame(x)) {
    d <- x
  } else if (is.list(x) && !is.null(x$data)) {
    d <- as.data.frame(x$data, stringsAsFactors = FALSE)
    W <- x$W
    geo <- x$geo
  } else {
    .epi_stop("x 必须是 data.frame，或 epiCore::read_counts() 的返回值")
  }
  d <- as.data.frame(d, stringsAsFactors = FALSE)
  need <- c(region, count)
  miss <- setdiff(need, names(d))
  if (length(miss))
    .epi_stop("缺少必要列：%s（先用 epiCore::read_counts() 转成契约）",
              paste(miss, collapse = ", "))
  d[[count]] <- suppressWarnings(as.numeric(d[[count]]))
  if (any(is.na(d[[count]])))
    .epi_stop("%s 列存在缺失或非数值，请先用上游质控处理", count)
  d[[region]] <- as.character(d[[region]])
  if (anyNA(d[[region]])) .epi_stop("%s 列存在缺失", region)

  # 时间列：默认 period（契约的连续期号），退而求其次用 year
  if (is.null(time)) {
    time <- if ("period" %in% names(d)) "period" else
      if ("year" %in% names(d)) "year" else NA_character_
    if (is.na(time))
      .epi_stop("数据没有 period / year 时间列；可用 time = 指定列名")
  }
  if (!time %in% names(d)) .epi_stop("时间列 %s 不存在", time)
  d[[time]] <- suppressWarnings(as.integer(d[[time]]))
  if (anyNA(d[[time]])) .epi_stop("时间列 %s 存在无法解析的取值", time)

  if (population %in% names(d)) {
    d[[population]] <- suppressWarnings(as.numeric(d[[population]]))
    if (any(!is.finite(d[[population]]) | d[[population]] <= 0))
      .epi_stop("%s 列必须为正数", population)
  } else {
    .epi_stop("缺少 %s 列：时空扫描的零假设按人口比例构造，必须有人口", population)
  }

  regions <- if (!is.null(W) && !is.null(rownames(W))) rownames(W)
             else sort(unique(d[[region]]))
  if (anyDuplicated(regions)) .epi_stop("地区名有重复，无法构造矩阵")
  miss_r <- setdiff(regions, unique(d[[region]]))
  if (length(miss_r))
    .epi_stop("以下地区在数据里没有观测：%s", paste(miss_r, collapse = ", "))

  periods <- sort(unique(d[[time]]))
  if (length(periods) < 3L)
    .epi_stop("时间窗扫描至少需要 3 个时期，当前只有 %d 个", length(periods))

  M <- matrix(tapply(d[[count]], list(d[[region]], d[[time]]), sum)[regions, ],
              nrow = length(regions), ncol = length(periods),
              dimnames = list(regions, as.character(periods)))
  M[is.na(M)] <- 0
  if (any(M < 0)) .epi_stop("计数矩阵存在负值")

  pop <- tapply(d[[population]], d[[region]], function(z) z[1L])[regions]
  pop <- as.numeric(pop)
  if (anyNA(pop)) .epi_stop("以下地区缺少人口数：%s",
                            paste(regions[is.na(pop)], collapse = ", "))

  # 纯 data.frame 自带 row / col 时，视作格网 geo（供邻接兜底）
  if (is.null(geo) && all(c("region", "row", "col") %in% names(d)))
    geo <- d[!duplicated(d[[region]]),
             c("region", "row", "col")][match(regions,
             d[!duplicated(d[[region]]), "region"]), , drop = FALSE]

  list(M = M, pop = pop, periods = periods, regions = regions,
       W = W, geo = geo, time_col = time,
       region = region, count = count, population = population)
}

# 从含 region / row / col 的格网表构造 rook 邻接（0/1 结构矩阵），
# 与 epiSpace 的格网口径一致；仅在没有上游 W 时使用。
.cluster_grid_weights <- function(geo) {
  if (!is.data.frame(geo) || !all(c("region", "row", "col") %in% names(geo)))
    .epi_stop("从 geo 构造邻接需要 region / row / col 三列")
  g <- geo[!duplicated(geo$region), , drop = FALSE]
  dr <- outer(g$row, g$row, "-")
  dc <- outer(g$col, g$col, "-")
  W <- matrix(as.numeric(abs(dr) + abs(dc) == 1L), nrow(g), nrow(g),
              dimnames = list(as.character(g$region), as.character(g$region)))
  diag(W) <- 0
  W
}
