# =============================================================
# epiReport / theme.R — 内置 CSS 主题与装配原语
# =============================================================

#' 内置 CSS 主题
#'
#' 返回可直接嵌入 <style> 的 CSS 字符串。两套主题：
#' - "default"：端到端综合报告（宽 960、四列 KPI、七列流程卡）
#' - "compact"：面板/单页分析单（宽 980、带警示条）
#'
#' @param theme "default" 或 "compact"
#' @return CSS 字符串
#' @export
report_css <- function(theme = c("default", "compact")) {
  theme <- match.arg(theme)
  common <- paste0(
    '*{box-sizing:border-box}body{margin:0;background:#f4f7fb;color:#243447;',
    'font-family:"Microsoft YaHei","PingFang SC",-apple-system,Segoe UI,sans-serif;line-height:1.6}')
  head <- paste0(
    'header{background:linear-gradient(120deg,#1f4e88,#2c7bc9);color:#fff;border-radius:14px;padding:24px 28px;',
    'header h1{margin:0 0 6px;font-size:24px}',
    '.kpi{background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:14px 16px}',
    '.kpi .v{font-size:22px;font-weight:700;color:#1f4e88}.kpi .l{font-size:12px;color:#718096}',
    '.kpi.g .v{color:#2e9e6b}.kpi.o .v{color:#e67e22}',
    '.card{background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:16px 20px;margin-bottom:16px}',
    '.card h2{font-size:16px;margin:0 0 12px}',
    '.flow{display:grid;grid-template-columns:repeat(7,1fr);gap:6px;margin:0 0 6px}',
    '.st{background:#e8f1fc;border-radius:8px;padding:8px 4px;text-align:center;font-size:11px;color:#1f4e88}',
    '.st b{display:block;font-size:12px;margin-bottom:2px}',
    'table{width:100%;border-collapse:collapse;font-size:12px}',
    'th,td{padding:7px 9px;border-bottom:1px solid #edf1f6;text-align:left}',
    'th{background:#f7f9fc;color:#5a6a7e;font-weight:600}',
    '.two{display:grid;grid-template-columns:1fr 300px;gap:16px;align-items:start}',
    '.note{font-size:12px;color:#5a6a7e;margin:0}',
    'code{background:#eef3f9;padding:1px 5px;border-radius:4px;font-size:12px}',
    'footer{font-size:11px;color:#8a97a5;text-align:center;margin-top:24px}',
    '@media(max-width:700px){.kpis{grid-template-columns:repeat(2,1fr)}.two{grid-template-columns:1fr}.flow{grid-template-columns:repeat(2,1fr)}}')
  if (identical(theme, "compact")) {
    warn <- paste0('.warn{background:#fff7ed;border:1px solid #f0b775;border-left:5px solid #e67e22;',
                   'border-radius:10px;padding:14px 18px;margin-bottom:16px;font-size:13px;color:#7a4a12}',
                   '.warn b{color:#b45309}')
    return(paste0(common,
      '.wrap{max-width:980px;margin:0 auto;padding:26px 20px 56px}', head,
      'header{margin-bottom:16px}header p{margin:2px 0;opacity:.92;font-size:13px}',
      '.card h3{font-size:14px;margin:14px 0 8px}',
      '.kpis{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:16px}', warn))
  }
  paste0(common, '.wrap{max-width:960px;margin:0 auto;padding:26px 20px 56px}', head,
    'header{margin-bottom:18px}header p{margin:2px 0;opacity:.9;font-size:13px}',
    '.card h3{font-size:14px;margin:16px 0 8px}',
    '.kpis{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:18px}')
}

#' 生成表格 HTML 行
#'
#' @param x data.frame
#' @param cols 要输出的列名
#' @param headers 表头（与 cols 等长）
#' @param digits 数字列保留小数位
#' @param escape 是否对字符转义（默认 TRUE）
#' @return <thead>+<tbody> 字符串
#' @export
report_table <- function(x, cols = names(x), headers = cols, digits = 3L,
                         escape = TRUE) {
  if (!is.data.frame(x) || !ncol(x)) return("")
  if (length(cols) != length(headers))
    .epi_stop("cols 与 headers 长度必须一致")
  if (!nrow(x)) return(sprintf('<tr><td colspan="%d">无</td></tr>', length(cols)))
  body <- vapply(seq_len(nrow(x)), function(i) {
    cells <- vapply(cols, function(nm) {
      v <- x[[nm]][i]
      txt <- if (is.numeric(v)) .report_fmt(v, digits) else if (escape) .report_escape(v) else as.character(v)
      sprintf('<td>%s</td>', txt)
    }, character(1))
    paste0("<tr>", paste(cells, collapse = ""), "</tr>")
  }, character(1))
  paste0("<thead><tr>",
         paste(vapply(headers, function(h) sprintf("<th>%s</th>", .report_escape(h)), character(1)), collapse = ""),
         "</tr></thead><tbody>", paste(body, collapse = ""), "</tbody>")
}

#' 生成 KPI 卡片 HTML
#'
#' @param items 命名 list，元素为 list(value, label, tone)；tone 为 ""/"g"/"o"
#' @return KPI 区域 HTML
#' @export
report_kpi <- function(items) {
  if (!length(items)) return("")
  paste0('<div class="kpis">', paste(vapply(names(items), function(nm) {
    it <- items[[nm]]
    tone <- if (is.null(it$tone)) "" else paste0(" ", it$tone)
    sprintf('<div class="kpi%s"><div class="v">%s</div><div class="l">%s</div></div>',
            tone, .report_escape(it$value), .report_escape(it$label))
  }, character(1)), collapse = ""), '</div>')
}

#' 生成阶段流程卡 HTML
#'
#' @param stages 字符向量（阶段名），或用 list(name, detail)
#' @return 流程卡 HTML
#' @export
report_stages <- function(stages) {
  if (!length(stages)) return("")
  paste0('<div class="flow">', paste(vapply(stages, function(s) {
    if (is.list(s)) {
      d <- if (is.null(s$detail)) "" else sub("；.*$", "", s$detail)
      sprintf('<div class="st"><b>%s</b>%s</div>', .report_escape(s$name), .report_escape(d))
    } else sprintf('<div class="st"><b>%s</b></div>', .report_escape(s))
  }, character(1)), collapse = ""), '</div>')
}

#' 生成内容卡片 HTML
#'
#' @param title 卡片标题
#' @param content 卡片内部 HTML（调用方保证已转义）
#' @param note 卡片底部说明文字（会转义）
#' @return section 卡片 HTML
#' @export
report_card <- function(title, content, note = NULL) {
  tail <- if (is.null(note)) "" else sprintf('<p class="note">%s</p>', .report_escape(note))
  sprintf('<section class="card"><h2>%s</h2>%s%s</section>',
          .report_escape(title), content, tail)
}

#' 写单文件 HTML 报告
#'
#' 把 header、KPI、卡片、footer 装配成完整 HTML 并写出。自包含、
#' 无外部资源、无 JavaScript；UTF-8 编码写盘。
#'
#' @param title 报告标题（<h1>）
#' @param subtitle 标题下的说明行（字符向量，逐行 <p>）
#' @param kpis report_kpi() 的输出
#' @param cards 卡片 HTML 字符向量
#' @param footer footer 文本
#' @param file 输出路径
#' @param theme "default" 或 "compact"
#' @param banner header 之后的原样 HTML（如警示条，不转义）
#' @param privacy 隐私声明文本；非 NULL 时插到 header 后（会转义）
#' @return 输出路径（不可见）
#' @export
report_page <- function(title, subtitle = NULL, kpis = NULL, cards = NULL,
                        footer = NULL, file = "report.html",
                        theme = c("default", "compact"),
                        banner = NULL, privacy = NULL) {
  theme <- match.arg(theme)
  sub_html <- if (is.null(subtitle)) "" else paste(
    vapply(subtitle, function(s) sprintf('<p>%s</p>', .report_escape(s)), character(1)),
    collapse = "")
  priv_html <- if (is.null(privacy)) "" else
    sprintf('<div class="warn">%s</div>', .report_escape(privacy))
  banner_html <- paste0(if (is.null(banner)) "" else banner, priv_html)
  ftr <- if (is.null(footer)) sprintf('EpiStack · epiReport v%s · 单文件离线报告', .report_version()) else footer
  body <- paste0(
    '<header><h1>', .report_escape(title), '</h1>', sub_html, '</header>',
    banner_html, kpis %||% "", paste(cards %||% "", collapse = ""),
    '<footer>', .report_escape(ftr), '</footer>')
  html <- paste0(
    '<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8">',
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>', .report_escape(title), '</title><style>', report_css(theme),
    '</style></head><body><div class="wrap">', body, '</div></body></html>')
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  con <- file(file, open = "wt", encoding = "UTF-8")
  writeLines(enc2utf8(html), con, useBytes = TRUE)
  close(con)
  invisible(file)
}

#' 生成静态报告站索引
#'
#' @param cards 命名字符向量：名字为链接文本，值为相对 URL
#' @param title 站点标题
#' @param subtitle 副标题
#' @param note 底部说明
#' @param file 输出路径（通常为 index.html）
#' @return 输出路径（不可见）
#' @export
report_site <- function(cards, title = "EpiStack · 示例报告站",
                        subtitle = NULL, note = NULL,
                        file = "index.html") {
  if (!length(cards)) .epi_stop("cards 不能为空")
  card_html <- paste(vapply(names(cards), function(nm) {
    sprintf('<a class="card" href="%s">%s</a>', .report_escape(cards[[nm]]), .report_escape(nm))
  }, character(1)), collapse = "")
  css <- paste0(
    'body{margin:0;background:#f4f7fb;color:#243447;font-family:"Microsoft YaHei",',
    '-apple-system,Segoe UI,sans-serif;line-height:1.6}',
    '.w{max-width:900px;margin:0 auto;padding:34px 22px 60px}',
    'h1{font-size:26px;margin:0 0 6px}.sub{color:#61748c;font-size:14px;margin:0 0 22px}',
    '.cards{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-bottom:24px}',
    'a.card{display:block;background:#fff;border:1px solid #e3e9f0;border-radius:12px;',
    'padding:20px;text-decoration:none;color:#185fa5;font-weight:600}',
    '.note{background:#fff7ed;border-left:5px solid #e67e22;padding:12px 16px;',
    'border-radius:8px;font-size:13px;color:#7a4b12}')
  sub_html <- if (is.null(subtitle)) "" else sprintf('<p class="sub">%s</p>', .report_escape(subtitle))
  note_html <- if (is.null(note)) "" else sprintf('<div class="note">%s</div>', .report_escape(note))
  html <- paste0(
    '<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8">',
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>', .report_escape(title), '</title><style>', css, '</style></head><body><div class="w">',
    '<h1>', .report_escape(title), '</h1>', sub_html,
    '<div class="cards">', card_html, '</div>', note_html, '</div></body></html>')
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  con <- file(file, open = "wt", encoding = "UTF-8")
  writeLines(enc2utf8(html), con, useBytes = TRUE)
  close(con)
  invisible(file)
}
