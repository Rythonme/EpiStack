\name{flow_summary}
\alias{flow_summary}
\title{汇总阶段结果}
\usage{
flow_summary(results)
}
\arguments{
  \item{results}{flow_run_all() 的返回值。}
}
\description{
统计各状态阶段数与总耗时。
}
\value{
列表：total / ran / cached / skipped / failed / elapsed_sec。
}
