# =============================================================
# EpiStack · L8 epiEval 独立演示
# 一条命令展示干预效果评估核心能力：ITS（分段准泊松：水平变化 +
# 斜率变化 + 调和季节项）与 DiD（双向固定效应 + 平行趋势检验）。
# 同一份注入（处理组 R09–R12 自第 37 期起水平 1.40 + 斜率 1.012）
# 同时被两种设计还原；零假设数据验证「没有效果时两项检验都不显著」。
# 报告用 epiReport 装配成单文件 HTML。全部数据确定性生成，无随机
# 数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_eval.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_eval.R"), encoding = "UTF-8")
epi_bootstrap_eval(file.path(root, "epi-eval"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
epi_bootstrap_report(file.path(root, "epi-report"), verbose = FALSE)

out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_eval.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. 注入干预：ITS 与 DiD 同时还原 ----
ex <- eval_example()                      # 12 地区 × 48 期，注入第 37 期起
its <- ex$result_its
did <- ex$result_did
co <- its$coefs
lv <- co[co$term == "post", ]             # 水平变化
sl <- co[co$term == "tc:post", ]          # 斜率变化
ef <- did$effect

its_ok <- abs(lv$rr - 1.40) < 0.08 * 1.40 && lv$rr_lo > 1
did_ok <- ef$rr > 1.30 && ef$rr < 1.65 && ef$p_value < 0.05 &&
  isTRUE(did$pre_trend$parallel)

# ---- 2. 零假设：无干预不应显著 ----
ex0 <- eval_example(inject = FALSE)
lv0 <- ex0$result_its$coefs[ex0$result_its$coefs$term == "post", ]
ef0 <- ex0$result_did$effect
null_sig <- (lv0$p_value < 0.05) || (ef0$p_value < 0.05)
null_ok <- !null_sig

cat(sprintf("ITS  水平变化 RR=%.3f [%s, %s]｜斜率变化 RR=%.4f\n",
            lv$rr, formatC(lv$rr_lo, format = "f", digits = 2),
            formatC(lv$rr_hi, format = "f", digits = 2), sl$rr))
cat(sprintf("DiD  处理后 RR=%.3f [%s, %s]｜平行趋势 p=%.3f\n",
            ef$rr, formatC(ef$rr_lo, format = "f", digits = 2),
            formatC(ef$rr_hi, format = "f", digits = 2),
            did$pre_trend$p_value))
cat(sprintf("零假设  ITS p=%.3f｜DiD p=%.3f\n", lv0$p_value, ef0$p_value))

# ---- 3. 汇总表与图表 ----
its_tbl <- co[, c("label", "rr", "rr_lo", "rr_hi", "p_value")]
names(its_tbl) <- c("效应", "RR", "CI 下限", "CI 上限", "p 值")
its_tbl[, 2:4] <- round(its_tbl[, 2:4], 3)
its_tbl[, 5] <- signif(its_tbl[, 5], 3)

did_tbl <- ef[, c("label", "rr", "rr_lo", "rr_hi", "p_value")]
names(did_tbl) <- c("效应", "RR", "CI 下限", "CI 上限", "p 值")
did_tbl[, 2:4] <- round(did_tbl[, 2:4], 3)
did_tbl[, 5] <- signif(did_tbl[, 5], 3)

# 处理组聚合序列（ITS）：观测 vs 干预时点标记
tr <- ex$data[ex$data$region %in% ex$treated_regions, ]
agg <- aggregate(count ~ t, data = tr, sum)
its_line <- svg_line(its$series$tlabel, its$series$observed,
                     caption = "处理组（R09–R12）逐期计数：第 37 期起注入抬升（虚线为干预时点，见正文）")
# DiD 分组率对比
gp <- did$group_period
two_line <- svg_line(gp$tlabel, gp$rate_treated,
                     caption = "处理组 vs 对照组逐期率（处理组线）：对照组吸收共同冲击")

para <- function(lines) paste0("<p>", lines, "</p>", collapse = "")
fmt_p <- function(p) if (p < 2e-16) "&lt;2e-16" else sprintf("%.3f", p)

cards <- c(
  report_card("什么是干预效果评估？",
              para(c("预警（epiAlert）回答「有没有异常」，时空扫描（epiCluster）回答",
                     "「何时何地聚集」，效果评估（epiEval）回答最后一步：「干预之后，",
                     "计数真的变了吗、变了多少？」提供两种互补设计：ITS 适合只有",
                     "干预点前后序列的场景，同时估计水平与斜率变化；DiD 需要",
                     "「处理地区 vs 对照地区」面板，用对照组吸收全市共同冲击。"))),
  report_card("ITS 还原结果",
              c(para(c(paste0("对处理组逐期序列拟合分段准泊松模型（含两阶调和季节项）：",
                              "干预首期水平变化 RR = ", sprintf("%.3f", lv$rr),
                              "（95% CI ", sprintf("%.2f–%.2f", lv$rr_lo, lv$rr_hi),
                              "），与注入的 1.40 一致；干预后斜率变化 RR = ",
                              sprintf("%.4f", sl$rr), "/期，与注入的 1.012 吻合。"))),
                paste0("<table>", report_table(its_tbl), "</table>")),
              "RR = 率比（指数化系数）；CI 为 95% 置信区间。"),
  report_card("DiD 还原结果",
              c(para(c(paste0("全面板双向固定效应模型：处理组干预后相对抬升 RR = ",
                              sprintf("%.3f", ef$rr), "（p ", fmt_p(ef$p_value),
                              "）。干预前平行趋势检验 p = ",
                              sprintf("%.2f", did$pre_trend$p_value),
                              "，不拒绝平行——DiD 的识别假设成立，效应可读。"))),
                paste0("<table>", report_table(did_tbl), "</table>"))),
  report_card("零假设不误报",
              para(c(paste0("同一套流程跑无干预数据：ITS 水平变化 p = ",
                            sprintf("%.3f", lv0$p_value), "、DiD 效应 p = ",
                            sprintf("%.3f", ef0$p_value), "，均不显著。两个模型都由",
                            " stats::glm 完成，纯 base R，48 期 × 12 地区秒级出结果。")))),
  report_card("与现有层的关系",
              para(c("上游：epiCore 契约（region / 时期 / count / population）直接传入，",
                     "人口自动作为 offset；同层：epiRobust 的稳健 SE 可用于横向校核；",
                     "下游：效应表（$coefs / $effect / $group_period）进入 epiReport",
                     "卡片与站点。识别提醒：DiD 先看平行趋势，ITS 先看干预前后期数是否足够。"))))

page <- report_page(
  title = "干预效果评估演示报告",
  subtitle = paste0("12 地区 × 48 期合成面板 · ITS + DiD 双设计还原同一注入（水平 1.40 / 斜率 1.012）"),
  kpis = list(
    "ITS 水平变化 RR" = list(value = sprintf("%.2f", lv$rr), tone = "good"),
    "DiD 处理后 RR" = list(value = sprintf("%.2f", ef$rr), tone = "good"),
    "平行趋势 p" = list(value = sprintf("%.2f", did$pre_trend$p_value),
                        tone = if (did$pre_trend$parallel) "good" else "bad"),
    "零假设误报" = list(value = if (null_sig) "1" else "0",
                        tone = if (null_sig) "bad" else "good")),
  cards = c(
    paste0('<section class="card"><h2>ITS 序列</h2>', its_line, "</section>",
           '<section class="card"><h2>DiD 分组率</h2>', two_line, "</section>"),
    cards),
  footer = paste0("epiEval ", epiEval:::.eval_version(),
                  " · 生成于 ", format(Sys.time(), "%Y-%m-%d %H:%M")),
  privacy = "本页全部数据为确定性合成；真实评估数据不入库、不上传。",
  file = file.path(out_dir, "效果评估演示.html"))

page_txt <- paste(readLines(page, warn = FALSE), collapse = "")
stopifnot(its_ok, did_ok, null_ok, file.exists(page),
          nchar(page_txt) > 5000L,
          grepl("<svg", page_txt, fixed = TRUE),
          grepl("干预效果评估演示报告", page_txt, fixed = TRUE))
cat("验证通过：ITS 与 DiD 同时还原注入，零假设不误报\n")
cat("报告：", page, "\n")
