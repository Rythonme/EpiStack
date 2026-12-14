\name{series_forecast}
\alias{series_forecast}
\alias{print.epi_series_forecast}
\title{负二项前瞻预测}
\usage{
series_forecast(x, horizon = 3L, period = 12L, n_harmonics = 2L,
                level = 0.95, time = NULL, alpha = 0.05,
                region = "region", count = "count",
                population = "population")

\method{print}{epi_series_forecast}(x, ...)
}
\arguments{
\item{x}{契约表 data.frame（多地区时自动按时期加总），或
\code{epiCore::read_counts()} 的返回值。}
\item{horizon}{向前预测的期数，默认 3。}
\item{period}{季节周期（期），默认 12（月度数据）。}
\item{n_harmonics}{调和阶数，默认 2。}
\item{level}{预测区间置信水平，默认 0.95（结果同时附 80\% 区间）。}
\item{time}{时间列名；默认依次取 period / year / date（date 按月）。}
\item{alpha}{系数表置信水平，默认 0.05。}
\item{region, count, population}{列名映射。}
\item{...}{print 方法的透传参数。}
}
\value{
类 \code{epi_series_forecast} 的列表：forecast（data.frame：t /
tlabel / mean / lo80 / hi80 / lo / hi）、coefs（趋势与季节项系数表）、
theta（NB 离散参数，散度 <= 1 时为 Inf）、dispersion（Pearson 散度）、
series（历史观测与拟合值）、settings、meta。
}
\description{
在契约计数序列上拟合 NB2 回归（对数尺度：线性趋势 + 调和季节项 +
人口 offset），向前预测 horizon 期并给出预测区间。
}
\details{
NB2 用自写 Fisher scoring（IRLS 权重 mu / (1 + mu/theta)）拟合，
离散参数 theta 由轮廓似然 \code{optimize()} 给出；点预测 = NB 均值，
预测区间取负二项分布分位数（\code{qnbinom}）与正态近似取包络，
过散度自动进入区间宽度。Pearson 散度 <= 1 时 theta = Inf，
退化为泊松。未来期设计矩阵与历史共用同一趋势中心与谐波相位，
人口 offset 取最近一期。
}
\examples{
ex <- series_example()
ex$result                      # 前 45 期拟合，前瞻 3 期
head(ex$result$forecast)
}
