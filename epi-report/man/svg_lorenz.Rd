\name{svg_lorenz}
\alias{svg_lorenz}
\title{集中曲线}
\usage{
svg_lorenz(cum_pop, cum_value)
}
\arguments{
  \item{cum_pop}{累计人口份额（含原点 0 或不含均可）。}
  \item{cum_value}{累计结局份额，与 cum_pop 等长。}
}
\description{
人口累计份额对结局累计份额的集中曲线，含完全平等对角虚线。
}
\details{
SVG 字符串。
}
