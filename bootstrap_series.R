# =============================================================
# EpiStack · bootstrap_series.R
# epiSeries 加载引导：与 bootstrap_cluster.R 同一套路——优先用
# 已安装的正式包，装不上（断网 / 无构建工具）就回退为 source 源码。
# =============================================================

epi_bootstrap_series <- function(pkg_dir = file.path(epi_project_root(), "epi-series"),
                                 verbose = TRUE) {
  lib_dir <- file.path(dirname(pkg_dir), ".rlib")
  if (!dir.exists(lib_dir)) dir.create(lib_dir, recursive = TRUE, showWarnings = FALSE)
  .libPaths(c(normalizePath(lib_dir), .libPaths()))

  inst_desc <- file.path(lib_dir, "epiSeries", "DESCRIPTION")
  if (file.exists(inst_desc)) {
    src_files <- c(file.path(pkg_dir, "DESCRIPTION"),
                   list.files(file.path(pkg_dir, "R"), pattern = "\\.R$", full.names = TRUE))
    if (file.mtime(inst_desc) < max(file.mtime(src_files)))
      unlink(file.path(lib_dir, "epiSeries"), recursive = TRUE, force = TRUE)
  }

  mode <- "source"
  if (requireNamespace("epiSeries", quietly = TRUE)) {
    library(epiSeries)
    mode <- "installed"
  } else {
    ok <- tryCatch({
      suppressMessages(suppressWarnings(
        utils::install.packages(pkg_dir, repos = NULL, type = "source",
                                lib = lib_dir, quiet = TRUE)
      ))
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (ok && requireNamespace("epiSeries", quietly = TRUE)) {
      library(epiSeries)
      mode <- "installed"
    }
  }

  if (mode == "source") {
    files <- c("utils.R", "forecast.R", "backtest.R", "example.R")
    for (f in files) source(file.path(pkg_dir, "R", f), encoding = "UTF-8")
  }
  if (isTRUE(verbose))
    cat(sprintf("[epi-series] 加载方式: %s\n", mode))
  invisible(mode)
}
