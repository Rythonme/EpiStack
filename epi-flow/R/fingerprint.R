# =============================================================
# epiFlow · 输入指纹（targets skip-if-unchanged 语义的核心）
# =============================================================

#' 计算输入指纹
#'
#' 对一组（相对 \code{root} 的）文件逐个取 MD5，拼成 \code{"路径=哈希;..."}
#' 形式的指纹串。文件缺失记为 \code{路径=MISSING}（哈希工具不可用时退化为
#' 修改时间 + 大小）。输入未变则指纹不变，据此跳过整个阶段。
#'
#' @param files 字符向量，相对 \code{root} 或绝对路径。
#' @param root 指纹串里记录相对路径时使用的基准目录。
#' @return 单个字符串。
#' @export
flow_fingerprint <- function(files, root = ".") {
  parts <- vapply(files, function(f) {
    if (!nzchar(f)) return("(空路径)=MISSING")
    full <- if (file.exists(f)) f else file.path(root, f)
    if (!file.exists(full)) return(paste0(f, "=MISSING"))
    h <- tryCatch(unname(tools::md5sum(full)), error = function(e) NA_character_)
    if (is.na(h)) {
      i <- file.info(full)
      h <- sprintf("mtime=%s,size=%s", as.character(i$mtime), i$size)
    }
    paste0(f, "=", h)
  }, character(1), USE.NAMES = FALSE)
  paste(parts, collapse = ";")
}
