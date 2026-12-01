# =============================================================
# epiReport / utils.R — 内部工具：转义、脱敏、数值格式
#
# 设计底线：Imports 只有 stats / utils；输出单文件 HTML，无 pandoc / JS。
# 脱敏在「字符串出口」统一做，图表与表格都走 report_escape()，避免漏网。
# =============================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

.epi_stop <- function(...) stop(sprintf(...), call. = FALSE)

.ineq_version_placeholder <- NULL  # 保持文件独立，不引用其他层

.report_version <- function() {
  tryCatch(as.character(utils::packageVersion("epiReport")),
           error = function(e) "0.0.0-dev")
}

# HTML 转义：& < > " 四个字符，UTF-8 原样保留
.report_escape <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

.report_fmt <- function(v, digits = 3L, na = "-") {
  ifelse(is.na(v), na, formatC(v, format = "f", digits = digits))
}

# 脱敏：把命中的子串替换为掩码。用于分享前去掉地区真实名、机构、人名等。
# patterns 为正则表达式向量；replacement 默认为「*」重复长度。
.report_mask <- function(x, patterns, replacement = NULL) {
  x <- as.character(x)
  if (!length(patterns) || !length(x)) return(x)
  out <- x
  for (p in patterns) {
    hits <- gregexpr(p, out, perl = TRUE)
    out <- mapply(function(s, h) {
      if (h[1L] < 0L) return(s)
      len <- attr(h, "match.length")
      rep <- if (is.null(replacement)) vapply(len, function(n) strrep("*", n), character(1)) else replacement
      # 从后往前替换，避免下标漂移
      idx <- rev(seq_along(h))
      for (i in idx) {
        st <- h[i]; ln <- len[i]
        r <- if (length(rep) > 1L) rep[i] else rep
        substr(s, st, st + ln - 1L) <- r
      }
      s
    }, out, hits, USE.NAMES = FALSE)
  }
  out
}

#' 分享前脱敏
#'
#' 对字符向量 / data.frame 的字符列按正则替换敏感串。默认只处理字符串，
#' 因子列先转字符；数值列不动。可用 `report_redact()` 在拼报告前对表格脱敏。
#'
#' @param x 字符向量或 data.frame
#' @param patterns 正则表达式字符向量
#' @param replacement 替换串，默认按命中长度生成星号
#' @return 与 x 同结构、同类型（data.frame 的字符列转为字符）的对象
#' @export
report_redact <- function(x, patterns, replacement = NULL) {
  if (is.data.frame(x)) {
    for (nm in names(x)) if (is.character(x[[nm]]) || is.factor(x[[nm]]))
      x[[nm]] <- .report_mask(as.character(x[[nm]]), patterns, replacement)
    return(x)
  }
  .report_mask(x, patterns, replacement)
}

#' HTML 文本转义
#'
#' @param x 任意向量，NA 转空串
#' @return 转义后的字符向量
#' @export
report_escape <- function(x) .report_escape(x)
