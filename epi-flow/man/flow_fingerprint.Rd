\name{flow_fingerprint}
\alias{flow_fingerprint}
\title{计算输入指纹}
\usage{
flow_fingerprint(files, root = ".")
}
\arguments{
  \item{files}{字符向量，相对 \code{root} 或绝对路径。}
  \item{root}{指纹串里记录相对路径时使用的基准目录。}
}
\description{
对一组文件逐个取 MD5，拼成 \code{"路径=哈希;..."} 形式的指纹串。文件缺失记为 \code{路径=MISSING}（哈希工具不可用时退化为修改时间 + 大小）。输入未变则指纹不变，据此跳过整个阶段。
}
\value{
单个字符串。
}
