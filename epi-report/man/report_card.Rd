\name{report_card}
\alias{report_card}
\title{内容卡片}
\usage{
report_card(title, content, note = NULL)
}
\arguments{
  \item{title}{卡片标题（会转义）。}
  \item{content}{卡片内部 HTML（调用方保证已转义或有意原样）。}
  \item{note}{卡片底部说明文字（会转义）。}
}
\description{
生成 <section class="card"> 内容卡片。
}
\details{
HTML 字符串。
}
