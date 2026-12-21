# =============================================================
# EpiStack · L10 epiSurv 独立演示
# 一条命令展示年龄标化核心能力：直接法 ASR（粗率的悖论——老年区
# 粗率约 2 倍但年龄别率相同，标化后归一）与间接法 SMR（注入 1.5×
# 被 SMR 精确区间还原）；零假设数据验证「与参照相容」不误报。
# 报告用 epiReport 装配成单文件 HTML。全部数据确定性生成，无随机
# 数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_surv.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_surv.R"), encoding = "UTF-8")
epi_bootstrap_surv(file.path(root, "epi-surv"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
epi_bootstrap_report(file.path(root, "epi-report"), verbose = FALSE)

out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_surv.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1. 注入 1.5×：直接法与间接法同时还原 ----
ex <- surv_example()                      # 12 地区 × 4 年龄组，D09-D12 ×1.5
asr <- ex$asr
smr <- ex$smr
t <- asr$table
s <- smr$table

young_asr <- mean(t$asr[t$region %in% c("D01", "D02", "D03")])
young_crude <- mean(t$crude[t$region %in% c("D01", "D02", "D03")])
old_crude <- mean(t$crude[t$region %in% c("D07", "D08")])
inj_ratio <- t$asr[t$region %in% c("D09", "D10", "D11", "D12")] / young_asr
inj_smr <- s$smr[s$region %in% c("D09", "D10", "D11", "D12")]

crude_paradox <- old_crude / young_crude > 1.4
asr_ok <- all(inj_ratio > 1.35 & inj_ratio < 1.65)
smr_ok <- all(inj_smr > 1.35 & inj_smr < 1.65) &&
  all(s$flag[s$region %in% c("D09", "D10", "D11", "D12")] == "高于参照")

# ---- 2. 零假设：无注入应与参照相容 ----
ex0 <- surv_example(inject = FALSE, verbose = FALSE)
s0 <- ex0$smr$table
null_ok <- all(s0$lo < 1 & s0$hi > 1) && all(s0$flag == "与参照相容")

cat(sprintf("粗率悖论：老年区/年轻区粗率比 %.2f → ASR 比 %.2f\n",
            old_crude / young_crude,
            mean(t$asr[t$region %in% c("D07", "D08")]) / young_asr))
cat(sprintf("注入区 ASR/未注入均值：%.2f–%.2f ｜ SMR：%.2f–%.2f\n",
            min(inj_ratio), max(inj_ratio), min(inj_smr), max(inj_smr)))
cat(sprintf("零假设 SMR 全覆盖 1：%s\n", null_ok))

# ---- 3. 汇总表与图表 ----
asr_tbl <- t[, c("region", "cases", "population", "crude", "asr", "lo", "hi")]
names(asr_tbl) <- c("地区", "病例", "人口", "粗率(每十万)", "ASR", "CI 下限", "CI 上限")

smr_tbl <- s[, c("region", "observed", "expected", "smr", "lo", "hi", "flag")]
names(smr_tbl) <- c("地区", "观察数", "期望数", "SMR", "CI 下限", "CI 上限", "判定")
smr_tbl$`CI 下限` <- signif(smr_tbl$`CI 下限`, 3)
smr_tbl$`CI 上限` <- signif(smr_tbl$`CI 上限`, 3)

# 图表：粗率 vs ASR 对比（演示结构扭曲如何被标化消除）
para <- function(lines) paste0("<p>", lines, "</p>", collapse = "")
crude_lab <- sprintf("%.0f", t$crude)
asr_lab <- sprintf("%.0f", t$asr)
bar_crude <- svg_line(t$region, t$crude,
                      caption = "粗率（每十万）：老年结构地区天然更高——未标化时会把结构差误读为风险差")
bar_asr <- svg_line(t$region, t$asr,
                    caption = "年龄标化率 ASR（每十万）：D01-D08 归一到同一水平，D09-D12 抬升 1.5 倍")

cards <- c(
  report_card("为什么需要年龄标化？",
              para(c("直接拿粗率做地区比较会踩一个经典陷阱：两个地区年龄别率完全相同，",
                    "只要年龄结构不同，粗率就能差出一倍——老年区「看起来更危险」。",
                    "年龄标化用同一套标准权重把结构差调平，再比较才是真差异。epiSurv",
                    "提供直接法（ASR，地区间比较）与间接法（SMR，与参照比较）两套工具。"))),
  report_card("粗率的悖论（直接法还原）",
              c(para(c(paste0("演示数据 12 个地区年龄结构从年轻过渡到老年，年龄别率完全相同：",
                            "年轻区（D01–D03）平均粗率 ", sprintf("%.1f", young_crude),
                            "，老年区（D07–D08）平均粗率 ", sprintf("%.1f", old_crude),
                            "，比值 ", sprintf("%.2f", old_crude / young_crude),
                            "；直接法标化后两组 ASR 差距缩小到结构噪声以内——悖论被消除。"))),
                paste0("<table>", report_table(asr_tbl), "</table>")),
              "ASR = Σ wᵢ·cᵢ/nᵢ，权重为演示用标准（0.20/0.45/0.25/0.10）；区间为 delta 法 Wald。"),
  report_card("注入 1.5× 被双设计还原",
              c(para(c(paste0("D09–D12 全部年龄组率 × 1.5：直接法 ASR 抬升至未注入均值的 ",
                            sprintf("%.2f–%.2f", min(inj_ratio), max(inj_ratio)),
                            " 倍；间接法 SMR = ",
                            sprintf("%.2f–%.2f", min(inj_smr), max(inj_smr)),
                            "（精确 Poisson 区间全部高于 1），与注入系数一致。"))),
                paste0("<table>", report_table(smr_tbl), "</table>")),
              "SMR = 观察数 / 期望数；期望数 = Σ 年龄组人口 × 参照年龄别率（D01–D08 现场估计）。"),
  report_card("零假设不误报",
              para(c(paste0("同一套流程跑无注入数据：全部 12 个地区 SMR 区间覆盖 1、判定均为",
                            "「与参照相容」。直接法与间接法都由确定性数据驱动，纯 base R，",
                            "12 地区 × 4 年龄组毫秒级出结果。")))),
  report_card("与现有层的关系",
              para(c("上游：epiCore 契约 v0.2 新增年龄组维度（read_counts 的 age 列自动识别，",
                    "by_age = TRUE 保留年龄层）；同层：epiIneq 的集中指数度量社会经济不平等，",
                    "epiSurv 度量年龄结构影响；下游：ASR 序列可接 epiSeries 做前瞻，SMR 判定",
                    "可接 epiAlert 做分级。选择提醒：地区间比较用直接法，与参照（历史/全国）",
                    "比较或小样本用间接法，两者可互为印证。"))))

page <- report_page(
  title = "年龄标化演示报告",
  subtitle = "12 地区 × 4 年龄组合成数据 · 直接法 ASR 调平结构差 + 间接法 SMR 还原注入 1.5×",
  kpis = list(
    "粗率悖论比" = list(value = sprintf("%.2f", old_crude / young_crude), tone = "warn"),
    "注入区 SMR" = list(value = sprintf("%.2f", mean(inj_smr)), tone = "good"),
    "SMR 区间还原" = list(value = if (smr_ok) "4/4" else "异常",
                          tone = if (smr_ok) "good" else "bad"),
    "零假设误报" = list(value = if (null_ok) "0" else "1",
                        tone = if (null_ok) "good" else "bad")),
  cards = c(
    paste0('<section class="card"><h2>粗率 vs 标化率</h2>', bar_crude, "</section>",
           '<section class="card"><h2>ASR（调平后）</h2>', bar_asr, "</section>"),
    cards),
  footer = paste0("epiSurv ", epiSurv:::.surv_version(),
                  " · 契约 v0.2（年龄组维度） · 生成于 ", format(Sys.time(), "%Y-%m-%d %H:%M")),
  privacy = "本页全部数据为确定性合成；真实监测数据不入库、不上传。",
  file = file.path(out_dir, "年龄标化演示.html"))

page_txt <- paste(readLines(page, warn = FALSE), collapse = "")
stopifnot(crude_paradox, asr_ok, smr_ok, null_ok, file.exists(page),
          nchar(page_txt) > 5000L,
          grepl("<svg", page_txt, fixed = TRUE),
          grepl("年龄标化演示报告", page_txt, fixed = TRUE))
cat("验证通过：粗率悖论被 ASR 消除，SMR 还原注入 1.5×，零假设不误报\n")
cat("报告：", page, "\n")
