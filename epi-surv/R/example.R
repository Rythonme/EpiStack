# =============================================================
# epiSurv / example.R — 确定性合成示例
#
# 场景一（粗率的悖论）：12 个地区年龄结构不同但年龄别率相同——
#   老年结构地区的粗率约为年轻结构的 ~2 倍，直接法标化后归一。
# 场景二（注入识别）：4 个地区全部年龄组率 × 1.5 ——
#   直接法 ASR 抬升 1.5 倍，间接法 SMR 还原 ≈ 1.5。
# 场景三（零假设）：无注入时 SMR 与 1 相容。
# 抖动只用地区固定偏移，不含年龄/结构相关项（吸取 epiEval 踩坑）。
# =============================================================

#' 确定性合成示例
#'
#' 自带确定性合成数据（固定种子逻辑，无随机数）演示三层信息：
#' 年龄结构扭曲粗率、注入效应被直接法还原、零假设与参照相容。
#'
#' @param inject 是否注入 1.5 倍上抬（默认 TRUE）。
#' @param verbose 是否打印方法表。
#' @return list：\code{$data}（年龄别长表）、\code{$std_w}（演示用
#'   自定义标准权重）、\code{$asr}（直接法结果）、\code{$smr}（间接法
#'   结果，参照 = 未注入地区）、\code{$truth}（真实效应标注）。
#' @export
surv_example <- function(inject = TRUE, verbose = TRUE) {
  ages <- c("0-14", "15-49", "50-69", "70+")
  # 真实年龄别率（每人）：强年龄梯度
  rate_true <- c(5e-5, 1.5e-4, 6e-4, 2e-3)

  regions <- sprintf("D%02d", 1:12)
  # 年龄结构：D01-D06 年轻型，D07-D12 老年型（确定性插值过渡）
  young <- c(0.35, 0.45, 0.15, 0.05)
  old   <- c(0.15, 0.35, 0.25, 0.25)
  pop_total <- 200000L + (1:12) * 10000L               # 确定性人口规模（按序号）
  struct <- lapply(seq_along(regions), function(k) {
    t <- (k - 1) / 11
    w <- young * (1 - t) + old * t
    w / sum(w)
  })

  # 地区固定偏移（不含年龄相关项，避免与注入结构相关的锯齿）
  jit <- ((seq_along(regions) * 7L) %% 5L) - 2L   # -2..2 人

  g <- expand.grid(region = regions, age = ages, stringsAsFactors = FALSE)
  g$age_i <- match(g$age, ages)
  g$ri <- match(g$region, regions)
  g$pop <- mapply(function(k, a) as.integer(pop_total[k] * struct[[k]][a]),
                  g$ri, g$age_i)
  g$rate <- rate_true[g$age_i]
  treated <- g$region %in% c("D09", "D10", "D11", "D12")
  g$.treated <- as.integer(treated)
  if (inject) g$rate <- g$rate * ifelse(treated, 1.5, 1)
  # 确定性计数：期望 + 地区固定偏移，保证可复现又不误报
  g$count <- pmax(0L, as.integer(round(g$pop * g$rate)) + jit[g$ri])

  d <- g[, c("region", "age", "count", "pop", ".treated")]
  names(d)[names(d) == "pop"] <- "population"

  std_w <- data.frame(age = ages, weight = c(0.20, 0.45, 0.25, 0.10),
                      stringsAsFactors = FALSE)

  ref_regions <- c("D01", "D02", "D03", "D04", "D05", "D06", "D07", "D08")
  asr <- surv_standardize(d, weights = std_w)
  smr <- surv_indirect(d, ref = d[d$region %in% ref_regions, ])

  if (isTRUE(verbose)) surv_methods()

  truth <- list(
    injected_regions = if (inject) c("D09", "D10", "D11", "D12") else character(0),
    multiplier = if (inject) 1.5 else 1,
    note = "D09-D12 全部年龄组率 × 1.5；粗率受年龄结构扭曲（老年区粗率天然更高），ASR/SMR 才还原真实效应"
  )
  list(data = d, std_w = std_w, asr = asr, smr = smr, truth = truth)
}

#' 方法一览表
#'
#' 打印 epiSurv 提供的两套标化方法与适用场景，便于选择。
#' @export
surv_methods <- function() {
  cat(sprintf("epiSurv %s —— 年龄标化方法一览\n", .surv_version()))
  cat(sprintf("%-16s %-14s %-28s %s\n", "方法", "输入要求", "回答的问题", "区间"))
  cat(sprintf("%-16s %-14s %-28s %s\n", "surv_standardize", "年龄别率+标准权重",
              "「结构调平后各地率差多少」", "delta 法 Wald"))
  cat(sprintf("%-16s %-14s %-28s %s\n", "surv_indirect", "年龄别率+参照率",
              "「相比参照高/低多少倍」", "精确 Poisson"))
  cat("  直接法适合地区间比较（同一把尺）；间接法适合与参照（历史/全国）比较，\n")
  cat("  只需总观察数与期望数，小样本更稳。两者可互为印证。\n")
  invisible(NULL)
}
