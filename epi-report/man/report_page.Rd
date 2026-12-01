\name{report_page}
\alias{report_page}
\title{写单文件 HTML 报告}
\usage{
report_page(title, subtitle = NULL, kpis = NULL, cards = NULL,
              footer = NULL, file = "report.html",
              theme = c("default", "compact"),
              banner = NULL, privacy = NULL)
}
\arguments{
  \item{title}{报告标题（<h1> 与 <title>）。}
  \item{subtitle}{标题下的说明行（字符向量，逐行 <p>）。}
  \item{kpis}{report_kpi() 的输出。}
  \item{cards}{卡片 HTML 字符向量。}
  \item{footer}{footer 文本；默认含 epiReport 版本。}
  \item{file}{输出路径。}
  \item{theme}{"default" 或 "compact"。}
  \item{banner}{header 之后的原样 HTML（如警示条，不转义）。}
  \item{privacy}{隐私声明文本；非 NULL 时插到 header 后（会转义）。}
}
\description{
把 header、警示条、KPI、卡片、footer 装配成完整单文件 HTML 并以 UTF-8 写盘。自包含、无外部资源、无 JavaScript。
}
\details{
输出路径（不可见）。
}
