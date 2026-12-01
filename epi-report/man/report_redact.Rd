\name{report_redact}
\alias{report_redact}
\title{敏感串脱敏}
\usage{
report_redact(x, patterns, replacement = NULL)
}
\arguments{
  \item{x}{字符向量或 data.frame。}
  \item{patterns}{要匹配的正则向量。}
  \item{replacement}{替换串；默认每个命中替换为等长星号。}
}
\description{
把敏感字符串替换为掩码，供报告分享前脱敏。
}
\details{
对 data.frame 只变换字符列与因子列，数值列保持不变。
}
\value{
与 x 同结构的对象。
}
