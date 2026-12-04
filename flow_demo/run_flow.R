# =============================================================
# EpiStack · L6 epiFlow 独立演示
# 一条命令展示编排层核心能力：声明式迷你计划、输入指纹缓存
# （targets skip-if-unchanged）、增量重跑、统一 manifest 与
# 静态报告站，并用 epiReport 把本次演示装配成单文件 HTML。
# 全部数据来自固定种子，确定性生成、无随机数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_flow.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_flow.R"), encoding = "UTF-8")
flow_mode <- epi_bootstrap_flow(file.path(root, "epi-flow"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
epi_bootstrap_report(file.path(root, "epi-report"), verbose = FALSE)

t_start <- Sys.time()
out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_flow.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. 搭一个三阶段迷你流水线（脚本写在演示产物目录下的 scripts/） ----
scr <- file.path(out_dir, "scripts")
dir.create(scr, recursive = TRUE, showWarnings = FALSE)
mini <- file.path(out_dir, "mini")        # 迷你流水线自己的产物目录

gen_script <- file.path(scr, "01_gen.R")
writeLines(c(
  "# 阶段一：固定种子生成 5 地区 x 8 周合成计数",
  "set.seed(20261110L)",
  "d <- expand.grid(region = sprintf('R%02d', 1:5), week = 1:8)",
  "d$count <- sample(4:60, nrow(d), replace = TRUE)",
  "write.csv(d, file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'counts.csv'),",
  "          row.names = FALSE)"),
  gen_script, useBytes = TRUE)

alert_script <- file.path(scr, "02_alert.R")
writeLines(c(
  "# 阶段二：读阶段一产物，周计数超过 40 记为一条信号",
  "src <- file.path(dirname(Sys.getenv('EPISTACK_OUT_DIR')), 'gen', 'counts.csv')",
  "d <- read.csv(src, stringsAsFactors = FALSE)",
  "sig <- d[d$count > 40, ]",
  "write.csv(sig, file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'signals.csv'),",
  "          row.names = FALSE)"),
  alert_script, useBytes = TRUE)

report_script <- file.path(scr, "03_report.R")
writeLines(c(
  "# 阶段三：把信号数写成一个迷你汇总",
  "sig <- read.csv(file.path(dirname(Sys.getenv('EPISTACK_OUT_DIR')),",
  "                          'alert', 'signals.csv'), stringsAsFactors = FALSE)",
  "writeLines(paste('n_signals =', nrow(sig)),",
  "           file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'summary.txt'))"),
  report_script, useBytes = TRUE)

mini_plan <- list(
  plan_version = "demo-0.1", contract_version = "0.1.0", seed = 20261110L,
  contract = "region, week, count",
  shared_inputs = c(gen_script, alert_script, report_script),
  pipelines = list(
    list(id = "gen", label = "生成合成计数", script = gen_script,
         layers = "L6", privacy = "synthetic",
         inputs = gen_script, outputs = "counts.csv"),
    list(id = "alert", label = "阈值信号抽取", script = alert_script,
         layers = "L6", privacy = "synthetic",
         inputs = alert_script, outputs = "signals.csv"),
    list(id = "report", label = "迷你清单汇总", script = report_script,
         layers = "L6", privacy = "synthetic",
         inputs = report_script, outputs = "summary.txt")
  ))

# ---- 2. 连跑三轮：ran → cached → 改输入后 ran ----
r1 <- flow_run_all(mini_plan, root = out_dir, out_dir = mini)
r2 <- flow_run_all(mini_plan, root = out_dir, out_dir = mini)
s1 <- flow_summary(r1); s2 <- flow_summary(r2)
stopifnot(s1$ran == 3L, s2$cached == 3L)          # 第二轮应全部命中缓存

cat("# 演示输入变化：信号阈值 40 提到 30\n", append = TRUE, file = alert_script)
r3 <- flow_run_all(mini_plan, root = out_dir, out_dir = mini)
s3 <- flow_summary(r3)
stopifnot(s3$ran == 3L)                            # 指纹变化 → 全链重跑

chg <- flow_changes(mini_plan, root = out_dir, out_dir = mini)

# ---- 3. 统一 manifest（迷你版） ----
mani <- flow_manifest(r3, mini_plan,
                      args = "flow_demo/run_flow.R",
                      smoke = NULL,
                      site = list(path = "mini/site", privacy = "仅合成数据"))
flow_manifest_write(mani, file.path(out_dir, "flow_metrics.json"))

# ---- 4. 静态报告站（迷你版） ----
flow_site(file.path(out_dir, "site"),
          files = c("summary.txt" = file.path(mini, "report", "summary.txt")),
          cards = data.frame(
            href = c("../mini/gen/counts.csv", "../mini/alert/signals.csv"),
            title = c("合成计数", "阈值信号"), desc = c("5 地区 x 8 周", "count > 30"),
            stringsAsFactors = FALSE),
          results = r3,
          title = "epiFlow 迷你编排演示站",
          subtitle = paste0("三阶段流水线 ｜ 种子 20261110 ｜ ",
                            format(Sys.time(), "%Y-%m-%d %H:%M")))

# ---- 5. 用 epiReport 装配单文件演示报告 ----
para <- function(lines) paste0('<p>', lines, '</p>', collapse = "")
runs <- data.frame(
  轮次 = c("第一次", "第二次", "第三次(改输入)"),
  阶段数 = rep(3L, 3),
  状态 = c(paste0(s1$ran, " ran / ", s1$cached, " cached"),
           paste0(s2$ran, " ran / ", s2$cached, " cached"),
           paste0(s3$ran, " ran / ", s3$cached, " cached")),
  耗时秒 = c(s1$elapsed_sec, s2$elapsed_sec, s3$elapsed_sec),
  stringsAsFactors = FALSE)
kpis <- list(
  cached = list(value = s2$cached, label = "第二轮命中缓存", tone = "g"),
  reran  = list(value = s3$ran, label = "改输入后重跑", tone = "o"),
  total  = list(value = length(mani$stages), label = "迷你阶段数", tone = "b"))
cards <- c(
  report_card("什么是输入指纹缓存？",
              para(c("每个阶段对「自身脚本 + 共享输入」取 MD5 指纹，与 state.json 里",
                     "上次运行的指纹比对：一致且产物齐全就整段跳过，一行脚本都不执行。",
                     "这就是 targets 的 skip-if-unchanged 语义，epiFlow 用 base R 复现，",
                     "断网、只装 base R 也能增量重跑。"))),
  report_card("三轮演示的结论",
              para(c("第二次运行 3 个阶段全部 cached（0.00 秒级）；第三次只改了",
                     "阈值一行，三个阶段的指纹全部失效、全链重跑。缓存粒度是",
                     "「阶段」而非「数据行」，正好匹配月度批处理的节奏。"))),
  report_card("试运行：flow_changes()",
              para(c("不执行任何脚本就能回答「下次跑会有几个阶段要重跑」，",
                     paste0("当前迷你计划：", nrow(chg), " 个阶段，状态为 ",
                            paste(chg$status, collapse = " / "), "。")))))
tbl_html <- paste0('<h3>三轮运行结果对比</h3><table>', report_table(runs), '</table>')
flow_ver <- if (exists(".flow_version", where = globalenv(), inherits = FALSE))
  .flow_version() else as.character(utils::packageVersion("epiFlow"))
page <- report_page(
  title = "epiFlow 编排层能力演示",
  subtitle = c("L6 · 声明式分层计划 → 指纹缓存 → 增量重跑 → 统一 manifest → 报告站",
               paste0("演示由 epiFlow（加载方式 ", flow_mode, "）驱动，",
                      "全部为固定种子合成数据")),
  kpis = report_kpi(kpis),
  cards = c(cards, paste0('<div class="card">', tbl_html, '</div>')),
  footer = paste0("epiFlow ", flow_ver, " · 生成于 ",
                  format(Sys.time(), "%Y-%m-%d %H:%M")),
  file = file.path(out_dir, "流水线演示.html"),
  privacy = "本报告全部基于内置合成数据，不含任何真实观测记录。")

stopifnot(file.exists(file.path(out_dir, "流水线演示.html")),
          file.exists(file.path(out_dir, "flow_metrics.json")),
          file.exists(file.path(out_dir, "site", "index.html")))
cat(sprintf("[flow_l6] DONE ｜ 三轮演示 ran/cached=%d/%d → %d/%d → %d/%d ｜ %.2f 秒\n",
            s1$ran, s1$cached, s2$ran, s2$cached, s3$ran, s3$cached,
            as.numeric(difftime(Sys.time(), t_start, units = "secs"))))
