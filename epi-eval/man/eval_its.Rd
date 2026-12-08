\name{eval_its}
\alias{eval_its}
\alias{print.epi_eval_its}
\title{中断时间序列（ITS）}
\usage{
eval_its(x, intervention, time = NULL, seasonal = FALSE,
         alpha = 0.05, region = "region", count = "count",
         population = "population")

\method{print}{epi_eval_its}(x, ...)
}
\arguments{
\item{x}{契约表 data.frame（多地区时自动按时期加总），或
\code{epiCore::read_counts()} 的返回值。}
\item{intervention}{干预时点：时间列中的一个取值（期号或
"YYYY-MM"），或 Date。}
\item{time}{时间列名；默认依次取 period / year / date（date 按月）。}
\item{seasonal}{是否加入两阶调和季节项（sin/cos，周期 12 期）。}
\item{alpha}{显著性水平，默认 0.05。}
\item{region, count, population}{列名映射。}
\item{...}{print 方法的透传参数。}
}
\value{
类 \code{epi_eval_its} 的列表：coefs（干预前趋势 / 水平变化 /
斜率变化三项效应表，含 RR 与 95\% CI）、fit（glm 对象）、
series（观测与拟合值）、settings、meta。
}
\description{
在按时期加总的计数序列上拟合分段准泊松模型，回答「干预之后计数
发生了多大的水平变化与趋势变化」：干预前趋势、干预首期水平跳变、
干预后斜率改变三项都给出率比与置信区间。
}
\details{
模型为 \code{count ~ t + post + t:post + offset(log(pop))}，系数取
指数即率比 RR。过散度由准泊松尺度参数吸收；95\% CI 用残差自由度的
t 分位构造。要求干预前至少 6 期、干预后至少 3 期；季节项需要
至少 24 期。
}
\examples{
ex <- eval_example()
ex$result_its                  # 水平变化 RR ≈ 1.40
head(ex$result_its$coefs)
}
