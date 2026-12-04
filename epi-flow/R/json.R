# =============================================================
# epiFlow · 极简 JSON 读写（base R，零第三方依赖）
#
# 与主仓 R/epi_json.R 同一套实现（改前缀），只覆盖 JSON 标准
# 中本体系用到的子集：对象 / 数组 / 字符串 / 数值 / 布尔 / null。
# 断网、只装 base R 也能读写缓存状态与统一 manifest。
# =============================================================

.flow_json_parse <- function(txt) {
  s <- paste(txt, collapse = "\n")
  ch <- strsplit(s, "", fixed = TRUE)[[1L]]
  n  <- length(ch)
  pos <- 1L

  peek <- function() if (pos <= n) ch[pos] else ""
  skip_ws <- function() {
    while (pos <= n && ch[pos] %in% c(" ", "\t", "\r", "\n")) pos <<- pos + 1L
  }
  parse_string <- function() {
    pos <<- pos + 1L
    out <- character(0)
    repeat {
      if (pos > n) stop("JSON 字符串未闭合", call. = FALSE)
      c1 <- ch[pos]
      if (c1 == '"') { pos <<- pos + 1L; break }
      if (c1 == "\\") {
        pos <<- pos + 1L
        e <- ch[pos]
        out <- c(out, switch(e,
                             '"' = '"', "\\" = "\\", "/" = "/",
                             "b" = "\b", "f" = "\f", "n" = "\n",
                             "r" = "\r", "t" = "\t", e))
      } else {
        out <- c(out, c1)
      }
      pos <<- pos + 1L
    }
    paste0(out, collapse = "")
  }
  parse_number <- function() {
    st <- pos
    while (pos <= n && grepl("[-+0-9.eE]", ch[pos])) pos <<- pos + 1L
    as.numeric(paste0(ch[st:(pos - 1L)], collapse = ""))
  }
  parse_value <- function() {
    skip_ws()
    if (pos > n) return(NULL)          # 边界保护：截断的 JSON 不再向前探索
    c1 <- peek()
    if (c1 == "{") return(parse_object())
    if (c1 == "[") return(parse_array())
    if (c1 == '"') return(parse_string())
    if (c1 == "t") { pos <<- pos + 4L; return(TRUE) }
    if (c1 == "f") { pos <<- pos + 5L; return(FALSE) }
    if (c1 == "n") { pos <<- pos + 4L; return(NULL) }
    parse_number()
  }
  parse_object <- function() {
    pos <<- pos + 1L
    res <- list()
    repeat {
      skip_ws()
      if (pos > n || peek() == "}") { pos <<- pos + 1L; break }
      key <- parse_string()
      skip_ws()
      pos <<- pos + 1L
      res[key] <- list(parse_value())
      skip_ws()
      if (peek() == ",") pos <<- pos + 1L
    }
    res
  }
  parse_array <- function() {
    pos <<- pos + 1L
    res <- list()
    repeat {
      skip_ws()
      if (pos > n || peek() == "]") { pos <<- pos + 1L; break }
      res[[length(res) + 1L]] <- parse_value()
      skip_ws()
      if (peek() == ",") pos <<- pos + 1L
    }
    res
  }
  parse_value()
}

.flow_json_stringify <- function(x, pretty = TRUE) {
  esc_str <- function(s) {
    cc <- strsplit(as.character(s), "", fixed = TRUE)[[1L]]
    cc <- vapply(cc, function(z) switch(z,
                                        "\\" = "\\\\", "\"" = "\\\"",
                                        "\n" = "\\n", "\r" = "\\r",
                                        "\t" = "\\t", z), character(1))
    paste0('"', paste0(cc, collapse = ""), '"')
  }
  ser <- function(v, lv) {
    if (is.null(v)) return("null")
    if (is.list(v)) {
      nm <- names(v)
      is_obj <- !is.null(nm) && all(nzchar(nm))
      if (length(v) == 0L) return(if (is_obj) "{}" else "[]")
      items <- vapply(seq_along(v), function(i) {
        val <- ser(v[[i]], lv + 1L)
        if (is_obj) paste0(esc_str(nm[i]), ": ", val) else val
      }, character(1))
      op <- if (is_obj) "{" else "["; cl <- if (is_obj) "}" else "]"
      if (!pretty) return(paste0(op, paste(items, collapse = ","), cl))
      pad <- strrep("  ", lv + 1L); pad_end <- strrep("  ", lv)
      return(paste0(op, "\n", paste0(pad, items, collapse = ",\n"),
                    "\n", pad_end, cl))
    }
    if (length(v) == 0L) return("[]")
    if (length(v) > 1L)
      return(paste0("[", paste(vapply(v, ser, character(1), lv = lv), collapse = ", "), "]"))
    if (is.na(v)) return("null")
    if (is.logical(v)) return(if (isTRUE(v)) "true" else "false")
    if (is.numeric(v)) return(format(v, digits = 12, scientific = FALSE, trim = TRUE))
    esc_str(v)
  }
  ser(x, 0L)
}

.flow_json_read <- function(path) {
  .flow_json_parse(readLines(path, warn = FALSE, encoding = "UTF-8"))
}

.flow_json_write <- function(x, path, pretty = TRUE) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(enc2utf8(.flow_json_stringify(x, pretty)), path, useBytes = TRUE)
  invisible(path)
}
