\name{eval_did}
\alias{eval_did}
\alias{print.epi_eval_did}
\title{双重差分（DiD）}
\usage{
eval_did(x, treated, intervention_time, time = NULL,
         alpha = 0.05, region = "region", count = "count",
         population = "population")

\method{print}{epi_eval_did}(x, ...)
}
\arguments{
\item{x}{契约表 data.frame（地区 × 时期面板），或
\code{epiCore::read_counts()} 的返回值。}
\item{treated}{处理组：地区名向量，或数据中的 0/1 列名。}
\item{intervention_time}{干预时点：时间列中的一个取值（期号或
"YYYY-MM"），或 Date。}
\item{time}{时间列名；默认依次取 period / year / date（date 按月）。}
\item{alpha}{显著性水平，默认 0.05。}
\item{region, count, population}{列名映射。}
\item{...}{print 方法的透传参数。}
}
\value{
类 \code{epi_eval_did} 的列表：effect（处理后相对抬升的率比与
CI）、pre_trend（平行趋势检验：estimate / p_value / parallel）、
group_period（处理组与对照组逐期率）、fit、treated_regions、
settings、meta。
}
\description{
在地区 × 时期计数面板上拟合双向固定效应准泊松模型，估计「处理组
相对对照组在干预后的率比变化」，并附干预前平行趋势检验。
}
\details{
模型为 \code{count ~ treated_post + factor(region) + factor(t) +
offset(log(pop))}：地区固定效应吸收基线差异，时期固定效应吸收
全市共同冲击，\code{treated_post} 的率比即政策效应。平行趋势检验
只用干预前数据拟合 treat:trend 交互，\code{p >= alpha} 时
\code{pre_trend$parallel} 为 TRUE；拒绝平行时打印会明确提示
「慎读效应」。
}
\examples{
ex <- eval_example()
ex$result_did                  # 处理后 RR ≈ 1.46，平行趋势不拒绝
ex$result_did$pre_trend$p_value
}
