# CI 与干净库可能没装 testthat（Suggests）：缺包时明确降级跳过，
# 而不是让 R CMD check 的 "checking tests" 阶段误判 ERROR。
if (requireNamespace("testthat", quietly = TRUE)) {
  library(testthat)
  library(epiRobust)
  test_check("epiRobust")
} else {
  message("testthat not available; skipped")
}
