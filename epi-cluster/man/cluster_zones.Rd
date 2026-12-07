\name{cluster_zones}
\alias{cluster_zones}
\alias{print.epi_cluster_zones}
\title{生成连通扫描 zone}
\usage{
cluster_zones(W, pop = NULL, max_zone = NULL, order = c("population", "name"))

\\method{print}{epi_cluster_zones}(x, ...)
}
\arguments{
\item{W}{0/1 或已行标准化的权重矩阵（只用其邻接结构），地区名一致。}
\item{pop}{可选：各地区人口向量（与 W 地区一一对应），用于按人口排序生长。}
\item{max_zone}{单个 zone 最多覆盖的地区数；默认地区数的一半（至少 2）。}
\item{order}{扩展候选的排序依据："population"（默认，人口多者优先）或 "name"。}
\item{x}{print 方法中为 cluster_zones() 的返回值。}
\item{...}{print 方法的透传参数。}
}
\value{
类 \code{epi_cluster_zones} 的列表：zones（每项为地区名向量）、
W（0/1 邻接）、pop、regions、settings、meta。
}
\description{
从每个种子地区出发，沿邻接关系逐层生长连通子集；每层是一个候选
聚集区。扩展候选按人口从多到少选取（order = "population"），或按
地区名字典序（order = "name"），保证结果确定性、可复现。这是
Kulldorff 圆形窗口在图上的等价物。
}
\examples{
ex <- cluster_example()
length(ex$result$zones$zones)   # 扫描内部自动生长的候选 zone 数
}
