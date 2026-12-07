\name{cluster_example}
\alias{cluster_example}
\title{合成时空聚集示例}
\usage{
cluster_example(n_side = 5L, months = 12L, inject = TRUE)
}
\arguments{
\item{n_side}{格网边长，默认 5（25 个虚构地区）。}
\item{months}{期数，默认 12。}
\item{inject}{是否注入聚集；FALSE 返回平滑的零假设数据，用于演示
「没有聚集时扫描不报警」。}
}
\value{
list(data = 契约列结构的 data.frame（含 row / col / t 列），
result = inject 时附带的 cluster_scan() 结果（固定种子）)。
}
\description{
5x5 虚构格网、12 个月，左下角三个地区在第 9-11 月注入一片时空
聚集（3 倍上抬）。确定性算式，不改变调用方的随机数状态；蒙特
卡洛在函数内部用固定种子，同一参数返回同一 p 值。
}
\examples{
ex <- cluster_example()
ex$result
ex0 <- cluster_example(inject = FALSE)   # 零假设数据，不应报警
}
