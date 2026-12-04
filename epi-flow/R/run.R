# =============================================================
# epiFlow · 阶段执行与增量重跑
#
# 一个 stage = 一条流水线声明（计划 pipelines 列表的元素）：
#   * requires 指向的私有数据缺失 → skipped_missing_data（CI 安全）
#   * 输入指纹未变且产物齐全 → cached
#   * 其余情形 source 脚本执行 → ran / incomplete / failed
# 结果列表的字段与主仓旧薄实现逐字对齐，manifest 结构不变。
# =============================================================

#' 运行单个阶段
#'
#' 在干净环境里 \code{source} 阶段脚本，执行前设置
#' \code{EPISTACK_PROJECT_ROOT} / \code{EPISTACK_OUT_DIR}（及计划声明的
#' 额外环境变量），执行后恢复原值。跳过判定：
#' 指纹未变且产物齐全 → cached；requires 缺失 → skipped_missing_data。
#'
#' @param pipeline 阶段声明列表（计划 \code{pipelines} 的一个元素，
#'   至少含 \code{id} / \code{script} / \code{outputs}）。
#' @param root 项目根目录。
#' @param out_dir 产物目录；阶段产物落在 \code{<out_dir>/<pipeline$id>}。
#' @param shared_inputs 共享输入文件（计划 \code{shared_inputs}）。
#' @param force TRUE 时忽略指纹缓存强制重跑。
#' @param state 缓存状态（\code{\link{flow_state_read}} 的返回值）。
#' @param verbose TRUE 时打印与旧编排一致的进度行。
#' @return 阶段结果列表（id / label / layers / privacy / status /
#'   elapsed_sec / outputs / fingerprint / outputs_ok / error / missing）。
#' @export
flow_run <- function(pipeline, root = ".", out_dir = file.path(root, "pipeline_out"),
                     shared_inputs = character(0), force = FALSE,
                     state = list(), verbose = TRUE) {
  root <- normalizePath(root, winslash = "/", mustWork = FALSE)
  p <- pipeline
  od <- file.path(out_dir, p$id)
  dir.create(od, recursive = TRUE, showWarnings = FALSE)

  base <- list(id = p$id,
               label = if (is.null(p$label)) p$id else p$label,
               layers = if (is.null(p$layers)) character(0) else p$layers,
               privacy = if (is.null(p$privacy)) "unknown" else p$privacy)

  # 1) 私有数据缺失：跳过（CI 与他人机器上的预期行为）
  req <- if (is.null(p$requires)) character(0) else p$requires
  missing <- req[!file.exists(req) & !file.exists(file.path(root, req))]
  if (length(missing)) {
    if (verbose)
      .flow_log("[", p$id, "] SKIP ｜ 缺少 ", length(missing),
                " 个本地只读数据源（CI 环境预期行为）")
    return(c(base, list(status = "skipped_missing_data",
                        missing = unname(missing), elapsed_sec = 0)))
  }

  # 2) 指纹缓存
  inputs <- c(if (is.null(p$inputs)) character(0) else p$inputs, shared_inputs)
  fp <- flow_fingerprint(inputs, root)
  outs_ok <- all(file.exists(file.path(od, p$outputs)))
  prev <- state[[p$id]]
  if (!force && !is.null(prev) && identical(prev$fingerprint, fp) && outs_ok) {
    if (verbose)
      .flow_log("[", p$id, "] SKIP ｜ 输入指纹未变且产物齐全（targets skip-if-unchanged）")
    return(c(base, list(status = "cached", elapsed_sec = 0,
                        outputs = p$outputs)))
  }

  # 3) 真正执行：同会话 source，避免 Windows 中文路径经命令行乱码；
  #    环境变量先记住旧值，退出时恢复
  keys <- c("EPISTACK_PROJECT_ROOT", "EPISTACK_OUT_DIR",
            if (!is.null(p$env)) names(p$env) else NULL)
  old <- Sys.getenv(keys, unset = NA_character_, names = TRUE)
  Sys.setenv(EPISTACK_PROJECT_ROOT = root, EPISTACK_OUT_DIR = od)
  if (!is.null(p$env)) do.call(Sys.setenv, p$env)
  on.exit({
    for (k in keys) {
      if (is.na(old[[k]])) Sys.unsetenv(k) else .flow_restore_env(k, old[[k]])
    }
  }, add = TRUE)

  env <- new.env(parent = globalenv())
  t0 <- Sys.time()
  err <- NULL
  # 脚本路径支持相对 root 或绝对路径
  script_path <- if (file.exists(p$script)) p$script else file.path(root, p$script)
  ok <- tryCatch({
    source(script_path, encoding = "UTF-8", local = env)
    TRUE
  }, error = function(e) { err <<- conditionMessage(e); FALSE })
  secs <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)

  if (!ok) {
    if (verbose) .flow_log("[", p$id, "] FAIL ｜ ", err)
    return(c(base, list(status = "failed", elapsed_sec = secs, error = err)))
  }
  n_out <- sum(file.exists(file.path(od, p$outputs)))
  if (verbose)
    .flow_log("[", p$id, "] DONE ｜ ", .flow_fmt_sec(secs), " 秒 ｜ 产物 ",
              n_out, "/", length(p$outputs), " ｜ 数据=", base$privacy)
  c(base, list(status = if (n_out == length(p$outputs)) "ran" else "incomplete",
               elapsed_sec = secs, outputs = p$outputs,
               fingerprint = fp, outputs_ok = n_out == length(p$outputs)))
}

#' 运行多条流水线
#'
#' 按计划顺序执行选中的流水线，并维护 \code{<out_dir>/state.json}：
#' 本次真跑（有指纹）的阶段更新状态，cached / skipped 阶段保留历史指纹。
#'
#' @param plan \code{\link{flow_plan}} 的返回值。
#' @param root 项目根目录。
#' @param out_dir 产物目录。
#' @param which 选择范围：\code{"synthetic"}（默认，只跑合成数据链路，
#'   CI 安全）、\code{"all"}（含私有数据链路）。
#' @param ids 字符向量；非 NULL 时只跑这些 id（优先于 \code{which}）。
#' @param force TRUE 时忽略指纹缓存强制重跑。
#' @return 命名结果列表。
#' @export
flow_run_all <- function(plan, root = ".", out_dir = file.path(root, "pipeline_out"),
                         which = c("synthetic", "all"), ids = NULL, force = FALSE) {
  which <- match.arg(which)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  state_path <- file.path(out_dir, "state.json")
  state <- flow_state_read(state_path)

  todo <- plan$pipelines
  if (!is.null(ids))
    todo <- Filter(function(p) p$id %in% ids, todo)
  else if (identical(which, "synthetic"))
    todo <- Filter(function(p) identical(p$privacy, "synthetic"), todo)

  results <- lapply(todo, flow_run, root = root, out_dir = out_dir,
                    shared_inputs = if (is.null(plan$shared_inputs)) character(0)
                                    else plan$shared_inputs,
                    force = force, state = state)
  names(results) <- vapply(results, function(r) r$id, character(1))

  for (r in results) if (!is.null(r$fingerprint))
    state[[r$id]] <- list(fingerprint = r$fingerprint, status = r$status,
                          updated_at = .flow_now())
  flow_state_write(state, state_path)
  invisible(results)
}

#' 试运行：哪些阶段会重跑
#'
#' 不执行任何脚本，只按指纹与产物齐全度判断每个阶段下次运行会是
#' ran（需重跑）还是 cached（可跳过）；requires 缺失的阶段标 skipped。
#'
#' @param plan \code{\link{flow_plan}} 的返回值。
#' @param root 项目根目录。
#' @param out_dir 产物目录。
#' @return data.frame（id / status / note）。
#' @export
flow_changes <- function(plan, root = ".", out_dir = file.path(root, "pipeline_out")) {
  state <- flow_state_read(file.path(out_dir, "state.json"))
  shared <- if (is.null(plan$shared_inputs)) character(0) else plan$shared_inputs
  ids <- character(0); st <- character(0); note <- character(0)
  for (p in plan$pipelines) {
    req <- if (is.null(p$requires)) character(0) else p$requires
    miss <- req[!file.exists(req) & !file.exists(file.path(root, req))]
    od <- file.path(out_dir, p$id)
    if (length(miss)) {
      s <- "skipped"; n <- paste0("缺 ", length(miss), " 个本地数据源")
    } else {
      fp <- flow_fingerprint(c(if (is.null(p$inputs)) character(0) else p$inputs,
                               shared), root)
      prev <- state[[p$id]]
      ok <- all(file.exists(file.path(od, p$outputs)))
      s <- if (!is.null(prev) && identical(prev$fingerprint, fp) && ok)
        "cached" else "ran"
      n <- if (s == "cached") "指纹未变且产物齐全" else "输入有变化或产物缺失"
    }
    ids <- c(ids, p$id); st <- c(st, s); note <- c(note, n)
  }
  data.frame(id = ids, status = st, note = note, stringsAsFactors = FALSE)
}

#' 汇总阶段结果
#'
#' @param results \code{\link{flow_run_all}} 的返回值。
#' @return 列表：total / ran / cached / skipped / failed / elapsed_sec。
#' @export
flow_summary <- function(results) {
  st <- vapply(results, function(r) r$status, character(1))
  el <- vapply(results, function(r) sum(as.numeric(r$elapsed_sec),
                                       na.rm = TRUE), numeric(1))
  list(total = length(results),
       ran = sum(st == "ran"),
       cached = sum(st == "cached"),
       skipped = sum(st == "skipped_missing_data"),
       failed = sum(st %in% c("failed", "incomplete")),
       elapsed_sec = round(sum(el), 2))
}
