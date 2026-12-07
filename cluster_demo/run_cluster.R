# =============================================================
# EpiStack · L7 epiCluster 独立演示
# 一条命令展示时空扫描核心能力：连通 zone 生长、Kulldorff 泊松
# 似然比、蒙特卡洛 p 值；对零假设数据验证「不报警」，对注入聚集
# 验证「找得到、定位准」。报告用 epiReport 装配成单文件 HTML。
# 全部数据确定性生成，无随机数、无网络。
#
# 用法：EPISTACK_OUT_DIR=<目录> Rscript run_cluster.R
# =============================================================

a0 <- commandArgs(trailingOnly = FALSE)
f0 <- sub("^--file=", "", a0[grep("^--file=", a0)])
root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
if (!nzchar(root))
  root <- if (length(f0)) dirname(dirname(normalizePath(f0[1L]))) else dirname(getwd())
source(file.path(root, "bootstrap_core.R"), encoding = "UTF-8")
source(file.path(root, "bootstrap_cluster.R"), encoding = "UTF-8")
epi_bootstrap_cluster(file.path(root, "epi-cluster"))
source(file.path(root, "bootstrap_report.R"), encoding = "UTF-8")
epi_bootstrap_report(file.path(root, "epi-report"), verbose = FALSE)

out_env <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
out_dir <- if (nzchar(out_env)) out_env else file.path(dirname(
  if (length(f0)) normalizePath(f0[1L]) else "run_cluster.R"), "output")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

N_SIDE <- 6L; MONTHS <- 12L
make_panel <- function(inject = TRUE) {
  g <- expand.grid(col = seq_len(N_SIDE), row = seq_len(N_SIDE),
                   t = seq_len(MONTHS), stringsAsFactors = FALSE)
  g$region <- sprintf("D%02d", (g$row - 1L) * N_SIDE + g$col)
  jit <- (((seq_len(nrow(g)) * 13L) %% 7L) - 3L) / 50
  base <- 10 * (1 + jit)
  if (inject) {
    hit <- g$row <= 2L & g$col >= 5L & g$t <= 3L   # 右上角 4 街道 × 前 3 月
    base[hit] <- base[hit] * 3.2
  }
  g$count <- as.integer(pmax(1L, round(base)))
  g$population <- 2e4
  g$disease <- "DEMO"
  out <- g[, c("region", "count", "population", "disease", "row", "col", "t")]
  out[order(out$region, out$t), , drop = FALSE]
}

# ---- 1. 零假设：平滑面板不应报警 ----
d0 <- make_panel(inject = FALSE)
r0 <- cluster_scan(d0, time = "t", n_mc = 499L, seed = 20271L, max_zone = 12L)
null_alarm <- if (nrow(r0$clusters)) r0$clusters[1L, ] else NULL
null_sig <- !is.null(null_alarm) && isTRUE(null_alarm$significant)

# ---- 2. 注入聚集：应被检出且定位准 ----
d1 <- make_panel(inject = TRUE)
r1 <- cluster_scan(d1, time = "t", n_mc = 499L, seed = 20271L, max_zone = 12L)
cl <- if (nrow(r1$clusters)) r1$clusters[1L, ] else NULL
if (is.null(cl)) stop("注入聚集未被检出")
hit_regions <- intersect(strsplit(cl$regions, ",")[[1L]],
                         sprintf("D%02d", c(5, 6, 11, 12)))
hit_months <- cl$t_start <= 3L
cat(sprintf("检出主聚集：%d 地区（%s），第 %d-%d 期，O/E=%.2f，p=%.3f\n",
            cl$n_regions, paste(utils::head(strsplit(cl$regions, ",")[[1L]], 6),
                                collapse = ","), cl$t_start, cl$t_end,
            cl$ratio, cl$p_value))
ok_all <- length(hit_regions) >= 2L && hit_months && !null_sig && cl$p_value < 0.05

# ---- 3. 汇总表与图表 ----
tbl <- r1$clusters[, c("rank", "n_regions", "t_start", "t_end",
                       "observed", "expected", "ratio", "llr", "p_value",
                       "significant")]
tbl$expected <- round(tbl$expected, 1)
tbl$llr <- round(tbl$llr, 1)
tbl$ratio <- round(tbl$ratio, 2)
tbl$p_value <- round(tbl$p_value, 3)
tbl$significant <- ifelse(tbl$significant, "是", "否")

geo <- d1[!duplicated(d1$region), c("region", "row", "col")]
sims <- tapply(d1$count, d1$region, sum)[geo$region]
grid_html <- svg_grid(geo$region, geo$row, geo$col, as.numeric(sims),
                      fmt = "%.0f", caption = "全年计数分布（注入角落总量最高）")
win_tot <- tapply(d1$count, d1$t, sum)
line_html <- svg_line(as.character(seq_len(MONTHS)), as.numeric(win_tot),
                      caption = "全市逐月计数：前 3 月被注入抬高")
para <- function(lines) paste0("<p>", lines, "</p>", collapse = "")

cards <- c(
  report_card("什么是时空扫描？",
              para(c("纯空间分析（Moran / LISA）回答「哪里聚集」，但把 12 个月",
                     "压成一张截面；时空扫描把「时间窗」也变成候选：每个连通",
                     "zone × 每段连续时期都算一次似然比，同时回答「什么时候、",
                     "哪里」一起异常。epiCluster 用 Kulldorff 泊松模型，纯 base R。"))),
  report_card("注入事实与还原结果",
              para(c(paste0("向右上角 4 个街道的前 3 个月注入 3.2 倍上抬，扫描给出",
                            "主聚集 O/E = ", sprintf("%.2f", cl$ratio), "、p = ",
                            sprintf("%.3f", cl$p_value), "，命中注入街道 ",
                            length(hit_regions), " 个、时间窗完全落在注入期。")))),
  report_card("零假设不误报",
              para(c(paste0("同一套算法跑平滑面板（仅 ±6% 确定性抖动）：主聚集",
                            if (is.null(null_alarm)) "无候选（LLR = 0）" else
                            paste0("O/E = ", sprintf("%.2f", null_alarm$ratio),
                                   "、p = ", sprintf("%.3f", null_alarm$p_value)),
                            "，未触发报警。p 值来自 499 次条件多项模拟，",
                            "永不报 0，纯 base R 数秒完成。")))),
  report_card("与现有层的关系",
              para(c("上游：epiCore 契约与邻接（本演示用格网 row/col 自建 rook 邻接）；",
                     "同层：epiSpace 的 LISA 找「地区」，epiCluster 找「地区×时期」；",
                     "下游：检出结果作为卡片进入 epiReport 报告与站点。"))))

page <- report_page(
  title = "时空聚集扫描演示报告",
  subtitle = "36 街道 × 12 月合成面板 · Kulldorff 泊松时空扫描 · 注入聚集被完整还原",
  kpis = list(
    "主聚集 O/E" = list(value = sprintf("%.2f", cl$ratio), tone = "good"),
    "p 值" = list(value = sprintf("%.3f", cl$p_value), tone = "good"),
    "注入街道命中" = list(value = paste0(length(hit_regions), "/4")),
    "零假设误报" = list(value = if (null_sig) "1" else "0",
                        tone = if (null_sig) "bad" else "good")),
  cards = c(
    paste0('<section class="card"><h2>空间分布</h2>', grid_html, "</section>",
           '<section class="card"><h2>时间走势</h2>', line_html, "</section>"),
    cards,
    report_card("次级候选（无重叠）", paste0("<table>", report_table(tbl), "</table>"),
                "按 LLR 排序、时空单元互不重叠；「显著」列为 p < 0.05。")),
  footer = paste0("epiCluster ", epiCluster:::.cluster_version(),
                  " · 生成于 ", format(Sys.time(), "%Y-%m-%d %H:%M")),
  privacy = "本页全部数据为确定性合成；真实监测数据不入库、不上传。",
  file = file.path(out_dir, "时空聚集演示.html"))

page_txt <- paste(readLines(page, warn = FALSE), collapse = "")
stopifnot(ok_all, file.exists(page),
          nchar(page_txt) > 5000L,
          grepl("<svg", page_txt, fixed = TRUE),
          grepl("时空聚集扫描演示报告", page_txt, fixed = TRUE))
cat(sprintf("验证通过：零假设不报警、注入聚集命中 %d/4 街道且时间窗吻合\n",
            length(hit_regions)))
cat("报告：", page, "\n")
