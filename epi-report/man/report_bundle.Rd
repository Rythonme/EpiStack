\name{report_bundle}
\alias{report_bundle}
\title{汇编各层结果为报告数据}
\usage{
report_bundle(title, kpis = NULL, stages = NULL, sections = NULL,
                privacy = NULL)
}
\arguments{
  \item{title}{报告标题。}
  \item{kpis}{命名 list(value, label, tone)。}
  \item{stages}{阶段卡（字符或 list(name, detail)）。}
  \item{sections}{命名 list，元素为 list(title, html, note)。}
  \item{privacy}{隐私声明文本。}
}
\description{
把切片/面板算好的结果归拢成结构化清单，供 report_bundle_page() 装配。不重算任何指标，只做校验与整理。
}
\value{
类 \code{epi_bundle} 的 list。
}
