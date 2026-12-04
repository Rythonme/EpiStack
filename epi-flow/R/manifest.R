# =============================================================
# epiFlow · 统一 manifest（可复现清单）
# =============================================================

#' 组装统一 manifest
#'
#' 把本次编排的版本信息、层级快照、各阶段结果与冒烟测试结果
#' 组装成一个可 JSON 化的清单。清单只记相对路径，不写本机目录。
#'
#' @param results \code{\link{flow_run_all}} 的返回值。
#' @param plan \code{\link{flow_plan}} 的返回值。
#' @param args 命令行参数（字符向量，可空）。
#' @param smoke 冒烟测试结果列表（\code{\link{flow_check}} 的返回值；
#'   NULL 表示未执行，写成 \code{list(executed=FALSE)}）。
#' @param site 站点信息列表（如 \code{list(path=..., privacy=...)}）。
#' @param out_dir 产物目录（只用于把站点路径写成相对路径）。
#' @param reproduce 复现命令说明。
#' @param privacy 隐私声明文本。
#' @param extra 附加键值列表，并入顶层。
#' @return manifest 列表。
#' @export
flow_manifest <- function(results, plan, args = character(0), smoke = NULL,
                          site = NULL,
                          reproduce = "Rscript pipeline.R --check",
                          privacy = "原始监测数据只读；真实数据与本地报告不入库、不上传",
                          extra = list()) {
  m <- list(
    pipeline = paste0("epiFlow ", .flow_version()),
    plan_version = if (is.null(plan$plan_version)) NULL else plan$plan_version,
    generated_at = .flow_now(),
    r_version = R.version.string,
    seed = plan$seed,
    contract = plan$contract,
    contract_version = plan$contract_version,
    args = as.character(args),
    layers = lapply(plan$layers, function(l) list(
      id = l$id, name = l$name, impl = l$current_impl,
      satellite = l$satellite, since = l$since)),
    stages = unname(lapply(results, function(r) r[setdiff(names(r), "fingerprint")])),
    smoke = if (is.null(smoke)) list(executed = FALSE) else smoke,
    site = site,
    reproduce = reproduce,
    privacy = privacy
  )
  if (length(extra)) for (k in names(extra)) m[[k]] <- extra[[k]]
  m
}

#' 写出统一 manifest
#'
#' @param manifest \code{\link{flow_manifest}} 的返回值。
#' @param path 输出路径（建议 \code{<out_dir>/pipeline_manifest.json}）。
#' @return 路径（不可见）。
#' @export
flow_manifest_write <- function(manifest, path) {
  .flow_json_write(manifest, path)
  invisible(path)
}
