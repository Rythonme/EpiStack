# =============================================================
# epiReport / chart.R — 内联 SVG 图表原语
#
# 四个函数对应切片里手写的四类图：折线（可带基线带）、横向条形、
# 格网热力、集中曲线。全部返回 SVG 字符串，无外部资源、无 JavaScript。
# 坐标与颜色沿用切片观感；数值按调用方传入，不在本层重算。
# =============================================================

#' 折线图（可带基线带上界）
#'
#' @param x 横轴标签（日期字符或数值），长度 n
#' @param y 纵轴数值，长度 n
#' @param upper 基线带上界数值，长度 n 或 NULL
#' @param width,height SVG 画布尺寸
#' @param color 折线颜色
#' @param lwd 折线宽度
#' @param dots 是否在每个数据点画圆点
#' @param margins 四边留白 c(左,右,上,下)
#' @param caption 左下角说明文字
#' @return SVG 字符串
#' @export
svg_line <- function(x, y, upper = NULL, width = 860, height = 240,
                     color = "#2c6fbb", lwd = 2, dots = FALSE,
                     margins = c(52, 16, 24, 32), caption = NULL) {
  x <- as.character(x)
  y <- as.numeric(y)
  n <- length(y)
  if (n < 2L) return("")
  if (!is.null(upper)) upper <- as.numeric(upper)
  L <- margins[1L]; R <- margins[2L]; T <- margins[3L]; B <- margins[4L]
  ymax <- max(c(y, upper), na.rm = TRUE) * 1.15
  if (!is.finite(ymax) || ymax <= 0) ymax <- 1
  X <- function(i) L + (i - 1L) * (width - L - R) / (n - 1L)
  Y <- function(v) height - B - pmin(v / ymax, 1) * (height - T - B)
  grid <- character(0)
  for (g in seq(0, 1, by = 0.25)) {
    yy <- height - B - g * (height - T - B)
    grid <- c(grid,
      sprintf('<line x1="%.0f" y1="%.1f" x2="%.0f" y2="%.1f" stroke="#e8edf2"/>', L, yy, width - R, yy),
      sprintf('<text x="%.0f" y="%.1f" font-size="11" fill="#8a97a5" text-anchor="end">%.0f</text>',
              L - 8, yy + 4, g * ymax))
  }
  band <- ""
  if (!is.null(upper) && length(upper) == n) {
    poly <- paste0(
      paste(sprintf("%.1f,%.1f", X(seq_len(n)), Y(upper)), collapse = " "), " ",
      paste(sprintf("%.1f,%.1f", X(rev(seq_len(n))), Y(rep(0, n))), collapse = " "))
    band <- sprintf('<polygon points="%s" fill="#dce9f7" fill-opacity="0.8"/>', poly)
  }
  sprintf(paste0(
    '<svg viewBox="0 0 %d %d" width="100%%" height="%d" style="background:#fff;border:1px solid #e3e9f0;border-radius:10px">',
    '%s%s<polyline points="%s" fill="none" stroke="%s" stroke-width="%s"/>%s',
    '<text x="%d" y="%d" font-size="11" fill="#8a97a5">%s</text>',
    '<text x="%d" y="%d" font-size="11" fill="#8a97a5" text-anchor="end">%s</text></svg>'),
    width, height, height, paste(grid, collapse = ""), band,
    paste(sprintf("%.1f,%.1f", X(seq_len(n)), Y(y)), collapse = " "), color, lwd,
    if (dots) paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="%s"/>',
                            X(seq_len(n)), Y(y), color), collapse = "") else "",
    L, height - 9, .report_escape(if (is.null(caption)) x[1L] else caption),
    width - R, height - 9, .report_escape(x[n]))
}

#' 横向条形图（按数值降序，可限量）
#'
#' @param labels 条形标签
#' @param values 数值
#' @param top 最多显示几条
#' @param width SVG 宽度；rowh 每行动高度
#' @return SVG 字符串
#' @export
svg_bar <- function(labels, values, top = 15L, width = 560, rowh = 22) {
  labels <- as.character(labels); values <- as.numeric(values)
  ord <- order(-values)[seq_len(min(top, length(values)))]
  d <- data.frame(label = labels[ord], value = values[ord], stringsAsFactors = FALSE)
  if (!nrow(d)) return("")
  L <- 76; height <- 16 + nrow(d) * rowh
  mx <- max(d$value) * 1.05
  if (!is.finite(mx) || mx <= 0) mx <- 1
  s <- sprintf('<svg viewBox="0 0 %d %d" width="100%%" height="%d" style="background:#fff;border:1px solid #e3e9f0;border-radius:10px">',
               width, height, height)
  for (i in seq_len(nrow(d))) {
    yy <- 12 + (i - 1L) * rowh
    w <- d$value[i] / mx * (width - L - 70)
    s <- paste0(s,
      sprintf('<text x="%d" y="%d" font-size="12" fill="#243447" text-anchor="end">%s</text>',
              L - 8, yy + 14, .report_escape(d$label[i])),
      sprintf('<rect x="%d" y="%d" width="%.1f" height="14" rx="3" fill="#2c7bc9" fill-opacity="%.2f"/>',
              L, yy + 3, w, 0.45 + 0.55 * d$value[i] / mx),
      sprintf('<text x="%.1f" y="%d" font-size="11" fill="#5a6a7e">%.2f</text>',
              L + w + 6, yy + 14, d$value[i]))
  }
  paste0(s, '</svg>')
}

#' 格网热力图
#'
#' @param region 地区名
#' @param row,col 格网行列（整数）
#' @param value 填充值（如每万人报告率）
#' @param fmt 格子内数值格式（如 "%.2f" 或 "%.2f / 万人"）
#' @param caption 底部说明
#' @return SVG 字符串
#' @export
svg_grid <- function(region, row, col, value, fmt = "%.2f", caption = NULL) {
  d <- data.frame(region = as.character(region), row = as.integer(row),
                  col = as.integer(col), value = as.numeric(value),
                  stringsAsFactors = FALSE)
  if (!nrow(d) || anyNA(d$row) || anyNA(d$col)) return("")
  cols <- grDevices::colorRampPalette(c("#E6F1FB", "#185FA5"))(24L)
  mx <- max(d$value, na.rm = TRUE)
  if (!is.finite(mx) || mx <= 0) mx <- 1
  idx <- pmax(1L, pmin(24L, ceiling(d$value / mx * 24L)))
  cw <- 190L; ch <- 62L; gap <- 8L
  nr <- max(d$row); nc <- max(d$col)
  h <- 22L + nr * (ch + gap) + 26L
  s <- sprintf('<svg viewBox="0 0 860 %d" width="100%%" height="%d" style="background:#fff;border:1px solid #e3e9f0;border-radius:10px">', h, h)
  for (i in seq_len(nrow(d))) {
    xx <- 40L + (d$col[i] - 1L) * (cw + gap)
    yy <- 22L + (d$row[i] - 1L) * (ch + gap)
    s <- paste0(s,
      sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="8" fill="%s" stroke="#185FA5" stroke-width="0.5"/>',
              xx, yy, cw, ch, cols[idx[i]]),
      sprintf('<text x="%d" y="%d" font-size="13" font-weight="600" fill="#0c447c">%s</text>',
              xx + 12L, yy + 24L, .report_escape(d$region[i])),
      sprintf('<text x="%d" y="%d" font-size="12" fill="#185fa5">%s</text>',
              xx + 12L, yy + 45L, sprintf(fmt, d$value[i])))
  }
  cap <- if (is.null(caption)) sprintf('%d×%d 格网 · 颜色越深数值越高', nr, nc) else caption
  paste0(s, sprintf('<text x="40" y="%d" font-size="11" fill="#8a97a5">%s</text></svg>',
                    h - 8L, .report_escape(cap)))
}

#' 集中曲线（洛伦兹曲线）
#'
#' @param cum_pop 累计人口份额（含原点 0 或不含均可）
#' @param cum_value 累计结局份额（与 cum_pop 等长）
#' @return SVG 字符串
#' @export
svg_lorenz <- function(cum_pop, cum_value) {
  cp <- as.numeric(cum_pop); cy <- as.numeric(cum_value)
  if (cp[1L] != 0) { cp <- c(0, cp); cy <- c(0, cy) }
  S <- 220; L <- 46; T <- 18
  X <- function(v) L + v * S; Y <- function(v) T + (1 - v) * S
  pts <- paste(sprintf("%.1f,%.1f", X(cp), Y(cy)), collapse = " ")
  sprintf(paste0(
    '<svg viewBox="0 0 300 270" width="300" height="270" style="background:#fff;border:1px solid #e3e9f0;border-radius:10px">',
    '<line x1="%.0f" y1="%.0f" x2="%.0f" y2="%.0f" stroke="#c9d6e4" stroke-dasharray="5 4" stroke-width="1.5"/>',
    '<polyline points="%s" fill="none" stroke="#0f6e56" stroke-width="2.5"/>',
    '%s',
    '<text x="%d" y="%d" font-size="11" fill="#8a97a5">累计人口份额 →</text>',
    '<text x="%d" y="%d" font-size="11" fill="#8a97a5">累计病例份额</text></svg>'),
    X(0), Y(0), X(1), Y(1), pts,
    paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="#0f6e56"/>', X(cp), Y(cy)), collapse = ""),
    L, T + S + 22, 12, T + 8)
}
