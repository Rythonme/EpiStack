\name{surv_example}
\alias{surv_example}
\title{确定性合成示例}
\description{
自带确定性合成数据（无随机数）演示三层信息：
年龄结构扭曲粗率（老年区粗率约 2 倍而年龄别率相同）、
注入效应被直接法与间接法同时还原、零假设与参照相容。
}
\usage{
surv_example(inject = TRUE, verbose = TRUE)
}
\arguments{
  \item{inject}{是否对 D09-D12 注入 1.5 倍上抬（默认 TRUE）。}
  \item{verbose}{是否打印方法表。}
}
\value{
list：\code{$data}（年龄别长表）、\code{$std_w}（演示用自定义标准
权重）、\code{$asr}（直接法结果）、\code{$smr}（间接法结果，参照 =
未注入地区 D01-D08）、\code{$truth}（真实效应标注）。
}
\examples{
\dontrun{
ex <- surv_example()
ex$asr$table                 # 直接法：结构调平
ex$smr$table                 # 间接法：SMR 还原 1.5
ex0 <- surv_example(inject = FALSE)   # 零假设对照
}
}
