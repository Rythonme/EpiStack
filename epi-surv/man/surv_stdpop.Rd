\name{surv_stdpop}
\alias{surv_stdpop}
\alias{print.epi_surv_stdpop}
\title{标准人口权重}
\description{
返回标准人口权重表。内置 Segi(1960) 世界标准（18 个五岁组，
每千人权重合计恰为 100）；自定义分组时传 \code{weights}。
}
\usage{
surv_stdpop(std = "segi1960", scale = c("per1000", "proportion"),
            weights = NULL)
}
\arguments{
  \item{std}{标准人口名称，当前内置 \code{"segi1960"}。}
  \item{scale}{输出口径：\code{"per1000"}（每千人，原值）或
  \code{"proportion"}（归一比例，和为 1）。}
  \item{weights}{自定义权重 data.frame（age / weight 两列），优先于 std。}
}
\value{
data.frame（\code{epi_surv_stdpop} 类）：age / weight。
}
\examples{
\dontrun{
surv_stdpop()                        # Segi(1960) 世界标准，每千人
surv_stdpop(scale = "proportion")    # 归一比例
surv_stdpop(weights = data.frame(age = c("0-14", "60+"), weight = c(2, 1)))
}
}
