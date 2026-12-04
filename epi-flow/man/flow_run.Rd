\name{flow_run}
\alias{flow_run}
\title{运行单个阶段}
\usage{
flow_run(pipeline, root = ".", out_dir = file.path(root, "pipeline_out"),
         shared_inputs = character(0), force = FALSE,
         state = list(), verbose = TRUE)
}
\arguments{
  \item{pipeline}{阶段声明列表（计划 pipelines 的一个元素，至少含 id / script / outputs）。}
  \item{root}{项目根目录。}
  \item{out_dir}{产物目录；阶段产物落在 \code{<out_dir>/<pipeline$id>}。}
  \item{shared_inputs}{共享输入文件（计划 shared_inputs）。}
  \item{force}{TRUE 时忽略指纹缓存强制重跑。}
  \item{state}{缓存状态（flow_state_read() 的返回值）。}
  \item{verbose}{TRUE 时打印进度行。}
}
\description{
在干净环境里 source 阶段脚本，执行前设置 \code{EPISTACK_PROJECT_ROOT} / \code{EPISTACK_OUT_DIR}（及计划声明的额外环境变量），执行后恢复原值。
}
\details{
跳过判定：指纹未变且产物齐全返回 cached；requires 缺失返回 skipped_missing_data；脚本出错返回 failed。结果字段与主仓旧薄实现逐字对齐。
}
\value{
阶段结果列表（id / label / layers / privacy / status / elapsed_sec / outputs / fingerprint / outputs_ok / error / missing）。
}
