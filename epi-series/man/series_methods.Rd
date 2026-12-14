\name{series_methods}
\alias{series_methods}
\title{方法适用范围}
\usage{
series_methods()
}
\value{
data.frame(method, scope, note)：forecast（向前点预测与区间）、
backtest（先回测再可信）、nb-dispersion（过散度体检）三行速查表。
}
\description{
一页速查：epiSeries 提供的三项能力各自回答什么问题。
}
\examples{
series_methods()
}
