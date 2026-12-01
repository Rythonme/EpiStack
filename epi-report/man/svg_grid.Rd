\name{svg_grid}
\alias{svg_grid}
\title{格网热力图}
\usage{
svg_grid(region, row, col, value, fmt = "\%.2f", caption = NULL)
}
\arguments{
  \item{region}{地区名。}
  \item{row, col}{格网行列（整数）。}
  \item{value}{填充值（如每万人报告率）。}
  \item{fmt}{格子内数值格式，如 "\%.2f" 或 "\%.2f / 万人"。}
  \item{caption}{底部说明。}
}
\description{
行列格网热力图，颜色深浅映射数值高低；无坐标数据时返回空串。
}
\details{
SVG 字符串。
}
