\name{report_dashboard}
\alias{report_dashboard}
\title{CSS 交互看板（无 JavaScript）}
\usage{
report_dashboard(items, title = "EpiStack 项目看板", file = "dashboard.html")
}
\arguments{
  \item{items}{data.frame，须含 name 与 status 列，可选 detail 列。}
  \item{title}{看板标题。}
  \item{file}{输出路径。}
}
\description{
用 <details> 与 :hover 实现展开/折叠的交互看板，单文件离线可用。状态取 done/doing/todo/backlog，各自配色徽标。
}
\details{
输出路径（不可见）。
}
