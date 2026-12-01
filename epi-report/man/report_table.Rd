\name{report_table}
\alias{report_table}
\title{表格 HTML 行}
\usage{
report_table(x, cols = names(x), headers = cols, digits = 3L,
               escape = TRUE)
}
\arguments{
  \item{x}{data.frame。}
  \item{cols}{要输出的列名。}
  \item{headers}{表头，与 cols 等长。}
  \item{digits}{数字列保留小数位。}
  \item{escape}{是否对字符转义，默认 TRUE。}
}
\description{
把 data.frame 渲染为 <thead> + <tbody> 片段。
}
\details{
HTML 字符串。
}
