# =============================================================
# EpiStack · 分层编排计划（targets 雏形，W2）
#
# 这是主仓唯一需要「每月改一行」的地方：把某一层的 current_impl
# 从 thin 改成 formal、把 impl 指向当月卫星仓即可，上下游契约不变。
#
# 当前用「声明式计划 + 输入指纹缓存 + 阶段 rds」模拟 targets 的核心语义；
# 2027-08 起该语义已由 L6 正式包 epiFlow（epi-flow/）承担，
# pipeline.R 只是把计划交给 flow_run_all() 的薄封装，层级与产物契约不变。
# =============================================================

# 私有数据源路径解析：公开仓库不含任何绝对路径。
# 优先环境变量 EPISTACK_PANEL_INCIDENCE / _GRAPH / _SES，其次读取不入库的
# case_panel/data_paths.local.R；未配置时返回不存在的哨兵，
# 使该阶段在 CI 与他人机器上自动 skipped_missing_data。
epi_local_requires <- function(root = getwd()) {
  keys <- c("incidence", "graph", "ses")
  p <- stats::setNames(rep("", length(keys)), keys)
  cfg <- file.path(root, "case_panel", "data_paths.local.R")
  if (file.exists(cfg)) {
    e <- new.env(parent = baseenv())
    try(sys.source(cfg, envir = e), silent = TRUE)
    if (exists("DATA", envir = e, inherits = FALSE)) {
      d <- get("DATA", envir = e, inherits = FALSE)
      for (k in keys) if (k %in% names(d)) p[[k]] <- as.character(d[[k]][1L])
    }
  }
  for (k in keys) {
    ev <- Sys.getenv(paste0("EPISTACK_PANEL_", toupper(k)), unset = "")
    if (nzchar(ev)) p[[k]] <- ev
  }
  v <- unname(unlist(p))
  ifelse(nzchar(v), v, "EPISTACK_LOCAL_DATA_NOT_CONFIGURED")
}

EPI_STACK_PLAN <- list(
  plan_version     = "0.1.0",
  contract_version = "0.1.0",
  seed             = 20261110L,
  contract         = "date, region, count, population, disease",
  layers = list(
    list(id = "L0", name = "epi-core",    role = "统一契约 / 地区编码 / 邻接权重",
         current_impl = "formal", impl = "epi-core/R/*.R", satellite = "epi-core",    since = "2026-11"),
    list(id = "L1", name = "epi-ingest",  role = "多源读取与质控",
         current_impl = "formal", impl = "epi-ingest/R/*.R", satellite = "epi-ingest",  since = "2026-12"),
    list(id = "L2", name = "epi-alert",   role = "季节性基线带与异常信号",
         current_impl = "formal", impl = "epi-alert/R/*.R", satellite = "epi-alert",   since = "2027-01"),
    list(id = "L3", name = "epi-space",   role = "空间自相关 / 热点 / BYM2 模板",
         current_impl = "formal", impl = "epi-space/R/*.R", satellite = "epi-space",   since = "2027-02"),
    list(id = "L3.5", name = "epiRobust",  role = "MAUP / 权重 / 空间稳健 SE / 多重比较体检",
         current_impl = "formal", impl = "epi-robust/R/*.R", satellite = "epi-robust", since = "2026-11"),
    list(id = "L4", name = "epi-ineq",    role = "集中指数 / SII / 可达性",
         current_impl = "formal", impl = "epi-ineq/R/*.R", satellite = "epi-ineq",    since = "2027-04"),
    list(id = "L5", name = "epi-report",  role = "单文件 HTML 报告与看板",
         current_impl = "formal", impl = "epi-report/R/*.R", satellite = "epi-report",  since = "2027-05"),
    list(id = "L6", name = "epi-flow",    role = "编排 / 缓存 / 可复现清单",
         current_impl = "formal", impl = "epi-flow/R/*.R", satellite = "epi-flow",   since = "2027-08"),
    list(id = "L7", name = "epi-cluster", role = "时空聚集 / 时空扫描",
         current_impl = "formal", impl = "epi-cluster/R/*.R", satellite = "epi-cluster", since = "2027-10"),
    list(id = "L8", name = "epi-eval", role = "干预效果评估 / ITS + DiD",
         current_impl = "formal", impl = "epi-eval/R/*.R", satellite = "epi-eval", since = "2027-11"),
    list(id = "L9", name = "epi-series", role = "负二项前瞻预测 / 滚动回测",
         current_impl = "formal", impl = "epi-series/R/*.R", satellite = "epi-series", since = "2027-12"),
    list(id = "L10", name = "epi-surv", role = "年龄标化 / ASR + SMR",
         current_impl = "formal", impl = "epi-surv/R/*.R", satellite = "epi-surv", since = "2028-01")
  ),
  # 每条流水线是一个可独立运行的 stage；requires 里的私有数据缺失时自动跳过，
  # 因此在没有私有数据的机器与 CI 上也能完整跑通并发布合成数据报告。
  pipelines = list(
    list(
      id = "vertical_slice", label = "合成数据六层切片",
      script = "vertical_slice/run_e2e.R",
      layers = c("L0", "L1", "L2", "L3", "L4", "L5", "L6"),
      privacy = "synthetic", requires = character(0),
      inputs = c("vertical_slice/run_e2e.R"),
      outputs = c("端到端演示报告.html", "run_manifest.json", "alerts.csv",
                  "raw_counts.csv", "cache/L0_contract.rds"),
      report = "端到端演示报告.html"
    ),
    list(
      id = "ingest_l1", label = "L1 接入层演示：读取 → 规则质控 → 契约等价性",
      script = "ingest_demo/run_ingest.R",
      layers = c("L0", "L1"),
      privacy = "synthetic", requires = character(0),
      inputs = c("ingest_demo/run_ingest.R", "demo/make_demo_data.R"),
      outputs = c("质控单.html", "ingest_metrics.json", "ingest_lineage.json"),
      report = "质控单.html"
    ),
    list(
      id = "alert_l2", label = "L2 预警演示：基线 → 分级 → 回溯评估",
      script = "alert_demo/run_alert.R",
      layers = c("L0", "L1", "L2"),
      privacy = "synthetic", requires = character(0),
      inputs = c("alert_demo/run_alert.R", "demo/make_demo_data.R"),
      outputs = c("预警单_回溯.html", "alerts_retro.csv", "alert_metrics.json",
                  "alert_rules.json"),
      report = "预警单_回溯.html"
    ),
    list(
      id = "space_l3", label = "L3 空间演示：全局 Moran → 局部 LISA → 热点",
      script = "space_demo/run_space.R",
      layers = c("L0", "L1", "L3"),
      privacy = "synthetic", requires = character(0),
      inputs = c("space_demo/run_space.R"),
      outputs = c("空间分析单.html", "lisa_regions.csv", "space_metrics.json",
                  "bym2_template.R"),
      report = "空间分析单.html"
    ),
    list(
      id = "ineq_l4", label = "L4 不平等演示：集中曲线/CI → SII → 分解 → 可达性",
      script = "ineq_demo/run_ineq.R",
      layers = c("L0", "L4"),
      privacy = "synthetic", requires = character(0),
      inputs = c("ineq_demo/run_ineq.R"),
      outputs = c("不平等分析单.html", "ineq_metrics.json", "ineq_groups.csv",
                  "ineq_methods.csv"),
      report = "不平等分析单.html"
    ),
    list(
      id = "robust_l35", label = "L3.5 稳健性体检：MAUP → 权重 → Conley SE → 多重比较",
      script = "robust_demo/run_pipeline_robust.R",
      layers = c("L0", "L3", "L3.5"),
      privacy = "synthetic", requires = character(0),
      inputs = c("robust_demo/run_pipeline_robust.R"),
      outputs = c("稳健性体检报告.html", "robust_metrics.json", "maup_summary.csv",
                  "weights_summary.csv", "conley_summary.csv", "multiplicity_regions.csv"),
      report = "稳健性体检报告.html"
    ),
    list(
      id = "report_l5", label = "L5 报告演示：四类 SVG → 装配 → 看板 → 脱敏",
      script = "report_demo/run_report.R",
      layers = c("L5"),
      privacy = "synthetic", requires = character(0),
      inputs = c("report_demo/run_report.R"),
      outputs = c("能力演示报告.html", "看板.html", "脱敏演示.html"),
      report = "能力演示报告.html"
    ),
    list(
      id = "flow_l6", label = "L6 编排演示：指纹缓存 → 增量重跑 → 统一清单",
      script = "flow_demo/run_flow.R",
      layers = c("L6"),
      privacy = "synthetic", requires = character(0),
      inputs = c("flow_demo/run_flow.R"),
      outputs = c("流水线演示.html", "flow_metrics.json"),
      report = "流水线演示.html"
    ),
    list(
      id = "cluster_l7", label = "L7 时空扫描演示：注入聚集还原与零假设对照",
      script = "cluster_demo/run_cluster.R",
      layers = c("L7"),
      privacy = "synthetic", requires = character(0),
      inputs = c("cluster_demo/run_cluster.R"),
      outputs = c("时空聚集演示.html"),
      report = "时空聚集演示.html"
    ),
    list(
      id = "eval_l8", label = "L8 效果评估演示：ITS + DiD 双设计还原同一注入",
      script = "eval_demo/run_eval.R",
      layers = c("L8"),
      privacy = "synthetic", requires = character(0),
      inputs = c("eval_demo/run_eval.R"),
      outputs = c("效果评估演示.html"),
      report = "效果评估演示.html"
    ),
    list(
      id = "series_l9", label = "L9 前瞻预测演示：NB2 外推 + 注入识别 + 回测",
      script = "series_demo/run_series.R",
      layers = c("L9"),
      privacy = "synthetic", requires = character(0),
      inputs = c("series_demo/run_series.R"),
      outputs = c("前瞻预测演示.html"),
      report = "前瞻预测演示.html"
    ),
    list(
      id = "surv_l10", label = "L10 年龄标化演示：粗率悖论调平 + SMR 还原注入",
      script = "surv_demo/run_surv.R",
      layers = c("L10"),
      privacy = "synthetic", requires = character(0),
      inputs = c("surv_demo/run_surv.R"),
      outputs = c("年龄标化演示.html"),
      report = "年龄标化演示.html"
    ),
    list(
      id = "pilot_v1", label = "v1.0 试点：模拟数据全层集成（L1→L5 一条链路）",
      script = "pilot_sim/run_pilot.R",
      layers = c("L1", "L2", "L3", "L3.5", "L4", "L5"),
      privacy = "synthetic", requires = character(0),
      inputs = c("pilot_sim/run_pilot.R"),
      outputs = c("pilot_raw.csv", "全层集成试点报告.html", "试点看板.html",
                  "pilot_metrics.json"),
      report = "全层集成试点报告.html"
    ),
    list(
      id = "panel_demo", label = "模拟面板端到端演示（默认）",
      script = "case_panel/run_panel.R",
      layers = c("L0", "L1", "L2", "L3", "L4", "L5", "L6"),
      privacy = "synthetic", requires = character(0),
      env = list(EPISTACK_PANEL_MODE = "demo"),
      inputs = c("case_panel/run_panel.R", "demo/make_demo_data.R"),
      outputs = c("面板分析报告_模拟.html", "run_manifest_panel_模拟.json",
                  "alerts_panel_模拟.csv", "cache/L0_contract.rds"),
      report = "面板分析报告_模拟.html"
    ),
    list(
      id = "panel_local", label = "私有面板（本地数据，不入库）",
      script = "case_panel/run_panel.R",
      layers = c("L0", "L1", "L2", "L3", "L4", "L5", "L6"),
      privacy = "real-local",
      requires = epi_local_requires(if (exists("root", inherits = TRUE)) root else getwd()),
      env = list(EPISTACK_PANEL_MODE = "local"),
      inputs = c("case_panel/run_panel.R"),
      outputs = c("面板分析报告.html", "run_manifest_panel.json",
                  "alerts_panel.csv", "cache/L0_contract.rds"),
      report = "面板分析报告.html"
    )
  ),
  shared_inputs = c(
    "bootstrap_core.R", "bootstrap_ingest.R", "bootstrap_alert.R", "bootstrap_space.R",
    "bootstrap_ineq.R", "bootstrap_robust.R", "bootstrap_report.R", "bootstrap_flow.R",
    "bootstrap_cluster.R", "bootstrap_eval.R", "bootstrap_series.R",
    "bootstrap_surv.R",
    "R/pipeline_plan.R", "R/epi_json.R",
    "demo/make_demo_data.R",
    "epi-core/DESCRIPTION", "epi-core/NAMESPACE",
    "epi-core/R/contract.R", "epi-core/R/region.R", "epi-core/R/period.R",
    "epi-core/R/adjacency.R", "epi-core/R/qc.R", "epi-core/R/read_counts.R",
    "epi-core/inst/contract/schema.json",
    "epi-ingest/DESCRIPTION", "epi-ingest/NAMESPACE",
    "epi-ingest/R/utils.R", "epi-ingest/R/json.R", "epi-ingest/R/source.R",
    "epi-ingest/R/adapters.R", "epi-ingest/R/read.R", "epi-ingest/R/qc.R",
    "epi-ingest/R/report.R", "epi-ingest/R/lineage.R",
    "epi-ingest/R/desensitize.R", "epi-ingest/R/ingest_counts.R",
    "epi-ingest/inst/rules/qc_default.json",
    "epi-alert/DESCRIPTION", "epi-alert/NAMESPACE",
    "epi-alert/R/utils.R", "epi-alert/R/json.R", "epi-alert/R/rules.R",
    "epi-alert/R/baseline.R", "epi-alert/R/scan.R", "epi-alert/R/summary.R",
    "epi-alert/R/report.R", "epi-alert/R/alert_counts.R", "epi-alert/R/example.R",
    "epi-alert/inst/rules/alert_default.json",
    "epi-space/DESCRIPTION", "epi-space/NAMESPACE",
    "epi-space/R/utils.R", "epi-space/R/weights.R", "epi-space/R/moran.R",
    "epi-space/R/lisa.R", "epi-space/R/hotspot.R", "epi-space/R/summary.R",
    "epi-space/R/report.R", "epi-space/R/space_counts.R", "epi-space/R/bym2.R",
    "epi-space/R/example.R",
    "epi-ineq/DESCRIPTION", "epi-ineq/NAMESPACE",
    "epi-ineq/R/utils.R", "epi-ineq/R/curve.R", "epi-ineq/R/sii.R",
    "epi-ineq/R/groups.R", "epi-ineq/R/decompose.R", "epi-ineq/R/access.R",
    "epi-ineq/R/summary.R", "epi-ineq/R/counts.R", "epi-ineq/R/report.R",
    "epi-ineq/R/example.R",
    "epi-robust/DESCRIPTION", "epi-robust/NAMESPACE",
    "epi-robust/R/utils.R", "epi-robust/R/example.R", "epi-robust/R/weights.R",
    "epi-robust/R/maup.R", "epi-robust/R/conley.R", "epi-robust/R/multiplicity.R",
    "epi-robust/R/robust.R", "epi-robust/R/report.R",
    "epi-report/DESCRIPTION", "epi-report/NAMESPACE",
    "epi-report/R/utils.R", "epi-report/R/chart.R", "epi-report/R/theme.R",
    "epi-report/R/bundle.R", "epi-report/R/example.R",
    "epi-flow/DESCRIPTION", "epi-flow/NAMESPACE",
    "epi-flow/R/utils.R", "epi-flow/R/json.R", "epi-flow/R/plan.R",
    "epi-flow/R/fingerprint.R", "epi-flow/R/state.R", "epi-flow/R/run.R",
    "epi-flow/R/manifest.R", "epi-flow/R/site.R", "epi-flow/R/check.R",
    "epi-flow/R/example.R",
    "epi-cluster/DESCRIPTION", "epi-cluster/NAMESPACE",
    "epi-cluster/R/utils.R", "epi-cluster/R/zones.R", "epi-cluster/R/scan.R",
    "epi-cluster/R/example.R",
    "epi-eval/DESCRIPTION", "epi-eval/NAMESPACE",
    "epi-eval/R/utils.R", "epi-eval/R/its.R", "epi-eval/R/did.R",
    "epi-eval/R/example.R",
    "epi-series/DESCRIPTION", "epi-series/NAMESPACE",
    "epi-series/R/utils.R", "epi-series/R/forecast.R", "epi-series/R/backtest.R",
    "epi-series/R/example.R",
    "epi-surv/DESCRIPTION", "epi-surv/NAMESPACE",
    "epi-surv/R/utils.R", "epi-surv/R/stdpop.R", "epi-surv/R/standardize.R",
    "epi-surv/R/indirect.R", "epi-surv/R/example.R"
  )
)
