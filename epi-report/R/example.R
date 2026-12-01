# =============================================================
# epiReport / example.R — 自带合成示例与方法表
# =============================================================

#' 合成报告数据
#'
#' 8 地区 × 12 期虚构计数与基线带，确定性生成，不调用随机数。
#' 用于演示折线、条形、格网、集中曲线四类图与完整报告装配。
#'
#' @return list(counts, band, grid, lorenz)
#' @export
report_example <- function() {
  region <- sprintf("R%02d", 1:8)
  period <- 1:12
  counts <- expand.grid(period = period, region = region, stringsAsFactors = FALSE)
  counts$count <- as.integer(20 + 12 * sin(2 * pi * (counts$period - 3) / 12) +
                               2 * as.integer(sub("R", "", counts$region)))
  counts$count <- pmax(1L, counts$count)
  band <- data.frame(period = period,
                     upper = 20 + 12 * sin(2 * pi * (period - 3) / 12) + 16,
                     stringsAsFactors = FALSE)
  grid <- data.frame(region = region,
                     row = rep(1:2, each = 4L), col = rep(1:4, times = 2L),
                     value = c(3.2, 4.1, 2.8, 5.6, 6.3, 4.8, 3.9, 7.1),
                     stringsAsFactors = FALSE)
  lorenz <- data.frame(cum_pop = c(0, 0.25, 0.50, 0.75, 1),
                       cum_value = c(0, 0.10, 0.28, 0.55, 1),
                       stringsAsFactors = FALSE)
  list(counts = counts, band = band, grid = grid, lorenz = lorenz)
}

#' 方法适用范围
#'
#' @return data.frame(method, scope, note)
#' @export
report_methods <- function() {
  data.frame(
    method = c("svg_line", "svg_bar", "svg_grid", "svg_lorenz", "report_redact"),
    scope = c("时序", "排序", "空间", "不平等", "隐私"),
    note = c(
      "折线 + 可选基线带上界，横轴为日期或期号",
      "按数值降序的横向条形，可限量展示前 N 条",
      "行列格网热力，颜色深浅映射数值高低",
      "人口累计份额对结局累计份额的集中曲线",
      "正则匹配敏感串并替换为掩码，供分享前脱敏"
    ),
    stringsAsFactors = FALSE
  )
}
