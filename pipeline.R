# =============================================================
# EpiStack · 主仓统一编排入口（薄封装，L6 epiFlow 正式实现）
#
# 用法：
#   Rscript pipeline.R                 # 跑合成数据流水线（CI 安全，默认）
#   Rscript pipeline.R --all          # 额外跑私有面板链路（仅本地有配置时）
#   Rscript pipeline.R --check        # 跑链路 + golden 集成冒烟测试
#   Rscript pipeline.R --force        # 忽略指纹缓存，强制重跑
#   Rscript pipeline.R --list         # 只打印分层计划
#   Rscript pipeline.R --out <目录>   # 自定义产物目录（默认 pipeline_out/）
#
# 设计：编排语义（指纹缓存 / 增量重跑 / manifest / 报告站）已全部
# 收进 L6 正式包 epiFlow（2027-08 起 current_impl=formal）；
# 本文件只保留主仓特有的东西：站点卡片清单与入口横幅。
# 默认只跑纯模拟数据；私有面板链路只在本地执行，产物不入库、不发布。
# =============================================================

cli_args <- commandArgs(trailingOnly = TRUE)
a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(normalizePath(f0[1L])) else getwd()

source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_flow.R"), encoding = "UTF-8")
flow_mode <- epi_bootstrap_flow(file.path(root, "epi-flow"), verbose = TRUE)

flag <- function(x) x %in% cli_args
ix_out <- match("--out", cli_args)
out_root <- if (!is.na(ix_out) && length(cli_args) >= ix_out + 1L)
  cli_args[ix_out + 1L] else file.path(root, "pipeline_out")

plan <- flow_plan(root)

# ---------------- --list：只打印计划 ----------------
if (flag("--list")) {
  print(plan)
  quit(save = "no", status = 0L, runLast = FALSE)
}

# 面向读者的路径显示：清单与日志只记录相对路径，不把本机目录写进产物
rel_path <- function(path) {
  p <- normalizePath(path, winslash = "/", mustWork = FALSE)
  b <- normalizePath(root, winslash = "/", mustWork = FALSE)
  if (startsWith(paste0(p, "/"), paste0(b, "/")))
    paste0(".", substring(p, nchar(b) + 1L)) else p
}

# ---------------- 运行 ----------------
flow_ver <- if (requireNamespace("epiFlow", quietly = TRUE))
  as.character(utils::packageVersion("epiFlow")) else "0.1.0(source)"
cat(sprintf("EpiStack pipeline ｜ epiFlow %s ｜ R %s ｜ 契约 v%s ｜ 产物 %s\n",
            paste0("v", flow_ver), getRversion(),
            plan$contract_version, rel_path(out_root)))
results <- flow_run_all(plan, root = root, out_dir = out_root,
                        which = if (flag("--all")) "all" else "synthetic",
                        force = flag("--force"))
sm <- flow_summary(results)

# ---------------- golden 冒烟测试 ----------------
smoke <- NULL
if (flag("--check")) {
  cat("\n== 集成冒烟测试（golden 比对） ==\n")
  smoke <- flow_check(file.path(root, "tests", "smoke_e2e.R"), root = root)
}

# ---------------- 静态报告站（主仓特有：卡片清单） ----------------
site_dir <- flow_site(
  site_dir = file.path(out_root, "site"),
  files = c(
    "report.html"          = file.path(out_root, "vertical_slice", "端到端演示报告.html"),
    "alert-report.html"    = file.path(out_root, "alert_l2", "预警单_回溯.html"),
    "space-report.html"    = file.path(out_root, "space_l3", "空间分析单.html"),
    "ineq-report.html"     = file.path(out_root, "ineq_l4", "不平等分析单.html"),
    "robust-report.html"   = file.path(out_root, "robust_l35", "稳健性体检报告.html"),
    "report-capability.html" = file.path(out_root, "report_l5", "能力演示报告.html"),
    "report-flow.html"     = file.path(out_root, "flow_l6", "流水线演示.html"),
    "cluster.html"        = file.path(out_root, "cluster_l7", "时空聚集演示.html"),
    "eval-report.html"     = file.path(out_root, "eval_l8", "效果评估演示.html"),
    "series-report.html"   = file.path(out_root, "series_l9", "前瞻预测演示.html"),
    "surv-report.html"     = file.path(out_root, "surv_l10", "年龄标化演示.html"),
    "pilot.html"           = file.path(out_root, "pilot_v1", "全层集成试点报告.html"),
    "dashboard.html"       = file.path(out_root, "report_l5", "看板.html"),
    "demo-report.html"     = file.path(out_root, "panel_demo", "面板分析报告_模拟.html"),
    "kanban.html"          = file.path(root, "项目进展看板.html"),
    "kanban_data.js"       = file.path(root, "kanban_data.js")
  ),
  cards = data.frame(
    href = c("report.html", "alert-report.html", "space-report.html",
             "ineq-report.html", "robust-report.html", "report-capability.html",
             "report-flow.html", "cluster.html", "eval-report.html",
             "series-report.html", "surv-report.html", "pilot.html", "demo-report.html", "kanban.html"),
    title = c("端到端演示报告", "预警单（回溯）", "空间分析单",
              "不平等分析单", "稳健性体检报告", "报告层能力演示",
              "编排层能力演示", "时空聚集扫描演示", "效果评估演示",
              "前瞻预测演示", "年龄标化演示", "v1.0 全层集成试点", "模拟面板演示报告", "交付看板"),
    desc = c("合成数据 · 六层链路 · 单文件离线 HTML",
             "31 地区月报 · 季节性基线带 · 注入暴发命中",
             "4×4 合成格网 · 全局 Moran · LISA 热点",
             "4×4 合成格网 · CI / SII · 分解 · 可达性",
             "6×6 合成格网 · MAUP / 权重 / Conley SE / 多重比较",
             "四类内联 SVG · 单文件装配 · 无 JS 看板 · 脱敏",
             "指纹缓存 · 增量重跑 · 统一 manifest",
             "36 街道 × 12 月 · Kulldorff 时空扫描 · 零假设对照",
             "12 地区 × 48 月 · ITS + DiD · 平行趋势检验",
             "12 地区 × 48 月 · NB2 前瞻 + 滚动回测 · 区间覆盖",
             "12 地区 × 4 年龄组 · ASR + SMR · 零假设对照",
             "36 街道 × 24 月 × 2 病种 · L1→L5 一条链路",
             "31 地区面板 · 预警 / 空间 / 不平等 · 纯合成",
             "各层任务、版本里程碑与更新记录"),
    stringsAsFactors = FALSE
  ),
  results = results,
  title = "EpiStack · 示例报告站",
  subtitle = paste0("传染病监测数据的分析链路 ｜ 契约 v", plan$contract_version,
                    " ｜ 生成于 ", format(Sys.time(), "%Y-%m-%d %H:%M")),
  privacy = paste0('<b>隐私声明：</b>本页所有报告均基于<b>内置模拟数据</b>，',
                   '不含任何真实观测记录。私有数据及其分析报告只在本地运行，',
                   '不入库、不上传、不发布。')
)

# ---------------- 统一 manifest ----------------
manifest <- flow_manifest(results, plan, args = cli_args, smoke = smoke,
                          site = list(path = rel_path(site_dir),
                                      privacy = "仅合成数据报告与看板；真实数据链路产物不发布"))
flow_manifest_write(manifest, file.path(out_root, "pipeline_manifest.json"))

# ---------------- 收尾 ----------------
cat(sprintf("\n编排完成：%d 个阶段（%d ran / %d cached / %d skipped / %d failed）｜ 站点 %s\n",
            sm$total, sm$ran, sm$cached, sm$skipped, sm$failed, rel_path(site_dir)))
smoke_bad <- !is.null(smoke) &&
  (!isTRUE(smoke$ok) ||
     (is.numeric(smoke$fail) && !is.na(smoke$fail) && smoke$fail > 0L))
if (sm$failed > 0L || smoke_bad)
  quit(save = "no", status = 1L, runLast = FALSE)
