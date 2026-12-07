\name{cluster_scan}
\alias{cluster_scan}
\alias{print.epi_cluster}
\title{泊松时空扫描（一站式入口）}
\usage{
cluster_scan(x, W = NULL, zones = NULL, time = NULL,
             max_window = NULL, max_zone = NULL,
             n_mc = 999L, seed = NULL, alpha = 0.05,
             top = 5L, high_only = TRUE,
             region = "region", count = "count", population = "population")

\\method{print}{epi_cluster}(x, ...)
}
\arguments{
\item{x}{契约表 data.frame，或 \code{epiCore::read_counts()} 的返回值。}
\item{W}{权重矩阵（只用其 0/1 邻接结构）；x 是契约时可省略。}
\item{zones}{\code{cluster_zones()} 的返回值；缺省时按 W / geo 自动生长。}
\item{time}{时间列名；默认取 period（契约连续期号），退而 year。}
\item{max_window}{时间窗最大跨度（期）；默认时期数的一半。}
\item{max_zone}{单 zone 地区数上限；默认地区数的一半。}
\item{n_mc}{蒙特卡洛模拟次数，默认 999。}
\item{seed}{随机种子；非 NULL 时 p 值可复现。}
\item{alpha}{显著性水平，默认 0.05。}
\item{top}{报告的（无重叠）聚集上限，默认 5。}
\item{high_only}{是否只找高值聚集（默认 TRUE；FALSE 同时找低值）。}
\item{region, count, population}{列名映射。}
\item{...}{print 方法的透传参数；其中的 \code{x} 为
cluster_scan() 的返回值。}
}
\value{
类 \code{epi_cluster} 的列表：clusters（data.frame，含 rank / regions /
t_start / t_end / observed / expected / ratio / llr / p_value /
significant）、zones、M / pop / periods / regions（对齐后的矩阵）、
mc（模拟最大 LLR 分布）、settings、meta。
}
\description{
在地区与时期的计数表上运行 Kulldorff 泊松时空扫描：连通 zone 与
连续时间窗的全部候选做似然比排序，最大者为主聚集，随后按「无重叠
时空单元」贪心取次级聚集；p 值由条件多项零假设的蒙特卡洛分布给出，
取 (1 + 模拟中不低于观测的次数) / (1 + 模拟次数)，永不报 0。
}
\details{
零假设为比例风险：期望计数 E_zt = C·p_z·p_t（p_z 为地区人口占比，
p_t 为时期计数占比）。似然比 LLR = O·log(O/E) +
(C-O)·log((C-O)/(C-E))。全部候选窗口一次向量化算完，999 次模拟
纯 base R 也在秒级完成。
}
\examples{
ex <- cluster_example()
ex$result                       # 注入聚集应被检出
head(ex$result$clusters)
}
