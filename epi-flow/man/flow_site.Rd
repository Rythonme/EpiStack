\name{flow_site}
\alias{flow_site}
\title{生成静态报告站}
\usage{
flow_site(site_dir, files = character(0), cards = NULL, results = list(),
          title = "EpiStack · 示例报告站", subtitle = "", privacy = "")
}
\arguments{
  \item{site_dir}{站点输出目录（自动创建）。}
  \item{files}{命名字符向量：名字为目标文件名，值为源文件路径；源不存在则跳过。}
  \item{cards}{卡片定义：data.frame(href/title/desc) 或等价的命名列表。}
  \item{results}{flow_run_all() 的返回值；非空时在首页附执行状态表。}
  \item{title}{首页标题。}
  \item{subtitle}{首页副标题。}
  \item{privacy}{首页底部隐私声明（HTML 原样插入）。}
}
\description{
把各阶段报告复制进 site/ 并生成 index.html：卡片 + 执行状态表 + 隐私声明。CSS-only、无 JavaScript，与全体系报告底线一致。
}
\value{
站点目录路径（不可见）。
}
