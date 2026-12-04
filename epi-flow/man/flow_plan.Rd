\name{flow_plan}
\alias{flow_plan}
\alias{print.epi_flow_plan}
\title{读取声明式编排计划}
\usage{
flow_plan(root = ".", file = file.path(root, "R", "pipeline_plan.R"))
\method{print}{epi_flow_plan}(x, ...)
}
\arguments{
  \item{root}{项目根目录。}
  \item{file}{计划文件路径；默认 \code{<root>/R/pipeline_plan.R}。}
  \item{x}{flow_plan() 返回的计划对象。}
  \item{...}{print 方法透传参数。}
}
\description{
把项目根目录下的 \code{R/pipeline_plan.R}（或其他位置的同构文件）source 到干净环境并返回 \code{EPI_STACK_PLAN} 对象。计划文件里 \code{epi_local_requires()} 会通过 \code{exists("root", inherits = TRUE)} 找到本函数注入的 root，因此私有数据路径解析与主仓行为一致。
}
\details{
返回带 \code{epi_flow_plan} 类的计划列表（不可见）；print 方法按层级与流水线两张表打印。
}
