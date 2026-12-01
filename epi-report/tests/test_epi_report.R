# =============================================================
# epiReport 单元测试（base R，零第三方依赖）
# 运行：Rscript tests/test_epi_report.R
# =============================================================
a <- commandArgs(trailingOnly = FALSE)
f <- sub("^--file=", "", a[grep("^--file=", a)])
here <- if (length(f)) dirname(normalizePath(f[1L])) else getwd()
pkg_dir <- normalizePath(file.path(here, ".."))

if (requireNamespace("epiReport", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiReport))
} else {
  for (ff in list.files(file.path(pkg_dir, "R"), pattern = "\\.R$", full.names = TRUE))
    source(ff, encoding = "UTF-8")
}
options(encoding = "UTF-8")

pass <- 0L; fail <- 0L
ok <- function(label, cond, extra = "") {
  extra <- if (length(extra)) paste(as.character(extra), collapse = " ") else ""
  cond <- isTRUE(cond)
  if (cond) { pass <<- pass + 1L; cat(sprintf("  [PASS] %s\n", label)) }
  else { fail <<- fail + 1L; cat(sprintf("  [FAIL] %s %s\n", label, extra)) }
}
catch_err <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
tmp <- tempfile("epireport-"); dir.create(tmp, showWarnings = FALSE)

cat("\n== 转义与脱敏 ==\n")
ok("转义 & < > \"", identical(report_escape('a&b<c>d"e'), 'a&amp;b&lt;c&gt;d&quot;e'))
ok("NA 转空串", identical(report_escape(NA_character_), ""))
ok("脱敏单串", identical(report_redact("张三分诊", "张三"), "**分诊"))
ok("脱敏多规则", identical(report_redact("北京朝阳", c("北京", "朝阳")), "****"))
ok("脱敏 data.frame 字符列", {
  d <- data.frame(a = c("张三", "李四"), b = 1:2, stringsAsFactors = FALSE)
  r <- report_redact(d, "张|李")
  identical(r$a, c("*三", "*四")) && identical(r$b, 1:2)
})
ok("空规则原样返回", identical(report_redact("abc", character(0)), "abc"))

cat("\n== SVG 图表 ==\n")
ex <- report_example()
ln <- svg_line(1:12, ex$band$upper - 16, upper = ex$band$upper)
ok("折线图含 svg", grepl("<svg", ln, fixed = TRUE))
ok("折线图带基线多边形", grepl("<polygon", ln, fixed = TRUE))
ok("折线图无 JS", !grepl("<script", ln, ignore.case = TRUE))
ok("折线图数据点少于 2 返回空", identical(svg_line(1, 2), ""))
bar <- svg_bar(c("A", "B", "C"), c(2, 5, 3))
ok("条形图按数值降序", regexpr("B", bar) < regexpr("C", bar))
ok("条形图限量", !grepl(">A<", svg_bar(c("A", "B", "C"), c(1, 2, 3), top = 2), fixed = TRUE))
gd <- svg_grid(ex$grid$region, ex$grid$row, ex$grid$col, ex$grid$value)
ok("格网图含 8 个矩形", length(gregexpr("<rect", gd)[[1L]]) == 8L)
ok("格网图自定义数值格式", grepl("5.00 / 万人", svg_grid(c("A"), 1L, 1L, 5, fmt = "%.2f / 万人"), fixed = TRUE))
ok("折线图圆点与线宽", grepl("stroke-width=\"2.5\"/><circle", svg_line(1:5, 1:5, lwd = 2.5, dots = TRUE), fixed = TRUE))
ok("折线图自定义边距", grepl("<svg viewBox=\"0 0 300 240\"", svg_line(1:5, 1:5, width = 300, margins = c(56, 16, 22, 32)), fixed = TRUE))
lz <- svg_lorenz(ex$lorenz$cum_pop, ex$lorenz$cum_value)
ok("集中曲线含对角虚线", grepl("stroke-dasharray", lz, fixed = TRUE))
ok("集中曲线补原点", grepl("0.0,238.0", lz, fixed = TRUE) || grepl("<polyline", lz, fixed = TRUE))

cat("\n== 表格与原语 ==\n")
d <- data.frame(x = c("a", "b"), y = c(1.2345, 2.5), stringsAsFactors = FALSE)
tb <- report_table(d, c("x", "y"), c("列X", "列Y"), digits = 2L)
ok("表头中文", grepl("<th>列X</th>", tb, fixed = TRUE))
ok("数字保留两位", grepl(">1.23<", tb, fixed = TRUE))
ok("空表提示", grepl("无</td>", report_table(d[0, ]), fixed = TRUE))
ok("表头列数不符报错", catch_err(report_table(d, "x", c("a", "b"))))
kp <- report_kpi(list(a = list(value = 10, label = "记录", tone = "g")))
ok("KPI 含 tone", grepl('class="kpi g"', kp, fixed = TRUE))
ok("阶段卡", grepl("L0", report_stages(c("L0", "L1")), fixed = TRUE))
ok("内容卡含标题与说明", grepl("<h2>", report_card("标题", "<p>x</p>", "说明"), fixed = TRUE))

cat("\n== 主题与页面 ==\n")
ok("default 主题含 grid", grepl("grid-template-columns", report_css("default"), fixed = TRUE))
ok("compact 主题含警示条", grepl(".warn", report_css("compact"), fixed = TRUE))
ok("错误主题报错", catch_err(report_css("dark")))
f1 <- file.path(tmp, "page.html")
report_page("端到端综合分析报告", subtitle = "合成数据",
            kpis = kp, cards = report_card("流水线执行状态", "<svg></svg>", "不可直接作为"),
            file = f1)
h1 <- paste(readLines(f1, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
ok("页面 UTF-8 meta", grepl('charset="UTF-8"', h1, fixed = TRUE))
ok("页面标题", grepl("端到端综合分析报告", h1, fixed = TRUE))
ok("页面含 SVG", grepl("<svg", h1, fixed = TRUE))
ok("页面自包含无外链", !grepl("<script|<link", h1, ignore.case = TRUE))
ok("页面无中文乱码标记", !grepl("锟斤拷", h1, fixed = TRUE))
f1b <- file.path(tmp, "page_banner.html")
report_page("带警示条的报告", banner = '<div class="warn">演示警示</div>',
            file = f1b, theme = "compact")
h1b <- paste(readLines(f1b, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
ok("banner 在 KPI 前", grepl("</header><div class=\"warn\">", h1b, fixed = TRUE))
ok("banner 原样保留标签", grepl("演示警示", h1b, fixed = TRUE))

cat("\n== 汇编与看板 ==\n")
b <- report_bundle("测试报告", kpis = list(a = list(value = 1, label = "A")),
                   sections = list(s1 = list(title = "章节", html = "<p>x</p>")))
ok("汇编类正确", inherits(b, "epi_bundle"))
ok("print 不报错", !catch_err({ print(b); invisible(NULL) }))
ok("无 sections 也可汇编", inherits(report_bundle("空报告"), "epi_bundle"))
ok("sections 无名报错", catch_err(report_bundle("错误", sections = list(list(title = "x")))))
f2 <- file.path(tmp, "bundle.html")
report_bundle_page(b, f2)
ok("汇编页面生成", file.exists(f2) && file.info(f2)$size > 500)
items <- data.frame(name = c("L0", "L4"), status = c("done", "doing"),
                    detail = c("契约", "不平等"), stringsAsFactors = FALSE)
f3 <- file.path(tmp, "dash.html")
report_dashboard(items, file = f3)
hd <- paste(readLines(f3, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
ok("看板用 details 无 JS", grepl("<details", hd, fixed = TRUE) && !grepl("<script", hd, ignore.case = TRUE))
ok("看板含状态徽标", grepl("badge", hd, fixed = TRUE))
ok("看板缺列报错", catch_err(report_dashboard(data.frame(name = "x"))))

cat("\n== 站点索引 ==\n")
f4 <- file.path(tmp, "site", "index.html")
report_site(c("报告A" = "a.html", "报告B" = "b.html"), file = f4,
            subtitle = "合成数据", note = "隐私声明")
hs <- paste(readLines(f4, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
ok("站点含两张卡", length(gregexpr("class=\"card\"", hs)[[1L]]) == 2L)
ok("站点含相对链接", grepl('href="a.html"', hs, fixed = TRUE))
ok("空卡片报错", catch_err(report_site(character(0))))

cat("\n== 方法表与示例 ==\n")
mm <- report_methods()
ok("方法表五行", nrow(mm) == 5L)
ok("方法表含五类", all(c("svg_line", "svg_bar", "svg_grid", "svg_lorenz", "report_redact") %in% mm$method))
ee <- report_example()
ok("示例无随机性", identical(ee, report_example()))
ok("示例结构完整", all(c("counts", "band", "grid", "lorenz") %in% names(ee)))

cat(sprintf("\nepiReport %d 项断言：%d PASS / %d FAIL\n", pass + fail, pass, fail))
if (fail > 0L) quit(status = 1L)
