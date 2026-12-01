\name{svg_line}
\alias{svg_line}
\title{折线图（可带基线带上界）}
\usage{
svg_line(x, y, upper = NULL, width = 860, height = 240,
           color = "#2c6fbb", lwd = 2, dots = FALSE,
           margins = c(52, 16, 24, 32), caption = NULL)
}
\arguments{
  \item{x}{横轴标签（日期字符或数值），长度 n。}
  \item{y}{纵轴数值，长度 n。}
  \item{upper}{基线带上界数值，长度 n 或 NULL。}
  \item{width, height}{SVG 画布尺寸。}
  \item{color}{折线颜色。}
  \item{lwd}{折线宽度。}
  \item{dots}{是否在每个数据点画圆点。}
  \item{margins}{四边留白 c(左, 右, 上, 下)。}
  \item{caption}{左下角说明文字；默认取 x 的第一个值。}
}
\description{
生成自包含的内联 SVG 折线图；传入 upper 时叠加浅蓝基线带。
}
\details{
SVG 字符串。
}
