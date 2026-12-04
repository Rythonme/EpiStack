# =============================================================
# epiFlow · 缓存状态（state.json 读写）
# =============================================================

#' 读取阶段缓存状态
#'
#' 读取编排产物目录下的 \code{state.json}（各阶段上次运行时的输入指纹）。
#' 文件不存在或损坏时返回空列表，等价于全量重跑。
#'
#' @param path state.json 路径。
#' @return 命名列表（阶段 id -> list(fingerprint, status, updated_at)）。
#' @export
flow_state_read <- function(path) {
  if (!file.exists(path)) return(list())
  st <- tryCatch(.flow_json_read(path), error = function(e) NULL)
  if (!is.list(st)) list() else st
}

#' 写入阶段缓存状态
#'
#' @param state 命名列表。
#' @param path state.json 路径。
#' @return 路径（不可见）。
#' @export
flow_state_write <- function(state, path) {
  .flow_json_write(state, path)
  invisible(path)
}
