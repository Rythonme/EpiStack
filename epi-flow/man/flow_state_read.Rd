\name{flow_state_read}
\alias{flow_state_read}
\alias{flow_state_write}
\title{阶段缓存状态读写}
\usage{
flow_state_read(path)
flow_state_write(state, path)
}
\arguments{
  \item{path}{state.json 路径。}
  \item{state}{命名列表（阶段 id -> list(fingerprint, status, updated_at)）。}
}
\description{
读取或写入编排产物目录下的 \code{state.json}（各阶段上次运行时的输入指纹）。文件不存在或损坏时读取返回空列表，等价于全量重跑。
}
\value{
read 返回命名列表；write 返回路径（不可见）。
}
