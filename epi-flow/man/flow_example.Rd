\name{flow_example}
\alias{flow_example}
\title{跑一遍自包含编排示例}
\usage{
flow_example(out_dir = tempfile("epiflow-demo"))
}
\arguments{
  \item{out_dir}{演示产物目录；默认临时目录。}
}
\description{
在临时目录里搭一个两阶段迷你流水线（生成合成数据 → 汇总成小报告），连续运行三次演示 targets 语义：第一次 ran，第二次 cached（输入指纹未变），第三次改动输入后 ran。
}
\details{
全程 base R，不依赖 EpiStack 主仓，可在断网、干净库环境直接验证增量重跑语义。
}
\value{
命名列表（first / second / after_change，各为阶段结果；另含 out_dir），不可见。
}
