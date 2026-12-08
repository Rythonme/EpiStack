# =============================================================
# epiEval / utils.R — 内部工具与输入准备
#
# 设计底线：Imports 只有 stats / utils。ITS 的分段准泊松回归与
# DiD 的双向固定效应模型全部由 stats::glm 完成，不引 nlme /
# fixest / CausalImpact，避免「装不上就整层跑不起来」。
# =============================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

.epi_stop <- function(...) stop(sprintf(...), call. = FALSE)

.eval_version <- function() {
  tryCatch(as.character(utils::packageVersion("epiEval")),
           error = function(e) "0.0.0-dev")
}

# 时间列解析：显式指定 > period（契约连续期号）> year > date（按月聚合）。
# 返回 list(kind = "index"|"month", labels = 唯一时间标签向量, col = 列名)。
.eval_time_spec <- function(d, time) {
  if (is.null(time)) {
    time <- if ("period" %in% names(d)) "period" else
      if ("year" %in% names(d)) "year" else
        if ("date" %in% names(d)) "date" else NA_character_
    if (is.na(time))
      .epi_stop("数据没有 period / year / date 时间列；可用 time = 指定列名")
  }
  if (!time %in% names(d)) .epi_stop("时间列 %s 不存在", time)
  if (time == "date") {
    lab <- format(as.Date(d[[time]]), "%Y-%m")
    list(kind = "month", labels = unique(lab), col = time)
  } else {
    v <- suppressWarnings(as.integer(d[[time]]))
    if (anyNA(v)) .epi_stop("时间列 %s 存在无法解析的取值", time)
    list(kind = "index", labels = sort(unique(v)), col = time)
  }
}

# 统一入口：接受 data.frame、契约 list（含 data）或
# epiCore::read_counts() 的返回值。返回：
#   panel : 地区 × 时期长表（count 求和、population 取首个非缺失）
#   series: 全体地区按时期加总的 ITS 序列
#   spec  : 时间列解析结果
.eval_prep <- function(x, region = "region", count = "count",
                       population = "population", time = NULL) {
  d <- NULL
  if (is.data.frame(x)) {
    d <- x
  } else if (is.list(x) && !is.null(x$data)) {
    d <- as.data.frame(x$data, stringsAsFactors = FALSE)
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
  if (any(d[[count]] < 0)) .epi_stop("%s 列存在负值", count)
  d[[region]] <- as.character(d[[region]])
  if (anyNA(d[[region]])) .epi_stop("%s 列存在缺失", region)
  if (!population %in% names(d))
    .epi_stop("缺少 %s 列：率比模型需要人口作为 offset", population)
  d[[population]] <- suppressWarnings(as.numeric(d[[population]]))
  if (any(!is.finite(d[[population]]) | d[[population]] <= 0))
    .epi_stop("%s 列必须为正数", population)

  spec <- .eval_time_spec(d, time)
  if (length(spec$labels) < 6L)
    .epi_stop("效果评估至少需要 6 个时期，当前只有 %d 个", length(spec$labels))

  d$..t <- match(if (spec$kind == "month") format(as.Date(d[[spec$col]]),
                                                     "%Y-%m") else
                   as.integer(d[[spec$col]]), spec$labels)
  if (anyNA(d$..t)) .epi_stop("时间列存在未对齐的取值")

  # 地区 × 时期面板：同一格重复行求和
  agg_count <- tapply(d[[count]], list(d[[region]], d$..t), sum)
  agg_pop <- tapply(d[[population]], list(d[[region]], d$..t),
                    function(z) z[1L])
  regions <- rownames(agg_count)
  t_idx <- as.integer(colnames(agg_count))
  grd <- expand.grid(t = t_idx, region = regions, stringsAsFactors = FALSE)
  grd <- grd[order(grd$region, grd$t), , drop = FALSE]
  key_cnt <- cbind(match(grd$region, regions), match(grd$t, t_idx))
  panel <- data.frame(
    region = grd$region, t = grd$t,
    tlabel = as.character(spec$labels[grd$t]),
    count = as.numeric(agg_count[key_cnt]),
    population = as.numeric(agg_pop[key_cnt]),
    stringsAsFactors = FALSE)
  if (anyNA(panel$count)) panel$count[is.na(panel$count)] <- 0

  series <- aggregate(cbind(count, population) ~ t, data = panel, FUN = sum)
  series <- series[order(series$t), , drop = FALSE]
  series$tlabel <- as.character(spec$labels[series$t])

  list(panel = panel, series = series, spec = spec, regions = regions,
       region = region, count = count, population = population)
}

# 干预时点解析：把 intervention 对齐到时间标签，返回期序号 t0。
# 要求干预前后都留出足够观测（前 6 期 / 后 3 期）。
.eval_t0 <- function(p, intervention, n = NULL) {
  if (is.null(n)) n <- length(p$spec$labels)
  iv <- if (p$spec$kind == "month") {
    if (inherits(intervention, "Date")) format(intervention, "%Y-%m")
    else as.character(intervention)
  } else {
    suppressWarnings(as.integer(intervention))
    if (is.na(suppressWarnings(as.integer(intervention))))
      .epi_stop("干预时点 %s 无法对齐到时间列 %s",
                as.character(intervention), p$spec$col)
    as.integer(intervention)
  }
  hit <- which(as.character(p$spec$labels) == as.character(iv))
  if (!length(hit))
    .epi_stop("干预时点 %s 不在时间列 %s 的取值范围内",
              as.character(intervention), p$spec$col)
  t0 <- as.integer(hit)
  if (t0 - 1L < 6L) .epi_stop("干预前至少需要 6 个时期（当前 %d 个）", t0 - 1L)
  if (n - t0 + 1L < 3L)
    .epi_stop("干预后至少需要 3 个时期（当前 %d 个）", n - t0 + 1L)
  t0
}

# 系数表：准泊松 GLM 用 t 分位（残差自由度）构造 95% CI，
# 率比 RR = exp(estimate)。
.eval_coef_table <- function(fit, terms, alpha = 0.05) {
  sm <- summary(fit)$coefficients
  tc <- stats::qt(1 - alpha / 2, fit$df.residual)
  do.call(rbind, lapply(terms, function(tm) {
    if (!tm %in% rownames(sm)) return(NULL)
    est <- sm[tm, "Estimate"]; se <- sm[tm, "Std. Error"]
    data.frame(term = tm, estimate = est, se = se,
               rr = exp(est), rr_lo = exp(est - tc * se),
               rr_hi = exp(est + tc * se),
               p_value = sm[tm, if ("Pr(>|t|)" %in% colnames(sm)) "Pr(>|t|)"
                            else "Pr(>|z|)"],
               stringsAsFactors = FALSE)
  }))
}
