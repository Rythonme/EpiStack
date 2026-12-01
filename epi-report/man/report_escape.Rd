\name{report_escape}
\alias{report_escape}
\title{HTML 转义}
\usage{
report_escape(x)
}
\arguments{
  \item{x}{字符向量。}
}
\description{
转义 &、<、>、引号，防止拼接 HTML 时被注入或破坏结构。
}
\details{
转义后的字符向量。
}
