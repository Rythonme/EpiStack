\name{svg_bar}
\alias{svg_bar}
\title{横向条形图}
\usage{
svg_bar(labels, values, top = 15L, width = 560, rowh = 22)
}
\arguments{
  \item{labels}{条形标签。}
  \item{values}{数值。}
  \item{top}{最多显示几条（按数值降序）。}
  \item{width}{SVG 宽度。}
  \item{rowh}{每行动高度。}
}
\description{
按数值降序的横向条形图，适用于地区排名等场景。
}
\details{
SVG 字符串。
}
