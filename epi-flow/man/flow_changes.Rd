\name{flow_changes}
\alias{flow_changes}
\title{试运行：哪些阶段会重跑}
\usage{
flow_changes(plan, root = ".", out_dir = file.path(root, "pipeline_out"))
}
\arguments{
  \item{plan}{flow_plan() 的返回值。}
  \item{root}{项目根目录。}
  \item{out_dir}{产物目录。}
}
\description{
不执行任何脚本，只按指纹与产物齐全度判断每个阶段下次运行会是 ran（需重跑）还是 cached（可跳过）；requires 缺失的阶段标 skipped。
}
\value{
data.frame（id / status / note）。
}
