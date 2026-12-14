\name{series_backtest}
\alias{series_backtest}
\alias{print.epi_series_backtest}
\title{滚动原点回测}
\usage{
series_backtest(x, n_test = 6L, horizon = 1L, period = 12L,
                n_harmonics = 2L, level = 0.95, time = NULL,
                region = "region", count = "count",
                population = "population")

\method{print}{epi_series_backtest}(x, ...)
}
\arguments{
\item{x}{契约表 data.frame 或 \code{epiCore::read_counts()} 的返回值。}
\item{n_test}{参与回测的末尾原点数，默认 6。}
\item{horizon}{每个原点向前预测的期数，默认 1。}
\item{period}{季节周期（期），默认 12。}
\item{n_harmonics}{调和阶数，默认 2。}
\item{level}{区间置信水平，默认 0.95（结果同时附 80\% 覆盖率）。}
\item{time, region, count, population}{列名映射。}
\item{...}{print 方法的透传参数。}
}
\value{
类 \code{epi_series_backtest} 的列表：results（逐原点 data.frame：
origin / tlabel / actual / forecast / 区间）、metrics（MAE / RMSE /
MAPE / coverage80 / coverage95 / bias）、settings、meta。
}
\description{
对序列尾部的 n_test 个原点逐个重演「只用过去数据拟合、向前预测
horizon 期」的流程，汇总误差与区间覆盖率，供在信任点预测之前
评估模型。
}
\details{
每个原点的训练数据都必须完整走一遍 NB2 拟合与外推；覆盖率按
逐原点的真实观测是否落入预测区间计算。纯 base R，48 期序列
数十个原点秒级完成。
}
\examples{
ex <- series_example(inject = FALSE)
ex$backtest                    # 平滑数据的滚动原点回测
ex$backtest$metrics$coverage95
}
