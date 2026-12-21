\name{surv_standardize}
\alias{surv_standardize}
\alias{print.epi_surv_asr}
\title{直接法年龄标化率（ASR）}
\description{
对每个地区计算直接法年龄标化率及 Wald 区间：
\eqn{ASR = \sum_i w_i c_i / n_i}，方差用 delta 法
\eqn{Var = \sum_i w_i^2 c_i / n_i^2}（各年龄组计数独立 Poisson）。
}
\usage{
surv_standardize(x, std = "segi1960", weights = NULL,
                 per = 100000, level = 0.95)
}
\arguments{
  \item{x}{契约对象（\code{read_counts(..., by_age = TRUE)}）或
  含 region / age / count / population 的 data.frame。}
  \item{std}{标准人口名称，内置 \code{"segi1960"}；与 weights 二选一。}
  \item{weights}{自定义标准权重 data.frame（age / weight），优先于 std；
  须覆盖数据中出现的全部年龄组。}
  \item{per}{结果缩放基数，默认 100000（每十万人）。}
  \item{level}{区间置信水平，默认 0.95。}
}
\value{
list（\code{epi_surv_asr} 类）：\code{$table}（逐地区 cases / population /
crude / asr / lo / hi）、\code{$weights}（实际使用的标准权重）、
\code{$meta}。
}
\examples{
\dontrun{
ex <- surv_example()
ex$asr                       # 老年结构地区粗率约 2 倍，ASR 归一
}
}
