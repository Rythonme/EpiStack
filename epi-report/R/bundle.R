# =============================================================
# epiReport / bundle.R — 一站式汇编与 CSS 交互看板
# =============================================================

#' 汇编各层结果为报告数据
#'
#' 把切片/面板算好的结果归拢成一份结构化清单，供 report_bundle_page()
#' 或调用方自行装配。不重算任何指标，只做校验与整理。
#'
#' @param title 报告标题
#' @param kpis 命名 list(value, label, tone)
#' @param stages 阶段卡（字符或 list(name, detail)）
#' @param sections 命名 list，元素为 list(title, html, note)
#' @param privacy 隐私声明文本
#' @return 类 `epi_bundle` 的 list
#' @export
report_bundle <- function(title, kpis = NULL, stages = NULL, sections = NULL,
                          privacy = NULL) {
  if (!nzchar(as.character(title)[1L])) .epi_stop("title 不能为空")
  if (!is.null(sections) && is.null(names(sections)))
    .epi_stop("sections 必须是命名 list")
  structure(list(title = title, kpis = kpis, stages = stages,
                 sections = sections, privacy = privacy,
                 meta = list(version = .report_version(), generated = Sys.time())),
            class = "epi_bundle")
}

#' 生成汇编报告（一站式）
#'
#' @param x report_bundle() 的返回值
#' @param file 输出路径
#' @param theme 主题
#' @return 输出路径（不可见）
#' @export
report_bundle_page <- function(x, file = "report.html", theme = c("default", "compact")) {
  if (!inherits(x, "epi_bundle")) .epi_stop("x 必须是 report_bundle() 的返回值")
  sections <- if (is.null(x$sections)) NULL else vapply(x$sections, function(s)
    report_card(s$title, s$html %||% "", s$note), character(1))
  sub <- sprintf("生成时间 %s · epiReport v%s · 单文件离线报告",
                 format(x$meta$generated, "%Y-%m-%d %H:%M"), x$meta$version)
  report_page(x$title, subtitle = sub,
              kpis = report_kpi(x$kpis),
              cards = c(if (length(x$stages)) report_card("流水线执行状态", report_stages(x$stages)) else NULL,
                        sections),
              privacy = x$privacy, file = file, theme = theme)
}

#' @export
print.epi_bundle <- function(x, ...) {
  cat(sprintf("epiReport 汇编 ｜ %s ｜ %d 节 ｜ v%s\n",
              x$title, length(x$sections %||% list()), x$meta$version))
  invisible(x)
}

#' CSS 交互看板（无 JavaScript）
#'
#' 用 <details> 与 :hover 实现展开/折叠与提示，单文件离线可用。
#' 每个任务一张卡：标题、状态徽标、详情。状态为 done/doing/todo/backlog。
#'
#' @param items data.frame(name, status, detail)
#' @param title 看板标题
#' @param file 输出路径
#' @return 输出路径（不可见）
#' @export
report_dashboard <- function(items, title = "EpiStack 项目看板", file = "dashboard.html") {
  if (!is.data.frame(items) || !all(c("name", "status") %in% names(items)))
    .epi_stop("items 必须含 name 与 status 列")
  colors <- c(done = "#2e9e6b", doing = "#2c7bc9", todo = "#718096", backlog = "#8e7cc3")
  cards <- vapply(seq_len(nrow(items)), function(i) {
    st <- as.character(items$status[i])
    col <- if (st %in% names(colors)) colors[[st]] else "#718096"
    detail <- if ("detail" %in% names(items)) .report_escape(items$detail[i]) else ""
    sprintf(paste0('<details class="task"><summary><b>%s</b>',
                   '<span class="badge" style="background:%s">%s</span></summary>',
                   '<div class="body">%s</div></details>'),
            .report_escape(items$name[i]), col, .report_escape(st), detail)
  }, character(1))
  css <- paste0(
    'body{margin:0;background:#f4f7fb;color:#243447;font-family:"Microsoft YaHei",',
    '-apple-system,Segoe UI,sans-serif;line-height:1.6}',
    '.w{max-width:900px;margin:0 auto;padding:34px 22px 60px}',
    'h1{font-size:26px;margin:0 0 20px}',
    '.task{background:#fff;border:1px solid #e3e9f0;border-radius:10px;margin-bottom:10px}',
    'summary{cursor:pointer;padding:14px 18px;list-style:none;display:flex;',
    'justify-content:space-between;align-items:center}',
    'summary:hover{background:#f7f9fc}',
    '.badge{color:#fff;border-radius:12px;padding:3px 10px;font-size:11px}',
    '.body{padding:0 18px 14px;color:#5a6a7e;font-size:13px}')
  html <- paste0(
    '<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8">',
    '<meta name="viewport" content="width=device-width,initial-scale=1">',
    '<title>', .report_escape(title), '</title><style>', css, '</style></head><body><div class="w">',
    '<h1>', .report_escape(title), '</h1>', paste(cards, collapse = ""),
    '</div></body></html>')
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  con <- file(file, open = "wt", encoding = "UTF-8")
  writeLines(enc2utf8(html), con, useBytes = TRUE)
  close(con)
  invisible(file)
}
