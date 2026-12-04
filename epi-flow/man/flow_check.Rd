\name{flow_check}
\alias{flow_check}
\title{运行集成冒烟测试}
\usage{
flow_check(script, root = ".", env = list())
}
\arguments{
  \item{script}{检查脚本路径。}
  \item{root}{项目根目录（注入 EPISTACK_PROJECT_ROOT）。}
  \item{env}{额外环境变量（命名列表）。}
}
\description{
在干净环境里 source 一个检查脚本（主仓为 \code{tests/smoke_e2e.R}），并读取脚本留下的 \code{n_pass} / \code{n_fail} 计数。
}
\details{
执行期间设置 \code{EPISTACK_SMOKE_NOQUIT=1}（让冒烟脚本被编排调用时不直接退出），结束后恢复原环境变量。
}
\value{
列表：executed / ok / pass / fail。
}
