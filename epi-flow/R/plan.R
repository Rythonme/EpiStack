# =============================================================
# epiFlow · 声明式分层计划加载
#
# 主仓只有一处「每月改一行」的编排计划（R/pipeline_plan.R），
# 本包负责把它读成对象并保持契约字段不丢。
# =============================================================

#' 读取声明式编排计划
#'
#' 把项目根目录下的 \code{R/pipeline_plan.R}（或其他位置的同构文件）
#' source 到干净环境并返回 \code{EPI_STACK_PLAN} 对象。计划文件里
#' \code{epi_local_requires()} 会通过 \code{exists("root", inherits = TRUE)}
#' 找到本函数注入的 \code{root}，因此私有数据路径解析与主仓行为一致。
#'
#' @param root 项目根目录。
#' @param file 计划文件路径；默认 \code{<root>/R/pipeline_plan.R}。
#' @return 带 \code{epi_flow_plan} 类的计划列表（不可见）。
#' @export
flow_plan <- function(root = ".", file = file.path(root, "R", "pipeline_plan.R")) {
  root <- normalizePath(root, winslash = "/", mustWork = FALSE)
  if (!file.exists(file))
    stop("编排计划文件不存在：", file, call. = FALSE)
  e <- new.env(parent = baseenv())
  e$root <- root
  try(eval(parse(file, encoding = "UTF-8"), envir = e), silent = TRUE)
  plan <- if (exists("EPI_STACK_PLAN", envir = e, inherits = FALSE))
    get("EPI_STACK_PLAN", envir = e, inherits = FALSE) else NULL
  if (is.null(plan) || !is.list(plan) || is.null(plan$pipelines))
    stop("计划文件中未找到可用的 EPI_STACK_PLAN（需含 pipelines 列表）", call. = FALSE)
  class(plan) <- c("epi_flow_plan", "list")
  invisible(plan)
}

#' @export
print.epi_flow_plan <- function(x, ...) {
  pv <- if (is.null(x$plan_version)) "?" else x$plan_version
  cv <- if (is.null(x$contract_version)) "?" else x$contract_version
  cat(sprintf("EpiStack 分层计划 v%s ｜ 契约 v%s ｜ 种子 %s\n\n",
              pv, cv, if (is.null(x$seed)) "-" else x$seed))
  cat("层  仓库          实现状态  当前实现                              上线月份\n")
  for (l in x$layers)
    cat(sprintf("%-3s %-13s %-8s %-36s %s\n", l$id, l$name,
                l$current_impl, l$impl, l$since))
  cat("\n流水线：\n")
  for (p in x$pipelines)
    cat(sprintf("  %-15s %s ｜ 数据=%s ｜ 层数=%d ｜ 本地依赖=%d\n",
                p$id, p$label, p$privacy, length(p$layers), length(p$requires)))
  invisible(x)
}
