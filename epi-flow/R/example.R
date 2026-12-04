# =============================================================
# epiFlow · 自包含示例：指纹缓存与增量重跑
# =============================================================

#' 跑一遍自包含编排示例
#'
#' 在临时目录里搭一个两阶段迷你流水线（生成合成数据 → 汇总成小报告），
#' 连续运行三次演示 targets 语义：第一次 ran，第二次 cached（输入指纹
#' 未变），第三次改动输入后 ran。全程 base R，不依赖 EpiStack 主仓。
#'
#' @param out_dir 演示产物目录；默认临时目录。
#' @return 命名列表（first / second / after_change，各为阶段结果）。
#' @export
flow_example <- function(out_dir = tempfile("epiflow-demo")) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  scr <- file.path(out_dir, "scripts")
  dir.create(scr, recursive = TRUE, showWarnings = FALSE)

  gen_script <- file.path(scr, "gen.R")
  writeLines(c(
    "# 阶段一：固定种子生成 30 行合成计数",
    "set.seed(20261110L)",
    "d <- data.frame(region = sprintf('R%02d', 1:15),",
    "                week = rep(1:2, each = 15),",
    "                count = sample(3:40, 30, replace = TRUE))",
    "write.csv(d, file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'gen_counts.csv'),",
    "          row.names = FALSE)"),
    gen_script, useBytes = TRUE)

  rep_script <- file.path(scr, "report.R")
  writeLines(c(
    "# 阶段二：按地区汇总并写出迷你报告（复用阶段一产物）",
    "p <- Sys.getenv('EPISTACK_PROJECT_ROOT')",
    "o <- Sys.getenv('EPISTACK_OUT_DIR')",
    "# 阶段一与阶段二的产物目录由 flow_run_all 统一分配：",
    "#   <out>/<stage>/；这里从阶段一目录读产物",
    "src <- file.path(dirname(o), 'gen', 'gen_counts.csv')",
    "d <- read.csv(src, stringsAsFactors = FALSE)",
    "agg <- aggregate(count ~ region, d, sum)",
    "html <- c('<!DOCTYPE html><html lang=\"zh-CN\"><head><meta charset=\"UTF-8\">',",
    "          '<title>epiFlow 迷你报告</title></head><body>',",
    "          '<h1>epiFlow 迷你报告</h1>',",
    "          sprintf('<p>地区数 %d，总计数 %d</p>', nrow(agg), sum(agg$count)),",
    "          '</body></html>')",
    "writeLines(enc2utf8(html), file.path(o, 'mini_report.html'), useBytes = TRUE)"),
    rep_script, useBytes = TRUE)

  plan <- list(
    plan_version = "demo", contract_version = "demo", seed = 20261110L,
    contract = "region, week, count",
    shared_inputs = c(gen_script, rep_script),
    pipelines = list(
      list(id = "gen", label = "生成合成计数", script = gen_script,
           layers = "L6", privacy = "synthetic",
           inputs = gen_script, outputs = "gen_counts.csv"),
      list(id = "report", label = "汇总迷你报告", script = rep_script,
           layers = "L6", privacy = "synthetic",
           inputs = rep_script, outputs = "mini_report.html")
    ))

  first  <- flow_run_all(plan, root = out_dir, out_dir = out_dir)
  second <- flow_run_all(plan, root = out_dir, out_dir = out_dir)

  # 改动输入脚本内容 → 指纹变化 → 强制重跑路径
  cat("# 输入规则变化：count 上限改为 50\n",
      append = TRUE, file = gen_script)
  after_change <- flow_run_all(plan, root = out_dir, out_dir = out_dir)

  .flow_log("== epiFlow 自包含示例 ==")
  .flow_log("第一次运行：", flow_summary(first)$ran, " ran / ",
            flow_summary(first)$cached, " cached")
  .flow_log("第二次运行：", flow_summary(second)$ran, " ran / ",
            flow_summary(second)$cached, " cached（指纹未变 → 增量跳过）")
  .flow_log("改动输入后：", flow_summary(after_change)$ran, " ran（指纹变化 → 重跑）")
  invisible(list(first = first, second = second, after_change = after_change,
                 out_dir = out_dir))
}
