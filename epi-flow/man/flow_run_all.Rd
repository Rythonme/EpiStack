\name{flow_run_all}
\alias{flow_run_all}
\title{运行多条流水线}
\usage{
flow_run_all(plan, root = ".", out_dir = file.path(root, "pipeline_out"),
             which = c("synthetic", "all"), ids = NULL, force = FALSE)
}
\arguments{
  \item{plan}{flow_plan() 的返回值。}
  \item{root}{项目根目录。}
  \item{out_dir}{产物目录。}
  \item{which}{选择范围："synthetic"（默认，只跑合成数据链路，CI 安全）或 "all"（含私有数据链路）。}
  \item{ids}{字符向量；非 NULL 时只跑这些 id（优先于 which）。}
  \item{force}{TRUE 时忽略指纹缓存强制重跑。}
}
\description{
按计划顺序执行选中的流水线，并维护 \code{<out_dir>/state.json}：本次真跑（有指纹）的阶段更新状态，cached / skipped 阶段保留历史指纹。
}
\value{
命名结果列表（不可见）。
}
