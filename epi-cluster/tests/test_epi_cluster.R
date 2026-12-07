# =============================================================
# epiCluster 自测脚本（不依赖 testthat）
#   ok(条件, 标签)：PASS / FAIL 计数，末尾汇总
# =============================================================
ok_pass <- 0L; ok_fail <- 0L; ok_msgs <- character(0)
ok <- function(label, cond) {
  if (isTRUE(cond)) {
    ok_pass <<- ok_pass + 1L; cat("PASS ", label, "\n")
  } else {
    ok_fail <<- ok_fail + 1L; ok_msgs <<- c(ok_msgs, label)
    cat("FAIL ", label, "\n")
  }
  invisible(NULL)
}

a <- commandArgs(trailingOnly = FALSE)
f <- sub("^--file=", "", a[grep("^--file=", a)])
here <- if (length(f)) dirname(normalizePath(f[1L])) else getwd()
pkg_dir <- normalizePath(file.path(here, ".."))

if (requireNamespace("epiCluster", quietly = TRUE)) {
  suppressPackageStartupMessages(library(epiCluster))
} else {
  for (ff in list.files(file.path(pkg_dir, "R"), pattern = "\\.R$", full.names = TRUE))
    source(ff, encoding = "UTF-8")
}
options(encoding = "UTF-8")

cat("\n== cluster_example（注入聚集）==\n")
ex <- cluster_example()
ok("example 返回契约列",
   all(c("date", "region", "count", "population", "disease", "row", "col", "t")
       %in% names(ex$data)))
ok("example 附带扫描结果", inherits(ex$result, "epi_cluster"))
cl1 <- ex$result$clusters[1L, ]
ok("主聚集 O/E > 2", cl1$ratio > 2)
ok("主聚集覆盖注入期（10-12 月）", cl1$t_start >= 10L && cl1$t_end <= 12L)
ok("主聚集覆盖注入角（R16/R17/R21/R22）",
   length(intersect(strsplit(cl1$regions, ",")[[1L]],
                    c("R16", "R17", "R21", "R22"))) >= 2L)
ok("主聚集 p < 0.05", cl1$p_value < 0.05)
ok("主聚集显著", isTRUE(cl1$significant))
ok("LLR 为正", cl1$llr > 0)
ok("确定性：同种子同 p", {
  ex2 <- cluster_example()
  identical(ex2$result$clusters$p_value, ex$result$clusters$p_value)
})

cat("\n== 零假设不报警 ==\n")
ex0 <- cluster_example(inject = FALSE)
ok("零假设数据无注入", !any(ex0$data$count > 20L))
cl0 <- if (!is.null(ex0$result) && nrow(ex0$result$clusters))
  ex0$result$clusters[1L, ] else NULL
ok("零假设主聚集不显著（p >= 0.05）",
   is.null(cl0) || !cl0$significant || cl0$p_value >= 0.05)
ok("零假设 O/E 温和（< 1.6）", is.null(cl0) || cl0$ratio < 1.6)

cat("\n== cluster_zones ==\n")
geo <- ex$data[!duplicated(ex$data$region), c("region", "row", "col")]
W <- ex$result$zones$W   # 扫描内部自动构造的 0/1 邻接
zn <- cluster_zones(W, pop = ex$result$pop, max_zone = 6L)
ok("zones 类", inherits(zn, "epi_cluster_zones"))
ok("zone 数量 = 种子数 × 层数", length(zn$zones) == 25L * 6L)
ok("每 zone 连通", {
  conn <- vapply(zn$zones, function(z) {
    A <- W[z, z, drop = FALSE]
    # BFS 从第一个节点出发能到全体
    seen <- z[1L]; front <- z[1L]
    repeat {
      nxt <- unique(as.vector(A[, front, drop = FALSE] > 0))
      nxt <- setdiff(z[nxt], seen)
      if (!length(nxt)) break
      seen <- c(seen, nxt); front <- nxt
    }
    length(seen) == length(z)
  }, logical(1))
  all(conn)
})
ok("zone 单调嵌套（同种子逐层+1）", {
  okz <- TRUE
  for (s in unique(zn$seeds)) {
    zl <- zn$zones[zn$seeds == s]
    okz <- okz && all(diff(vapply(zl, length, integer(1))) == 1L)
  }
  okz
})
ok("print 输出含候选数", grepl("候选 zone", capture.output(print(zn))[1L]))

cat("\n== cluster_scan 输入校验 ==\n")
d_bad <- ex$data; d_bad$count[1L] <- NA
ok("计数缺失报错", inherits(try(cluster_scan(d_bad, time = "t"), silent = TRUE),
                            "try-error"))
ok("未知时间列报错",
   inherits(try(cluster_scan(ex$data, time = "nope"), silent = TRUE), "try-error"))
ok("缺人口报错", inherits(
  try(cluster_scan(ex$data[, setdiff(names(ex$data), "population")], time = "t"),
      silent = TRUE), "try-error"))
W_asym <- W; W_asym[1L, 2L] <- 1L; W_asym[2L, 1L] <- 0L
ok("邻接不对称报错", inherits(try(cluster_zones(W_asym), silent = TRUE),
                              "try-error"))

cat("\n== 直接传 zones 与低值扫描 ==\n")
z2 <- cluster_scan(ex$data, time = "t", zones = zn, n_mc = 99L, seed = 1L)
ok("复用 zones 跑通", inherits(z2, "epi_cluster"))
ok("复用 zones 主聚集仍显著", z2$clusters[1L, "significant"])
ok("mc 分布长度 = n_mc", length(z2$mc) == 99L)
ok("p 永不小于 1/(1+B)", all(z2$clusters$p_value >= 1 / 100))
low <- cluster_scan(ex$data, time = "t", n_mc = 99L, seed = 2L, high_only = FALSE)
ok("低值模式跑通", inherits(low, "epi_cluster"))

cat("\n== print 与 methods ==\n")
out <- capture.output(print(ex$result))
ok("print 含扫描头", any(grepl("时空扫描", out)))
ok("print 含 p 值", any(grepl("p", out[2L]) || any(grepl("\\.", out))))
m <- cluster_methods()
ok("methods 表 3 行", nrow(m) == 3L)

cat(sprintf("\n%d PASS / %d FAIL\n", ok_pass, ok_fail))
if (ok_fail > 0L) {
  cat("失败项：\n"); for (s in ok_msgs) cat(" -", s, "\n")
  quit(status = 1L)
}
