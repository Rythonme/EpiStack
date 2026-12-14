# =============================================================
# epiSeries / utils.R — 内部工具、输入准备与 NB2 拟合核心
#
# 设计底线：Imports 只有 stats / utils。负二项（NB2）回归用
# 自写 Fisher scoring（IRLS 权重 mu/(1+mu/theta)），离散参数
# theta 由轮廓似然 optimize() 给出；预测区间直接取 NB 分布
# 分位数（qnbinom），过散度自动进入区间宽度。不引 MASS /
# forecast，避免「装不上就整层跑不起来」。
# =============================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

.epi_stop <- function(...) stop(sprintf(...), call. = FALSE)

.series_version <- function() {
  tryCatch(as.character(utils::packageVersion("epiSeries")),
           error = function(e) "0.0.0-dev")
}

# 时间列解析：显式指定 > period（契约连续期号）> year > date（按月）。
# 返回 list(kind, labels 唯一有序标签, col)。
.series_time_spec <- function(d, time) {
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
    list(kind = "month", labels = sort(unique(lab)), col = time)
  } else {
    v <- suppressWarnings(as.integer(d[[time]]))
    if (anyNA(v)) .epi_stop("时间列 %s 存在无法解析的取值", time)
    list(kind = "index", labels = sort(unique(v)), col = time)
  }
}

# 统一入口：data.frame、契约 list（含 data）或 epiCore::read_counts()
# 的返回值 -> 按时期加总的序列（count 求和、population 求和）。
.series_prep <- function(x, region = "region", count = "count",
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
    .epi_stop("缺少 %s 列：前瞻预测的人口 offset 需要它", population)
  d[[population]] <- suppressWarnings(as.numeric(d[[population]]))
  if (any(!is.finite(d[[population]]) | d[[population]] <= 0))
    .epi_stop("%s 列必须为正数", population)

  spec <- .series_time_spec(d, time)
  if (length(spec$labels) < 12L)
    .epi_stop("前瞻预测至少需要 12 个时期（当前 %d 个）", length(spec$labels))

  key <- if (spec$kind == "month") format(as.Date(d[[spec$col]]), "%Y-%m")
         else as.integer(d[[spec$col]])
  t_idx <- match(key, spec$labels)
  if (anyNA(t_idx)) .epi_stop("时间列存在未对齐的取值")

  agg <- aggregate(cbind(d[[count]], d[[population]]) ~ t_idx, FUN = sum)
  names(agg) <- c("t", "count", "population")
  agg <- agg[order(agg$t), , drop = FALSE]
  rownames(agg) <- NULL
  agg$tlabel <- as.character(spec$labels[agg$t])

  # 保留按期序号编号的原始行（供滚动回测按「只看过去」截断）
  d$..t <- t_idx

  list(series = agg, spec = spec, regions = length(unique(d[[region]])),
       data = d, region = region, count = count, population = population)
}

# 设计矩阵：截距 + 线性趋势（以首个观测期为 0）+ 调和季节项
# （k = 1..n_harmonics 的 sin/cos，周期 period）。
.series_design <- function(t, n_harmonics = 2L, period = 12L) {
  X <- cbind("(Intercept)" = 1, trend = t - min(t))
  for (k in seq_len(n_harmonics))
    X <- cbind(X,
               sin = sin(2 * pi * k * t / period),
               cos = cos(2 * pi * k * t / period))
  X
}

# NB2 对数似然（给定 theta）：
#   sum(lgamma(y+theta) - lgamma(theta) - lgamma(y+1)
#       + theta*log(theta/(theta+mu)) + y*log(mu/(theta+mu)))
.series_loglik <- function(y, mu, theta) {
  if (!is.finite(theta)) {
    # 泊松极限
    sum(y * log(pmax(mu, 1e-300)) - mu - lgamma(y + 1))
  } else {
    sum(lgamma(y + theta) - lgamma(theta) - lgamma(y + 1) +
          theta * log(theta / (theta + mu)) +
          y * log(pmax(mu, 1e-300) / (theta + mu)))
  }
}

# NB2 Fisher scoring：固定 theta 的 IRLS，
#   W = mu/(1 + mu/theta)，工作响应 z = eta + (y - mu)/mu。
# 返回 list(beta, mu, eta, iterations, converged)。
.series_scoring <- function(X, y, offset, theta, max_iter = 50L,
                            tol = 1e-10) {
  poisson <- !is.finite(theta)
  mu <- pmax(y, 0.5)                     # 初值
  eta <- log(mu) - offset
  converged <- FALSE; it <- 0L; fit <- NULL
  for (k in seq_len(max_iter)) {
    it <- k
    mu_prev <- mu
    if (poisson) w <- mu else w <- mu / (1 + mu / theta)
    z <- eta + (y - mu) / mu
    fit <- lm(z ~ X - 1, weights = w)
    eta <- as.numeric(fit$fitted.values)
    mu <- exp(eta + offset)
    if (any(!is.finite(mu)) || any(mu <= 0))
      .epi_stop("NB 拟合发散：请检查时间列是否单调、计数是否有异常值")
    if (max(abs(mu - mu_prev) / pmax(mu_prev, 1)) < tol) {
      converged <- TRUE; break
    }
  }
  list(beta = coef(fit), mu = mu, eta = eta, iterations = it,
       converged = converged)
}

# 轮廓似然估计 theta：外层 optimize(log theta)，内层 scoring 收敛。
# Pearson 散度 <= 1 时返回 Inf（退化为泊松）。
.series_nb <- function(X, y, offset) {
  fit0 <- .series_scoring(X, y, offset, theta = Inf)
  mu0 <- pmax(fit0$mu, 1e-8)
  phi <- sum((y - mu0)^2 / mu0) / max(1L, length(y) - ncol(X))
  if (!is.finite(phi) || phi <= 1.05) {
    s <- .series_scoring(X, y, offset, theta = Inf)
    return(list(beta = s$beta, mu = s$mu, theta = Inf,
                phi = 1, iterations = s$iterations))
  }
  nll <- function(log_theta) {
    th <- exp(log_theta)
    s <- try(.series_scoring(X, y, offset, theta = th, max_iter = 30L),
             silent = TRUE)
    if (inherits(s, "try-error")) return(1e30)
    -(.series_loglik(y, s$mu, th))
  }
  lo <- optimize(nll, c(-3, 15), tol = 0.05)
  theta <- exp(lo$minimum)
  s <- .series_scoring(X, y, offset, theta = theta)
  # Pearson 散度（NB 口径下应接近 1）
  phi_nb <- sum((y - s$mu)^2 / (s$mu * (1 + s$mu / theta))) /
    max(1L, length(y) - ncol(X))
  list(beta = s$beta, mu = s$mu, theta = theta, phi = phi_nb,
       iterations = s$iterations)
}

# 系数表：beta / se（scoring 权重的协方差）/ RR = exp(beta)。
.series_coef_table <- function(X, y, beta, mu, theta, alpha = 0.05) {
  if (!is.finite(theta)) w <- mu else w <- mu / (1 + mu / theta)
  cov_b <- try(solve(crossprod(X, X * w)) * 1, silent = TRUE)
  se <- if (inherits(cov_b, "try-error")) rep(NA_real_, length(beta))
        else sqrt(diag(cov_b))
  tc <- qt(1 - alpha / 2, max(1L, length(y) - length(beta)))
  data.frame(term = colnames(X), estimate = as.numeric(beta), se = se,
             rr = exp(as.numeric(beta)),
             rr_lo = exp(as.numeric(beta) - tc * se),
             rr_hi = exp(as.numeric(beta) + tc * se),
             stringsAsFactors = FALSE)
}

# 未来期标签：index 型直接续号；month 型按年月推进。
.series_next_labels <- function(spec, h) {
  last <- spec$labels[length(spec$labels)]
  if (spec$kind == "index") {
    as.character(seq(as.numeric(last) + 1L,
                     length.out = h))
  } else {
    y <- as.integer(substr(last, 1, 4))
    m <- as.integer(substr(last, 6, 7))
    out <- character(h)
    for (i in seq_len(h)) {
      m <- m + 1L
      if (m > 12L) { m <- 1L; y <- y + 1L }
      out[i] <- sprintf("%04d-%02d", y, m)
    }
    out
  }
}
