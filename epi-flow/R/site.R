# =============================================================
# epiFlow · 静态报告站
#
# 把各阶段报告复制进 site/ 并生成 index.html：卡片 + 执行状态表
# + 隐私声明。CSS-only、无 JavaScript，与全体系报告底线一致。
# =============================================================

#' 生成静态报告站
#'
#' @param site_dir 站点输出目录（自动创建）。
#' @param files 命名字符向量：名字为目标文件名（如 \code{"report.html"}），
#'   值为源文件路径；源不存在则跳过。
#' @param cards 卡片定义：data.frame(href/title/desc) 或等价的命名列表。
#' @param results \code{\link{flow_run_all}} 的返回值；非空时在首页
#'   附一张执行状态表。
#' @param title / subtitle 首页标题与副标题。
#' @param privacy 首页底部隐私声明（HTML 原样插入）。
#' @return 站点目录路径（不可见）。
#' @export
flow_site <- function(site_dir, files = character(0), cards = NULL,
                      results = list(), title = "EpiStack · 示例报告站",
                      subtitle = "", privacy = "") {
  dir.create(site_dir, recursive = TRUE, showWarnings = FALSE)
  `%||%` <- function(a, b) if (is.null(a)) b else a
  if (length(files)) {
    for (dest in names(files)) {
      src <- files[[dest]]
      if (file.exists(src))
        file.copy(src, file.path(site_dir, dest), overwrite = TRUE)
    }
  }

  esc <- function(s) {
    s <- as.character(s); s[is.na(s)] <- ""
    vapply(s, function(z) {
      z <- gsub("&", "&amp;", z, fixed = TRUE)
      z <- gsub("<", "&lt;", z, fixed = TRUE)
      gsub(">", "&gt;", z, fixed = TRUE)
    }, character(1), USE.NAMES = FALSE)
  }

  cards_html <- ""
  if (!is.null(cards) && length(cards)) {
    if (is.data.frame(cards)) {
      href <- cards$href; ttl <- cards$title; dsc <- cards$desc
    } else {
      href <- vapply(cards, function(c) c$href %||% "", character(1))
      ttl <- vapply(cards, function(c) c$title %||% "", character(1))
      dsc <- vapply(cards, function(c) c$desc %||% "", character(1))
    }
    items <- vapply(seq_along(href), function(i)
      sprintf('<a class="card" href="%s">%s<small>%s</small></a>',
              esc(href[i]), esc(ttl[i]), esc(dsc[i])), character(1))
    cards_html <- paste0('<div class="cards">',
                         paste(items, collapse = "\n"), '</div>')
  }

  rows_html <- ""
  if (length(results)) {
    rows <- vapply(results, function(r) sprintf(
      '<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>',
      esc(r$id), esc(r$status), .flow_fmt_sec(r$elapsed_sec), esc(r$privacy)),
      character(1))
    rows_html <- paste0(
      '<div class="box"><h3>本次编排执行状态</h3><table>',
      '<tr><th>流水线</th><th>状态</th><th>耗时(秒)</th><th>数据</th></tr>',
      paste(rows, collapse = "\n"), '</table></div>')
  }

  css_line <- function() {
    'body{margin:0;background:#f4f7fb;color:#243447;font-family:"Microsoft YaHei",-apple-system,Segoe UI,sans-serif;line-height:1.6}'
  }
  idx <- paste0(
    '<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8">',
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>', esc(title), '</title><style>',
    css_line(),
    '.w{max-width:900px;margin:0 auto;padding:34px 22px 60px}',
    'h1{font-size:26px;margin:0 0 6px} .sub{color:#61748c;font-size:14px;margin:0 0 22px}',
    '.cards{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-bottom:24px}',
    'a.card{display:block;background:#fff;border:1px solid #e3e9f0;border-radius:12px;',
    'padding:20px;text-decoration:none;color:#185fa5;font-weight:600}',
    'a.card small{display:block;color:#7a8899;font-weight:400;margin-top:6px}',
    '.box{background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:18px 22px;margin-bottom:16px}',
    'table{border-collapse:collapse;width:100%;font-size:14px}',
    'td,th{border-bottom:1px solid #eef2f6;padding:8px 10px;text-align:left}',
    '.note{background:#fff7ed;border-left:5px solid #e67e22;padding:12px 16px;',
    'border-radius:8px;font-size:13px;color:#7a4b12}</style></head><body><div class="w">',
    '<h1>', esc(title), '</h1>',
    '<p class="sub">', subtitle, '</p>',
    cards_html, rows_html,
    if (nzchar(privacy)) paste0('<div class="note">', privacy, '</div>') else "",
    '</div></body></html>')
  writeLines(enc2utf8(idx), file.path(site_dir, "index.html"), useBytes = TRUE)
  invisible(site_dir)
}
