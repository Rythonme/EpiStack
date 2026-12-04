# =============================================================
# epiFlow 单元测试（base R，零第三方依赖）
# 运行：Rscript tests/test_epi_flow.R
# =============================================================
a <- commandArgs(trailingOnly = FALSE)
f <- sub("^--file=", "", a[grep("^--file=", a)])
here <- if (length(f)) dirname(normalizePath(f[1L])) else getwd()
pkg_dir <- normalizePath(file.path(here, ".."))

if (requireNamespace("epiFlow", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiFlow))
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
tmp <- tempfile("epiflow-"); dir.create(tmp, showWarnings = FALSE)

cat("\n== JSON 读写 ==\n")
obj <- list(a = 1L, b = "中文字符", c = list(d = TRUE, e = NULL), f = c(1.5, 2.5))
jp <- file.path(tmp, "state", "x.json")
flow_state_write(obj, jp)
back <- flow_state_read(jp)
ok("JSON 往返保留中文", identical(back$b, "中文字符"))
ok("JSON 往返保留嵌套", identical(back$c$d, TRUE))
ok("JSON 往返保留数值", identical(unlist(back$f), c(1.5, 2.5)))
ok("缺失文件返回空列表", identical(flow_state_read(file.path(tmp, "nope.json")), list()))
corrupt <- file.path(tmp, "corrupt.json")
writeLines("{broken json", corrupt)
ok("损坏文件返回空列表", identical(flow_state_read(corrupt), list()))

cat("\n== 输入指纹 ==\n")
f1 <- file.path(tmp, "input1.txt"); writeLines("hello", f1)
f2 <- file.path(tmp, "input2.txt"); writeLines("world 中文", f2)
fp1 <- flow_fingerprint(c(f1, f2), tmp)
ok("指纹是单个字符串", is.character(fp1) && length(fp1) == 1L && nzchar(fp1))
ok("指纹含中文文件内容不受影响", grepl("input1.txt=", fp1, fixed = TRUE))
ok("内容不变指纹稳定", identical(fp1, flow_fingerprint(c(f1, f2), tmp)))
ok("顺序影响指纹", !identical(fp1, flow_fingerprint(c(f2, f1), tmp)))
writeLines("changed", f1)
ok("内容变化指纹变化", !identical(fp1, flow_fingerprint(c(f1, f2), tmp)))
ok("缺失文件记 MISSING", grepl("no_such_file.txt=MISSING",
                               flow_fingerprint("no_such_file.txt", tmp), fixed = TRUE))

cat("\n== 计划加载 ==\n")
plan_file <- file.path(tmp, "pipeline_plan.R")
writeLines(c(
  "EPI_STACK_PLAN <- list(",
  "  plan_version = '9.9', contract_version = '0.1.0', seed = 1L,",
  "  contract = 'date, region, count, population, disease',",
  "  shared_inputs = character(0),",
  "  layers = list(list(id='L0', name='x', role='r',",
  "                     current_impl='formal', impl='x/R/*.R',",
  "                     satellite='x', since='2026-11')),",
  "  pipelines = list(list(id='p1', label='P1', script='s1.R',",
  "                        layers='L0', privacy='synthetic',",
  "                        inputs = 's1.R', outputs = 'out.txt')))"
  ), plan_file, useBytes = TRUE)
plan <- flow_plan(tmp, plan_file)
ok("计划加载返回类", inherits(plan, "epi_flow_plan"))
ok("print 不报错", !catch_err(print(plan)))
ok("缺失计划文件报错", catch_err(flow_plan(tmp, file.path(tmp, "none.R"))))
bad_plan <- file.path(tmp, "bad_plan.R")
writeLines("EPI_STACK_PLAN <- list(a=1)", bad_plan)
ok("无 pipelines 的计划报错", catch_err(flow_plan(tmp, bad_plan)))

cat("\n== 单阶段执行与缓存 ==\n")
s1 <- file.path(tmp, "s1.R")
writeLines("writeLines('done', file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'out.txt'))",
           s1, useBytes = TRUE)
p1 <- plan$pipelines[[1L]]
r1 <- flow_run(p1, root = tmp, out_dir = tmp, state = list(), verbose = FALSE)
ok("首跑状态 ran", identical(r1$status, "ran"))
ok("阶段产物已写盘", file.exists(file.path(tmp, "p1", "out.txt")))
r2 <- flow_run(p1, root = tmp, out_dir = tmp,
               state = list(p1 = list(fingerprint = r1$fingerprint)),
               verbose = FALSE)
ok("指纹未变 → cached", identical(r2$status, "cached"))
r3 <- flow_run(p1, root = tmp, out_dir = tmp,
               state = list(p1 = list(fingerprint = r1$fingerprint)),
               force = TRUE, verbose = FALSE)
ok("force 覆盖缓存 → ran", identical(r3$status, "ran"))
unlink(file.path(tmp, "p1", "out.txt"))
r4 <- flow_run(p1, root = tmp, out_dir = tmp,
               state = list(p1 = list(fingerprint = r1$fingerprint)),
               verbose = FALSE)
ok("产物缺失 → 重新执行", identical(r4$status, "ran"))

bad <- file.path(tmp, "bad.R")
writeLines("stop('故意失败')", bad, useBytes = TRUE)
pb <- list(id = "bad", label = "坏脚本", script = bad, outputs = "never.txt",
           privacy = "synthetic")
rb <- flow_run(pb, root = tmp, out_dir = tmp, verbose = FALSE)
ok("脚本报错 → failed", identical(rb$status, "failed"))
ok("失败信息带回", grepl("故意失败", rb$error, fixed = TRUE))

cat("\n== requires 缺失跳过 ==\n")
pm <- list(id = "need_local", label = "私有链路", script = s1,
           outputs = "out.txt", privacy = "real-local",
           requires = file.path(tmp, "not_configured.csv"))
rm_ <- flow_run(pm, root = tmp, out_dir = tmp, verbose = FALSE)
ok("requires 缺失 → skipped_missing_data",
   identical(rm_$status, "skipped_missing_data"))
ok("missing 记录缺失路径", identical(rm_$missing, file.path(tmp, "not_configured.csv")))

cat("\n== run_all 与 state ==\n")
writeLines("writeLines('B', file.path(Sys.getenv('EPISTACK_OUT_DIR'), 'out.txt'))",
           s1, useBytes = TRUE)   # 输入变化 → p1 重跑
res_all <- flow_run_all(plan, root = tmp, out_dir = tmp)
ok("run_all 返回命名列表", identical(names(res_all), "p1"))
ok("state.json 已写盘", file.exists(file.path(tmp, "state.json")))
ok("state 记录指纹", !is.null(flow_state_read(file.path(tmp, "state.json"))$p1$fingerprint))
res_all2 <- flow_run_all(plan, root = tmp, out_dir = tmp)
ok("第二次 run_all 全部 cached", identical(res_all2$p1$status, "cached"))
sm <- flow_summary(res_all)
ok("summary 计数正确",
   identical(c(sm$total, sm$ran, sm$cached, sm$failed), c(1L, 1L, 0L, 0L)))
sm2 <- flow_summary(res_all2)
ok("summary 反映 cached", sm2$cached == 1L)

cat("\n== 试运行 flow_changes ==\n")
chg <- flow_changes(plan, root = tmp, out_dir = tmp)
ok("changes 返回 data.frame", is.data.frame(chg) && nrow(chg) == 1L)
ok("刚跑完显示 cached", identical(chg$status, "cached"))
unlink(file.path(tmp, "p1", "out.txt"))
chg2 <- flow_changes(plan, root = tmp, out_dir = tmp)
ok("产物缺失显示 ran", identical(chg2$status, "ran"))

cat("\n== 环境变量恢复 ==\n")
Sys.setenv(EPISTACK_PROJECT_ROOT = "F:/某个旧值", EPISTACK_OUT_DIR = "F:/某个旧产物")
old_root <- Sys.getenv("EPISTACK_PROJECT_ROOT", unset = "")
old_out <- Sys.getenv("EPISTACK_OUT_DIR", unset = "")
env_probe <- file.path(tmp, "env_probe.R")
writeLines("setwd(file.path(Sys.getenv('EPISTACK_OUT_DIR'))); writeLines('ok', 'env_ok.txt')",
           env_probe, useBytes = TRUE)
pe <- list(id = "env_probe", label = "环境探测", script = env_probe,
           outputs = "env_ok.txt", privacy = "synthetic", inputs = env_probe)
flow_run(pe, root = tmp, out_dir = tmp, verbose = FALSE)
ok("EPISTACK_PROJECT_ROOT 恢复原值",
   identical(Sys.getenv("EPISTACK_PROJECT_ROOT", unset = ""), old_root))
ok("EPISTACK_OUT_DIR 恢复原值",
   identical(Sys.getenv("EPISTACK_OUT_DIR", unset = ""), old_out))

cat("\n== manifest ==\n")
mani <- flow_manifest(res_all, plan, args = "--check",
                      smoke = list(executed = TRUE, ok = TRUE, pass = 37L, fail = 0L),
                      site = list(path = "./pipeline_out/site", privacy = "仅合成数据"))
ok("manifest 含包名与版本", identical(mani$pipeline, "epiFlow 0.1.0"))
ok("manifest 含计划版本", identical(mani$plan_version, "9.9"))
ok("manifest 阶段无指纹字段", !any(vapply(mani$stages,
                                          function(s) "fingerprint" %in% names(s), logical(1))))
ok("manifest 快照层级", length(mani$layers) == 1L && mani$layers[[1L]]$id == "L0")
ok("manifest 记录冒烟结果", isTRUE(mani$smoke$ok) && mani$smoke$pass == 37L)
mp <- file.path(tmp, "pipeline_manifest.json")
flow_manifest_write(mani, mp)
ok("manifest 可 JSON 往返", identical(flow_state_read(mp)$plan_version, "9.9"))
mani2 <- flow_manifest(res_all, plan, extra = list(custom_key = "v1"))
ok("extra 并入顶层", identical(mani2$custom_key, "v1"))

cat("\n== 报告站 ==\n")
res_all3 <- flow_run_all(plan, root = tmp, out_dir = tmp)   # 恢复站点复制源
site_dir <- file.path(tmp, "site")
cards <- data.frame(href = c("a.html", "b.html"),
                    title = c("报告甲", "报告乙"),
                    desc = c("说明一", "说明二"), stringsAsFactors = FALSE)
site_files <- file.path(tmp, "p1", "out.txt")
names(site_files) <- "report.html"
flow_site(site_dir, files = site_files, cards = cards, results = res_all3,
          privacy = "<b>隐私声明：</b>仅合成数据")
idx <- paste(readLines(file.path(site_dir, "index.html"), warn = FALSE,
                       encoding = "UTF-8"), collapse = "\n")
ok("站点 index.html 生成", file.exists(file.path(site_dir, "index.html")))
ok("文件复制到位", file.exists(file.path(site_dir, "report.html")))
ok("卡片转义进入页面", grepl("报告甲", idx, fixed = TRUE))
ok("状态表进入页面", grepl("<td>p1</td>", idx, fixed = TRUE))
ok("隐私声明进入页面", grepl("隐私声明", idx, fixed = TRUE))
ok("无 JavaScript", !grepl("<script", idx, ignore.case = TRUE))
ok("不存在的源跳过复制", !catch_err(
  flow_site(file.path(tmp, "site2"),
            files = c("x.html" = file.path(tmp, "no_such.html")),
            cards = cards)))

cat("\n== 冒烟钩子 ==\n")
mini_check <- file.path(tmp, "mini_check.R")
root_for_check <- normalizePath(tmp, winslash = "/")
writeLines(c(
  "n_pass <- 0L; n_fail <- 0L",
  "ck <- function(ok, label) { if (ok) n_pass <<- n_pass + 1L else n_fail <<- n_fail + 1L }",
  paste0("ck(identical(Sys.getenv('EPISTACK_PROJECT_ROOT'), '", root_for_check,
         "'), 'root 注入')"),
  "ck(identical(Sys.getenv('EPISTACK_SMOKE_NOQUIT'), '1'), 'NOQUIT 注入')",
  "ck(FALSE, '故意失败')"), mini_check, useBytes = TRUE)
cr <- flow_check(mini_check, root = tmp)
ok("check 计数 pass", cr$pass == 2L)
ok("check 计数 fail", cr$fail == 1L)
ok("check ok 为 FALSE", isFALSE(cr$ok))
ok("NOQUIT 执行后恢复",
   identical(Sys.getenv("EPISTACK_SMOKE_NOQUIT", unset = ""), ""))

cat("\n== 自包含示例 ==\n")
ex <- flow_example()
ok("示例三次运行均有结果",
   length(ex$first) == 2L && length(ex$second) == 2L && length(ex$after_change) == 2L)
ok("示例第二次运行全部 cached",
   all(vapply(ex$second, function(r) r$status == "cached", logical(1))))
ok("示例改输入后触发重跑",
   any(vapply(ex$after_change, function(r) r$status == "ran", logical(1))))
ok("示例产物存在",
   file.exists(file.path(ex$out_dir, "gen", "gen_counts.csv")) &&
   file.exists(file.path(ex$out_dir, "report", "mini_report.html")))

cat(sprintf("\nepiFlow 单元测试：%d PASS / %d FAIL\n", pass, fail))
if (fail > 0L) quit(save = "no", status = 1L, runLast = FALSE)
