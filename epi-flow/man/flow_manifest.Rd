\name{flow_manifest}
\alias{flow_manifest}
\alias{flow_manifest_write}
\title{统一 manifest（可复现清单）}
\usage{
flow_manifest(results, plan, args = character(0), smoke = NULL,
              site = NULL,
              reproduce = "Rscript pipeline.R --check",
              privacy = "原始监测数据只读；真实数据与本地报告不入库、不上传",
              extra = list())
flow_manifest_write(manifest, path)
}
\arguments{
  \item{results}{flow_run_all() 的返回值。}
  \item{plan}{flow_plan() 的返回值。}
  \item{args}{命令行参数（字符向量，可空）。}
  \item{smoke}{冒烟测试结果列表（flow_check() 的返回值；NULL 表示未执行）。}
  \item{site}{站点信息列表（如 list(path=..., privacy=...)）。}
  \item{reproduce}{复现命令说明。}
  \item{privacy}{隐私声明文本。}
  \item{extra}{附加键值列表，并入顶层。}
  \item{manifest}{flow_manifest() 的返回值。}
  \item{path}{输出路径（建议 \code{<out_dir>/pipeline_manifest.json}）。}
}
\description{
把本次编排的版本信息、层级快照、各阶段结果与冒烟测试结果组装成可 JSON 化的清单，并写盘。清单只记相对路径，不写本机目录。
}
\value{
flow_manifest 返回 manifest 列表；flow_manifest_write 返回路径（不可见）。
}
