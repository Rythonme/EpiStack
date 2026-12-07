# =============================================================
# epiCluster / example.R — 自带合成示例与方法表
#
# 5×5 虚构格网、12 个月，左下角三个地区在第 9–11 月注入一片
# 时空聚集（3 倍上抬）。确定性算式，不改变调用方的随机数状态；
# 蒙特卡洛在函数内部用固定种子，保证同一参数返回同一 p 值。
# =============================================================

#' 合成时空聚集示例
#'
#' @param n_side 格网边长，默认 5（25 个虚构地区）
#' @param months 期数，默认 12
#' @param inject 是否注入聚集（FALSE 时返回平滑的零假设数据，用于
#'   演示「没有聚集时扫描不报警」）
#' @return list(data = 契约列结构的 data.frame（含 row / col），
#'   result = inject 时附带的 cluster_scan() 结果)
#' @export
cluster_example <- function(n_side = 5L, months = 12L, inject = TRUE) {
  n_side <- as.integer(n_side)
  months <- as.integer(months)
  if (n_side < 3L) .epi_stop("n_side 至少为 3")
  if (months < 3L) .epi_stop("months 至少为 3")

  g <- expand.grid(col = seq_len(n_side), row = seq_len(n_side),
                   t = seq_len(months), stringsAsFactors = FALSE)
  g$region <- sprintf("R%02d", (g$row - 1L) * n_side + g$col)
  # 确定性抖动，替代随机数：与 space_example 同一口径
  jitter <- (((seq_len(nrow(g)) * 17L) %% 5L) - 2L) / 40
  base <- 8 * (1 + jitter)
  if (isTRUE(inject)) {
    hit <- g$row >= n_side - 1L & g$col <= 2L & g$t > months - 3L
    base[hit] <- base[hit] * 3
  }
  g$count <- as.integer(pmax(1L, round(base)))
  g$population <- 1e4
  g$disease <- "DEMO"
  g$date <- as.Date(sprintf("2024-%02d-01", pmin(g$t, 12L)))
  out <- g[, c("date", "region", "count", "population", "disease",
               "row", "col", "t")]
  out <- out[order(out$region, out$date), , drop = FALSE]
  rownames(out) <- NULL
  res <- NULL
  if (isTRUE(inject))
    res <- cluster_scan(out, time = "t", n_mc = 499L, seed = 20261L,
                        max_zone = n_side * 2L)
  list(data = out, result = res)
}

#' 方法适用范围
#'
#' @return data.frame(method, scope, note)
#' @export
cluster_methods <- function() {
  data.frame(
    method = c("zones", "scan", "monte-carlo"),
    scope = c("候选生成", "统计检验", "显著性"),
    note = c(
      "连通 zone 逐层生长（人口多者优先）；覆盖大小梯度",
      "Kulldorff 泊松 LLR，时间窗 1 期到 max_window 期全扫描",
      "条件多项零假设模拟；(1+#{sim>=obs})/(1+B) 永不报 0"),
    stringsAsFactors = FALSE)
}
