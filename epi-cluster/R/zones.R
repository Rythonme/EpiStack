# =============================================================
# epiCluster / zones.R — 连通 zone 的确定性生长
#
# Kulldorff 扫描用「从每个圆心按距离排序的圆形窗口」；图上等价物
# 是：从每个种子地区出发，反复把「与当前 zone 相邻」的地区加进来，
# 直到达到上限。每次扩展取人口最多的候选（确定性，可复现），
# 平局按地区名字典序。zone 只存嵌套序列的每一层，数量 = n × max_zone。
# =============================================================

#' 生成连通扫描 zone
#'
#' 从每个种子地区出发，沿邻接关系逐层生长连通子集；每层是一个候选
#' 聚集区。扩展候选按人口从多到少选取（order = "population"），或按
#' 地区名字典序（order = "name"），保证结果确定性、可复现。
#'
#' @param W 0/1 或已行标准化的权重矩阵（结构必须对称），地区名一致
#' @param max_zone 单个 zone 最多覆盖的地区数；默认地区数的一半（至少 2）
#' @param order 扩展候选的排序依据："population"（默认，人口多者优先）
#'   或 "name"
#' @return 类 `epi_cluster_zones` 的列表：zones（每项为地区名向量）、
#'   W（0/1 邻接）、pop（各地区人口，若提供）、regions / settings / meta
#' @export
cluster_zones <- function(W, pop = NULL, max_zone = NULL,
                          order = c("population", "name")) {
  order <- match.arg(order)
  if (!is.matrix(W) || nrow(W) != ncol(W))
    .epi_stop("W 必须是方阵")
  n <- nrow(W)
  if (n < 5L) .epi_stop("时空扫描至少需要 5 个地区，当前 %d 个", n)
  regs <- rownames(W)
  if (is.null(regs) || is.null(colnames(W)) || !identical(regs, colnames(W)))
    .epi_stop("W 必须有地区名，且 rownames 与 colnames 一致")
  A <- (W > 0) * 1L
  diag(A) <- 0L
  if (any(is.na(A))) .epi_stop("W 含缺失值")
  if (!isTRUE(all.equal(A, t(A), check.attributes = FALSE)))
    .epi_stop("W 的邻接结构不对称，无法生长连通 zone")
  iso <- regs[rowSums(A) == 0L]
  if (length(iso))
    .epi_stop("存在孤立地区，无法纳入任何连通 zone：%s",
              paste(iso, collapse = ", "))

  if (!is.null(pop)) {
    pop <- as.numeric(pop)
    if (length(pop) != n || anyNA(pop) || any(pop <= 0))
      .epi_stop("pop 必须是与 W 地区一一对应的正数向量")
    names(pop) <- regs
  }

  if (is.null(max_zone)) max_zone <- max(2L, floor(n / 2L))
  max_zone <- as.integer(max_zone)
  if (max_zone < 1L) .epi_stop("max_zone 至少为 1")
  max_zone <- min(max_zone, n)

  rank_key <- if (!is.null(pop) && identical(order, "population")) {
    function(v) { # 候选里人口最多者优先；平局按名字
      o <- order(-pop[v], v); v[o[1L]]
    }
  } else {
    function(v) sort(v)[1L]
  }

  zones <- vector("list", n * max_zone)
  seeds <- character(n * max_zone)
  k <- 0L
  for (s in regs) {
    zone <- s
    k <- k + 1L; zones[[k]] <- zone; seeds[k] <- s
    while (length(zone) < max_zone) {
      cand <- unique(unlist(apply(A[zone, , drop = FALSE], 1L,
                                  function(r) regs[r == 1L])))
      cand <- setdiff(cand, zone)
      if (!length(cand)) break
      nxt <- rank_key(cand)
      zone <- c(zone, nxt)
      k <- k + 1L; zones[[k]] <- zone; seeds[k] <- s
    }
  }
  # 长度不足时（图偏小提前收尾）裁掉空槽位
  keep <- vapply(zones, function(z) !is.null(z) && length(z) > 0L, logical(1))
  zones <- zones[keep]; seeds <- seeds[keep]

  out <- structure(
    list(zones = zones, seeds = seeds, W = A,
         pop = pop, regions = regs,
         settings = list(max_zone = max_zone, order = order),
         meta = list(package = "epiCluster", version = .cluster_version(),
                     n_zones = length(zones))),
    class = "epi_cluster_zones")
  out
}

#' @export
print.epi_cluster_zones <- function(x, ...) {
  n <- length(x$regions)
  cat(sprintf("epiCluster 扫描 zone： %d 个地区 × 上限 %d → %d 个候选 zone\n",
              n, x$settings$max_zone, length(x$zones)))
  cat(sprintf("  生长顺序：%s；邻接结构 %d 条边\n",
              x$settings$order, sum(x$W) / 2L))
  top <- utils::head(x$zones[order(-vapply(x$zones, length, integer(1)))], 3L)
  for (z in top)
    cat(sprintf("  最大层示例（%d 地区）：%s%s\n", length(z),
                paste(utils::head(z, 5L), collapse = ", "),
                if (length(z) > 5L) " ..." else ""))
  invisible(x)
}
