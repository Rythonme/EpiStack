\name{surv_indirect}
\alias{surv_indirect}
\alias{print.epi_surv_smr}
\title{间接法年龄标化（SMR）}
\description{
以参照年龄别率计算各地区期望数与 SMR：
\eqn{E = \sum_i n_i \lambda_i}，\eqn{SMR = D / E}，
区间用精确 Poisson（\code{stats::poisson.test}）。
参照率可由参照数据（如未干预 / 低风险地区）现场估计。
}
\usage{
surv_indirect(x, ref_rates = NULL, ref = NULL, level = 0.95)
}
\arguments{
  \item{x}{契约对象（\code{read_counts(..., by_age = TRUE)}）或
  含 region / age / count / population 的 data.frame。}
  \item{ref_rates}{data.frame（age / rate），参照年龄别率（每人）。}
  \item{ref}{参照数据长表，与 x 同构；与 ref_rates 二选一，ref 优先。}
  \item{level}{区间置信水平，默认 0.95。}
}
\value{
list（\code{epi_surv_smr} 类）：\code{$table}（逐地区 observed /
expected / smr / lo / hi / flag）、\code{$ref_rates}（实际使用的参照率）、
\code{$meta}。flag 取值：高于参照 / 低于参照 / 与参照相容 / 无期望数。
}
\examples{
\dontrun{
ex <- surv_example()
ex$smr                       # 注入区 SMR ≈ 1.5，未注入区与参照相容
}
}
