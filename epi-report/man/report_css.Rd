\name{report_css}
\alias{report_css}
\title{内置 CSS 主题}
\usage{
report_css(theme = c("default", "compact"))
}
\arguments{
  \item{theme}{"default"（端到端综合报告）或 "compact"（面板/单页分析单，带警示条样式）。}
}
\description{
返回可直接嵌入 <style> 的 CSS 字符串。两套主题分别对应切片与面板报告的观感。
}
\details{
CSS 字符串。
}
