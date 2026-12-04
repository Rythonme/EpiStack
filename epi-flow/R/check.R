# =============================================================
# epiFlow · golden 冒烟测试钩子
# =============================================================

#' 运行集成冒烟测试
#'
#' 在干净环境里 \code{source} 一个检查脚本（主仓为
#' \code{tests/smoke_e2e.R}），并读取脚本留下的 \code{n_pass} /
#' \code{n_fail} 计数。执行期间设置 \code{EPISTACK_PROJECT_ROOT} 与
#' \code{EPISTACK_SMOKE_NOQUIT=1}（让冒烟脚本被编排调用时不直接退出），
#' 结束后恢复原环境变量。
#'
#' @param script 检查脚本路径。
#' @param root 项目根目录（注入 \code{EPISTACK_PROJECT_ROOT}）。
#' @param env 额外环境变量（命名列表）。
#' @return 列表：executed / ok / pass / fail。
#' @export
flow_check <- function(script, root = ".", env = list()) {
  root <- normalizePath(root, winslash = "/", mustWork = FALSE)
  keys <- c("EPISTACK_PROJECT_ROOT", "EPISTACK_SMOKE_NOQUIT", names(env))
  old <- Sys.getenv(keys, unset = NA_character_, names = TRUE)
  Sys.setenv(EPISTACK_PROJECT_ROOT = root, EPISTACK_SMOKE_NOQUIT = "1")
  if (length(env)) do.call(Sys.setenv, env)
  on.exit({
    for (k in keys) {
      if (is.na(old[[k]])) Sys.unsetenv(k) else .flow_restore_env(k, old[[k]])
    }
  }, add = TRUE)

  senv <- new.env(parent = globalenv())
  ok <- tryCatch({
    source(script, encoding = "UTF-8", local = senv)
    TRUE
  }, error = function(e) { .flow_log("  冒烟测试异常：", conditionMessage(e)); FALSE })
  n_pass <- if (exists("n_pass", envir = senv, inherits = FALSE))
    senv$n_pass else 0L
  n_fail <- if (exists("n_fail", envir = senv, inherits = FALSE))
    senv$n_fail else NA_integer_
  list(executed = TRUE, ok = ok && !is.na(n_fail) && n_fail == 0L,
       pass = n_pass, fail = n_fail)
}
