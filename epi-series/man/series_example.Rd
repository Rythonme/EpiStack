\name{series_example}
\alias{series_example}
\title{合成前瞻预测示例}
\usage{
series_example(months = 48L, inject = TRUE, fit_periods = NULL)
}
\arguments{
\item{months}{期数，默认 48。}
\item{inject}{是否在最后 3 期注入 2 倍上抬（FALSE 返回平滑的
零假设数据，用于演示「无异常时预测区间全部覆盖」）。}
\item{fit_periods}{用于拟合的期数；NULL 时为全部期数减去注入期
（inject = TRUE 时 45，否则全部）。}
}
\value{
list：data（契约列结构的面板 data.frame，含 date / region / count /
population / disease / t）、surge_start、fit_periods、
result（series_forecast() 结果）、backtest（平滑数据的滚动原点
回测结果）。
}
\description{
12 个地区 × 48 期，确定性基线（温和上升 + 年度季节波动 + 地区
固定偏移 + 短周期小幅锯齿——后者让 NB 的过散度估计有用武之地）；
\code{inject = TRUE} 时在最后 3 期向全体地区注入 2 倍上抬：只用
前 45 期拟合、前瞻 3 期，观测应整体越过 95\% 区间上界。
}
\details{
确定性算式，不改变调用方的随机数状态。短周期锯齿只进方差不进
均值，因此回测的 95\% 覆盖率与 theta 估计都有实义。
}
\examples{
ex <- series_example()
sum(tapply(ex$data$count, ex$data$t, sum)[46:48] > ex$result$forecast$hi)
}
