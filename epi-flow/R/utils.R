# =============================================================
# epiFlow · 内部工具（base R，零第三方依赖）
# =============================================================

.flow_version <- function() "0.1.0"

.flow_now <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%S")

# 面向读者的路径显示：清单与日志只记录相对路径，不把本机目录写进产物
.flow_rel <- function(path, root) {
  p <- normalizePath(path, winslash = "/", mustWork = FALSE)
  b <- normalizePath(root, winslash = "/", mustWork = FALSE)
  if (startsWith(paste0(p, "/"), paste0(b, "/")))
    paste0(".", substring(p, nchar(b) + 1L)) else p
}

# 统一日志前缀，便于在编排输出里辨认编排层自己的行
.flow_log <- function(...) cat(..., "\n", sep = "")

# 数值安全格式化：NA / NULL 落成 "-"
.flow_fmt_sec <- function(x) {
  if (is.null(x) || length(x) == 0L || is.na(x)) "-" else sprintf("%.2f", as.numeric(x))
}

# 恢复单个环境变量：Windows 的 Sys.setenv 不接受命名字符向量，
# 用 do.call 把 list(A="1") 展开成 Sys.setenv(A="1") 形式
.flow_restore_env <- function(key, value) {
  do.call(Sys.setenv, structure(list(value), names = key))
}
