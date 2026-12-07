# =============================================================
# epiCluster / scan.R — Kulldorff 泊松时空扫描
#
# 零假设（比例风险）：每地区-时期的期望计数 E_zt = C · p_z · p_t，
# 其中 p_z = 地区人口占比，p_t = 该时期全国计数占比；整表随机化
# 用一个多项分布近似（条件于总计数 C）。
# 统计量：窗口似然比 LLR = O·log(O/E) + (C-O)·log((C-O)/(C-E))，
# 只在 O≠E 且窗口外计数 > 0 时非零；p 值与观测最大 LLR 的蒙特
# 卡洛分布比较（(1+#{sim>=obs})/(1+B)，永不报 0）。
# =============================================================

# 一次算出全部 zone × 时间窗的 O / E / LLR 矩阵（向量化核心）
.cluster_llr <- function(M, Zmat, TWin, pop, high_only = TRUE) {
  C <- sum(M)
  Ct <- colSums(M)                                   # 每时期总计数
  pz <- as.vector(crossprod(Zmat, pop)) / sum(pop)   # zone 人口占比
  pt <- as.vector(crossprod(TWin, Ct)) / C           # 时间窗计数占比
  E <- C * outer(pz, pt)
  O <- crossprod(Zmat, M %*% TWin)                   # zone × 窗口观测
  CmO <- C - O
  ok <- if (isTRUE(high_only)) (O > E) else (O != E)
  ok <- ok & (CmO > 0) & (C > E) & (E > 0)
  llr <- matrix(0, nrow(O), ncol(O))
  llr[ok] <- O[ok] * log(O[ok] / E[ok]) + CmO[ok] * log(CmO[ok] / (C - E[ok]))
  list(O = O, E = E, llr = llr, pz = pz, pt = pt)
}

# 蒙特卡洛：条件于总计数 C 的多项模拟，返回每次模拟的最大 LLR
.cluster_mc <- function(M, Zmat, TWin, pop, n_mc = 999L, seed = NULL,
                        high_only = TRUE) {
  n_mc <- as.integer(n_mc)
  if (n_mc < 1L) .epi_stop("n_mc 至少为 1")
  C <- sum(M)
  pv <- as.vector(outer(pop, colSums(M)))
  pv <- pv / sum(pv)
  nR <- nrow(M); nT <- ncol(M)
  if (!is.null(seed)) set.seed(as.integer(seed))
  out <- numeric(n_mc)
  for (b in seq_len(n_mc)) {
    Ms <- matrix(stats::rmultinom(1L, C, pv), nrow = nR, ncol = nT)
    out[b] <- max(.cluster_llr(Ms, Zmat, TWin, pop,
                               high_only = high_only)$llr)
  }
  out
}

#' 泊松时空扫描（一站式入口）
#'
#' 在地区 × 时期计数表上运行 Kulldorff 泊松时空扫描：连通 zone ×
#' 连续时间窗全部候选做似然比排序，最大者为主聚集，随后按「无重叠
#' 时空单元」贪心取次级聚集；p 值由蒙特卡洛零假设分布给出。
#'
#' @param x 契约表 data.frame，或 `epiCore::read_counts()` 的返回值
#' @param W 权重矩阵（只用其 0/1 邻接结构）；x 是契约时可省略
#' @param zones `cluster_zones()` 的返回值；缺省时按 W / geo 自动生长
#' @param time 时间列名；默认取 period（契约连续期号），退而 year
#' @param max_window 时间窗最大跨度（期）；默认时期数的一半
#' @param max_zone 单 zone 地区数上限；默认地区数的一半
#' @param n_mc 蒙特卡洛模拟次数，默认 999
#' @param seed 随机种子；非 NULL 时 p 值可复现
#' @param alpha 显著性水平，默认 0.05
#' @param top 报告的（无重叠）聚集上限，默认 5
#' @param high_only 是否只找高值聚集（默认 TRUE；FALSE 同时找低值）
#' @return 类 `epi_cluster` 的列表：clusters（data.frame）、zones、
#'   M / pop / periods / regions（对齐后的矩阵）、mc（模拟最大 LLR）、
#'   settings / meta
#' @export
cluster_scan <- function(x, W = NULL, zones = NULL, time = NULL,
                         max_window = NULL, max_zone = NULL,
                         n_mc = 999L, seed = NULL, alpha = 0.05,
                         top = 5L, high_only = TRUE,
                         region = "region", count = "count",
                         population = "population") {
  t0 <- Sys.time()
  p <- .cluster_prepare(x, region = region, count = count,
                        population = population, time = time)
  M <- p$M; pop <- p$pop
  if (!is.null(zones)) {
    if (!inherits(zones, "epi_cluster_zones"))
      .epi_stop("zones 必须是 cluster_zones() 的返回值")
    if (!identical(zones$regions, p$regions))
      .epi_stop("zones 的地区与数据不一致（%d 对 %d）",
                length(zones$regions), length(p$regions))
  } else {
    W <- W %||% p$W
    if (is.null(W) && !is.null(p$geo)) W <- .cluster_grid_weights(p$geo)
    if (is.null(W)) .epi_stop("没有邻接结构：传 W、zones，或用契约的 geo 表")
    zones <- cluster_zones(W, pop = pop, max_zone = max_zone)
  }
  Zmat <- vapply(zones$zones,
                 function(z) as.numeric(p$regions %in% z),
                 numeric(length(p$regions)))   # 地区 × zone（vapply 按列绑定）
  dimnames(Zmat) <- list(p$regions, paste0("z", seq_along(zones$zones)))

  nT <- ncol(M)
  if (is.null(max_window)) max_window <- max(1L, floor(nT / 2L))
  max_window <- min(as.integer(max_window), nT)
  if (max_window < 1L) .epi_stop("max_window 至少为 1")
  win <- list(); w_s <- integer(0); w_e <- integer(0)
  for (L in seq_len(max_window))
    for (s in seq_len(nT - L + 1L)) {
      w_s <- c(w_s, s); w_e <- c(w_e, s + L - 1L)
    }
  TWin <- vapply(seq_along(w_s), function(i)
    as.numeric(seq_len(nT) >= w_s[i] & seq_len(nT) <= w_e[i]),
    numeric(nT))                                   # 时期 × 时间窗（按列绑定）
  dimnames(TWin) <- list(colnames(M), paste0("w", seq_along(w_s)))

  lr <- .cluster_llr(M, Zmat, TWin, pop, high_only = high_only)
  mc <- .cluster_mc(M, Zmat, TWin, pop, n_mc = n_mc, seed = seed,
                    high_only = high_only)

  # 贪心挑选无重叠（时空单元不相交）的候选，按 LLR 从大到小
  nr <- nrow(lr$llr); nc <- ncol(lr$llr)
  ord <- order(lr$llr, decreasing = TRUE)
  picked <- list(); i <- 1L; rank <- 0L
  while (rank < min(as.integer(top), length(ord)) && i <= length(ord)) {
    zi <- ((ord[i] - 1L) %% nr) + 1L     # 行 = zone（列主序还原）
    wi <- ((ord[i] - 1L) %/% nr) + 1L    # 列 = 时间窗
    if (lr$llr[zi, wi] <= 0) break
    zr <- zones$zones[[zi]]
    wr <- seq(w_s[wi], w_e[wi])
    clash <- FALSE
    for (cl in picked) {
      if (length(intersect(cl$regions, zr)) &&
          length(intersect(cl$periods, wr))) { clash <- TRUE; break }
    }
    if (!clash) {
      rank <- rank + 1L
      picked[[rank]] <- list(zi = zi, wi = wi, regions = zr,
                             periods = wr,
                             idx = ord[i])
    }
    i <- i + 1L
  }

  n_mc <- length(mc)
  pval <- function(v) (1 + sum(mc >= v)) / (n_mc + 1)
  clusters <- if (length(picked)) {
    data.frame(
      rank = seq_along(picked),
      regions = vapply(picked, function(z) paste(z$regions, collapse = ","), ""),
      n_regions = vapply(picked, function(z) length(z$regions), integer(1)),
      t_start = p$periods[vapply(picked, function(z) z$periods[1L], integer(1))],
      t_end = p$periods[vapply(picked, function(z) z$periods[length(z$periods)], integer(1))],
      n_periods = vapply(picked, function(z) length(z$periods), integer(1)),
      observed = as.numeric(lr$O)[vapply(picked, `[[`, integer(1), "idx")],
      expected = as.numeric(lr$E)[vapply(picked, `[[`, integer(1), "idx")],
      llr = as.numeric(lr$llr)[vapply(picked, `[[`, integer(1), "idx")],
      stringsAsFactors = FALSE)
  } else {
    data.frame(rank = integer(0), regions = character(0),
               n_regions = integer(0), t_start = integer(0),
               t_end = integer(0), n_periods = integer(0),
               observed = numeric(0), expected = numeric(0),
               llr = numeric(0), stringsAsFactors = FALSE)
  }
  if (nrow(clusters)) {
    clusters$ratio <- round(clusters$observed / clusters$expected, 3)
    clusters$p_value <- vapply(clusters$llr, pval, numeric(1))
    clusters$significant <- clusters$p_value < alpha
  }

  out <- structure(
    list(clusters = clusters, zones = zones,
         M = M, pop = pop, periods = p$periods, regions = p$regions,
         mc = mc,
         settings = list(n_mc = n_mc, seed = seed, alpha = alpha,
                         max_window = max_window,
                         high_only = isTRUE(high_only),
                         time_col = p$time_col, top = as.integer(top)),
         meta = list(package = "epiCluster", version = .cluster_version(),
                     total_counts = sum(M), elapsed_sec =
                       as.numeric(difftime(Sys.time(), t0, units = "secs")))),
    class = "epi_cluster")
  out
}

#' @export
print.epi_cluster <- function(x, ...) {
  cat(sprintf("epiCluster 时空扫描 ｜ %d 地区 × %d 时期 ｜ 总计数 %d ｜ 蒙特卡洛 %d 次\n",
              length(x$regions), length(x$periods), x$meta$total_counts,
              x$settings$n_mc))
  if (!nrow(x$clusters)) {
    cat("  未检出 LLR > 0 的候选聚集\n")
    return(invisible(x))
  }
  cat(sprintf("  排名  地区数  时间窗               O/E     LLR     p\n"))
  for (i in seq_len(min(3L, nrow(x$clusters)))) {
    r <- x$clusters[i, ]
    cat(sprintf("  %d     %2d      %s–%s (%d 期)  %s   %s  %s\n",
                r$rank, r$n_regions, r$t_start, r$t_end, r$n_periods,
                formatC(r$ratio, format = "f", digits = 2),
                formatC(r$llr, format = "f", digits = 1),
                formatC(r$p_value, format = "f", digits = 3)))
  }
  if (nrow(x$clusters) > 3L)
    cat(sprintf("  ... 另有 %d 个次级候选（详见 $clusters）\n",
                nrow(x$clusters) - 3L))
  invisible(x)
}
