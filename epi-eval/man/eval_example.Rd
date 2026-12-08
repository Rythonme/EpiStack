\name{eval_example}
\alias{eval_example}
\title{合成政策评估示例}
\usage{
eval_example(months = 48L, inject = TRUE)
}
\arguments{
\item{months}{期数，默认 48。}
\item{inject}{是否注入干预效应（FALSE 返回无干预数据，用于演示
「没有效果时两项检验都不显著」）。}
}
\value{
list：data（契约列结构的面板 data.frame，含 date / region / count /
population / disease / t）、treated_regions（默认 R09–R12）、
intervention_period（37）、result_its（处理组序列的 ITS 结果）、
result_did（全面板的 DiD 结果）。
}
\description{
12 个地区 × 48 期，确定性基线（温和上升 + 年度季节波动）；
\code{inject = TRUE} 时向处理组 R09–R12 在第 37 期起注入
「水平 1.40 + 每期斜率 1.012」的抬升——同一份注入同时被 ITS
（处理组加总序列）与 DiD（全面板 + 对照组）还原。
}
\details{
确定性算式，不改变调用方的随机数状态。ITS 调用启用调和季节项
以对齐年度季节波动。
}
\examples{
ex <- eval_example()
ex$result_its$coefs            # 水平 RR ≈ 1.40、斜率 RR ≈ 1.01
ex0 <- eval_example(inject = FALSE)
ex0$result_did$effect$p_value  # 零假设下不显著
}
