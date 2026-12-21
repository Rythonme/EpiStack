# EpiStack

把原始传染病监测数据，变成可发布的异常预警、空间风险图和健康不平等分析报告。
纯 R 实现，零第三方依赖，断网可跑。

[English](README.en.md) · 版本 `v1.4.0` · [更新日志](CHANGELOG.md) · [路线图](ROADMAP.md)

[![R-CMD-check](https://github.com/Rythonme/EpiStack/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Rythonme/EpiStack/actions/workflows/R-CMD-check.yaml) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## 它是什么

一条分层的分析链路。每层只做一件事，层与层之间只通过同一份数据契约交互，因此可以单独使用其中任意一层，也可以整条跑。

| 层 | 包 | 作用 | 输入 → 输出 |
|---|---|---|---|
| L0 | `epiCore` | 数据契约、地区编码、邻接权重 | 原始表 → 契约长表 |
| L1 | `epiIngest` | 多源读取与质控 | CSV / Excel / 数据库 / API → 干净长表 |
| L2 | `epiAlert` | 季节性基线、异常信号 | 长表 → 预警清单 |
| L3 | `epiSpace` | Moran / LISA / BYM2 | 长表 + 权重 → 风险图 |
| L3.5 | `epiRobust` | MAUP / 权重 / 空间稳健 SE / 多重比较 | 长表 + 权重 → 体检报告 |
| L4 | `epiIneq` | 集中指数 / SII / 分解 | 长表 + SES → 不平等指标 |
| L5 | `epiReport` | 单文件 HTML 报告 | 各层结果 → 可转发成果 |
| L6 | `epiFlow` | 编排与可复现清单 | 全部 → 一键复现 |
| L7 | `epiCluster` | 泊松时空扫描 | 长表 + 邻接 → 时空聚集 |
| L8 | `epiEval` | 干预效果评估（ITS + DiD） | 长表 + 干预时点 → 效应与 CI |
| L9 | `epiSeries` | 负二项前瞻预测与回测 | 长表 → 点预测与区间、覆盖率 |
| L10 | `epiSurv` | 年龄标化（ASR + SMR） | 年龄层长表 → 标化率、SMR 与区间 |

已发布 L0（`epiCore`）、L1（`epiIngest`）、L2（`epiAlert`）、L3（`epiSpace`）、L3.5（`epiRobust`）、L4（`epiIneq`）、L5（`epiReport`）、L6（`epiFlow`）、L7（`epiCluster`）、L8（`epiEval`）、L9（`epiSeries`）与 L10（`epiSurv`），全部十二层均可独立安装。

契约——所有层只认这三样东西：

```r
# 长表
date · region · count · population · disease

# 地理与社会经济编码
geo   # region, population, ses, row/col 或行政区划代码

# 邻接权重（行标准化、对称、无孤岛）
W
```

## 安装

```r
# v1.4.0：十二层一次装齐（也可逐条单独安装）
base <- "https://github.com/Rythonme/EpiStack/releases/download/v1.4.0"
pkgs <- c(epiCore = "1.1.0", epiIngest = "1.0.0", epiAlert = "1.0.0",
          epiSpace = "1.0.0", epiRobust = "1.0.0", epiIneq = "1.0.0",
          epiReport = "1.0.0", epiFlow = "1.0.0", epiCluster = "1.0.0",
          epiEval = "1.0.0", epiSeries = "1.0.0", epiSurv = "1.0.0")
for (pkg in names(pkgs))
  install.packages(sprintf("%s/%s_%s.tar.gz", base, pkg, pkgs[[pkg]]),
                   repos = NULL, type = "source")

library(epiCore); library(epiIngest); library(epiAlert); library(epiSpace); library(epiRobust); library(epiIneq); library(epiReport); library(epiFlow); library(epiCluster); library(epiEval); library(epiSeries); library(epiSurv)
```

纯 R，无需编译工具，也不需要 Rtools。开发版安装方式见 [epi-core/README.md](epi-core/README.md)、
[epi-ingest/README.md](epi-ingest/README.md)、[epi-alert/README.md](epi-alert/README.md)、
[epi-space/README.md](epi-space/README.md)、[epi-robust/README.md](epi-robust/README.md)、
[epi-ineq/README.md](epi-ineq/README.md)、[epi-report/README.md](epi-report/README.md)、
[epi-flow/README.md](epi-flow/README.md)、[epi-cluster/README.md](epi-cluster/README.md)、[epi-eval/README.md](epi-eval/README.md)、[epi-series/README.md](epi-series/README.md) 与 [epi-surv/README.md](epi-surv/README.md)。

## 快速开始

```bash
git clone https://github.com/Rythonme/EpiStack.git
cd EpiStack

Rscript pipeline.R --check     # 跑通全链路 + 结果自检（含 v1.0 全层集成试点）
Rscript pipeline.R --list      # 只看分层计划
```

运行结果在 `pipeline_out/`：

- `site/index.html` —— 报告站，浏览器打开即可
- `pilot_v1/全层集成试点报告.html` —— v1.0 模拟数据全层集成试点：36 街道 × 24 月 × 2 病种合成面板，L1 接入质控 → L2 回溯预警 → L3 空间热点 → L3.5 稳健性体检 → L4 健康不平等 → L5 集成报告
- `pipeline_manifest.json` —— 本次运行的清单（各层状态、耗时、契约版本）
- `<stage>/` —— 各层的 HTML 报告、预警 CSV、阶段缓存

单独跑某条链路（都在仓库根目录执行）：

```bash
Rscript vertical_slice/run_e2e.R      # 六层示例，合成数据
Rscript pilot_sim/run_pilot.R         # v1.0 全层集成试点，合成数据
Rscript alert_demo/run_alert.R        # 预警演示：基线 → 分级 → 回溯评估
Rscript space_demo/run_space.R        # 空间演示：Moran → LISA → 热点
Rscript eval_demo/run_eval.R          # 效果评估演示：ITS + DiD 还原注入
Rscript series_demo/run_series.R      # 前瞻预测演示：NB2 外推 + 注入识别
Rscript surv_demo/run_surv.R          # 年龄标化演示：粗率悖论调平 + SMR 还原注入
Rscript case_panel/run_panel.R        # 面板示例，内置模拟数据
```

五条命令都不需要外部数据，clone 下来直接可跑。

## 用 `epiCore` 读自己的数据

```r
library(epiCore)

core <- read_counts(
  "counts.csv",
  geo       = geo,                 # region, population, ses, row, col
  time_step = "month",             # week / month / quarter / year / auto
  graph     = "provinces.graph",   # 可选：INLA 邻接；有 row/col 时自动按格网建邻接
  mapping   = list(date = "报告日期", region = "省份", count = "发病数")
)

core$data                # date region count population disease year period
core$geo                 # 规范化地区码表
core$W                   # 邻接权重矩阵
core$qc$report           # 每一项质控检出多少行
validate_contract(core)  # TRUE 表示通过
```

`read_counts()` 会依次完成：列名别名匹配 → BOM、空白、行政后缀清理 → 日期解析（`YYYY` / `YYYY-MM` / `YYYY-MM-DD`）→ 主键去重与脏行剔除 → 人口分母回填 → 周期映射 → 邻接权重构建 → 契约校验。

| 函数 | 作用 |
|---|---|
| `read_counts()` | 读取与契约主入口，返回 `epi_contract` 对象 |
| `validate_contract()` / `epi_contract_check()` | 严格 / 非严格契约校验 |
| `epi_schema()` | 版本化契约定义（与 `inst/contract/schema.json` 同步） |
| `normalize_region()` / `epi_region_codes()` | 地区编码规范化与码表生成 |
| `epi_adjacency()` / `epi_read_graph()` | 格网 rook/queen 邻接、INLA `.graph` 邻接 |
| `epi_qc()` | 可单独调用的质控器 |
| `epi_period()` / `epi_wrap_period()` / `epi_period_label()` | week / month / quarter / year 周期映射 |

时间粒度切换只改一个参数：

```r
read_counts(x, time_step = "week")     # 52 期
read_counts(x, time_step = "month")    # 12 期
read_counts(x, time_step = "quarter")  # 4 期
read_counts(x, time_step = "year")     # 年序号
read_counts(x, time_step = "auto")     # 按日期间隔推断
```

## 用 `epiIngest` 接脏数据

```r
library(epiIngest)

src <- ingest_source("csv", "counts.csv",
                     mapping = list(date = "日期", region = "省份", count = "发病数"))

ingest_profile(ingest_read(src))   # 先看：列类型、缺失率、日期范围、重复键

rules <- ingest_qc_default(geo)    # 默认规则 + 地区白名单
res   <- qc_apply(src, rules)      # error 剔除，warn 保留并标记，逐行留痕
qc_report(res, "质控单.html")       # 单文件报告，可直接发给数据提供方

core <- ingest_counts(src, rules = rules, geo = geo, time_step = "month")
core$ingest$n_dropped              # 规则剔除了多少行
```

规则可以存成文件跟着项目走，`qc_apply(src, "config/qc_rules.json")` 即可复用。
Excel / 数据库 / HTTP 接口 / 栅格协变量走可选适配器，缺包时
`epi_ingest_capabilities()` 会明确告诉你缺哪个。

## 用 `epiAlert` 做预警

```r
library(epiAlert)

x <- alert_counts(core)                 # 契约表 → 基线 → 超限 → 分级
x$alerts                                # 信号清单：日期 / 地区 / 计数 / 上界 / 连续期数 / 级别
x$summary                               # 按地区：各级条数、最高级别、最后信号

alert_report(x, "预警单.html")           # 单文件报告，可直接发出
alert_counts(core, assess = "latest")   # 当期监测口径：只评最新周期
```

基线只用评估期之前的历史（季节窗口取更早年份的同周期），因此回溯评估时本期不会给自己投票。
四种基线方法（`seasonal` / `pooled` / `moving` / `poisson`）按粒度自动选择，
`alert_methods()` 列出适用场景。

分级阈值是数据不是代码：`alert_rules(warn_ratio = 2, alarm_ratio = 3)` 改口径，
`alert_rules_write()` 存成 JSON 随项目版本管理。

## 用 `epiSpace` 看空间格局

```r
library(epiSpace)

x <- space_counts(core)                 # 契约 + 权重 → 全局 → 局部 → 热点
x$global                                # Moran's I 与置换 p 值
x$hotspots                              # 逐地区：局部 I、置换 p、HH/LL/HL/LH、类别
space_report(x, "空间分析单.html")       # 单文件报告，可直接发出
```

权重来自上游契约，也可用 `epiCore::epi_read_graph()` 读真实边界的邻接图；
格网数据用 `space_weights(geo, style = "rook")` 直接构造。

全局 Moran 用 999 次置换给出 p 值；局部 LISA 只在置换显著时标注热点（HH）、
冷点（LL）或空间离群（HL/LH）。观测值按权重矩阵的地区名对齐，换邻接定义
就要重新解释结果。需要贝叶斯模型时，`space_bym2_template()` 产出 INLA 的
数据与代码模板，本包不拟合、也不要求装 INLA。

## 用 `epiIneq` 看健康不平等

```r
library(epiIneq)

d <- ineq_example()                  # 4×4 虚构格网，SES 左低右高
x <- ineq_counts(d)                  # 曲线 → CI → SII → 分解 → 可达性
x$summary                            # 七项指标与解释
x$groups                             # 低/高 SES 两组的率与份额
x$decompose                          # 组间 / 组内 / 余量
ineq_report(x, "不平等分析单.html")   # 单文件报告
```

CI = 1 − 2×人口加权集中曲线下面积，负值表示负担偏向低 SES；SII 是两端预测率差。
CI、SII、率比方向一致才算证据。SES 与坐标从上游 `core$geo` 自动匹配；
没有坐标时跳过可达性，其余指标照常给出。`ineq_methods()` 列出各方法适用范围。

## 用 `epiRobust` 做空间稳健性体检

```r
library(epiRobust)

d <- robust_example(n_side = 6L)   # 6×6 虚构格网，无任何真实病例
x <- robust_check(d, scales = c(1L, 2L, 3L),
                  styles = c("rook", "queen", "knn"),
                  n_perm = 199L, seed = 20261124L)
x$verdicts                         # 四项检查各自的结论
x$maup$table                       # 多尺度 Moran / LISA / 热点数
robust_report(x, "稳健性体检报告.html")
```

体检回答的是「这个结论是不是分析选择造出来的」：换聚合尺度会不会翻转 Moran 符号、
换邻接定义会不会改变显著性、空间相关是否让标准误偏小、多重比较后还剩几个热点。
演示中原始尺度 I = +0.9055，3× 聚合后翻转为 −0.0009，12 个显著热点校正后仅剩 1 个。
`robust_methods()` 列出各检查的适用边界；包本身只依赖 `stats` / `utils`。

## 用 `epiReport` 把结果变成可转发的单页报告

```r
library(epiReport)

ex <- report_example()              # 确定性合成数据，无随机数
b <- report_bundle("周报", kpis = list(
       rec = list(value = nrow(ex$counts), label = "记录数", tone = "g")),
     sections = list(
       trend = list(title = "时序与基线带",
                    html = svg_line(paste0("第", ex$band$period, "期"),
                                    ex$band$upper - 16, upper = ex$band$upper))))
report_bundle_page(b, "周报.html")   # 单文件 HTML，无外部资源、无 JS
report_dashboard(project_items, file = "看板.html")   # 无 JS 交互看板
report_redact(df, c("真实地区名|机构名"))             # 分享前脱敏
```

四个图表原语（折线/条形/格网/集中曲线）都返回自包含的内联 SVG；
`report_page()` 把 header、KPI、卡片、footer 装配成一个可以直接发微信/邮件的 HTML。
所有文本出口统一转义，`report_redact()` 在拼报告前把敏感串换成掩码；
`report_methods()` 列出各原语的适用场景。

## 用 `epiFlow` 做增量编排

```r
library(epiFlow)

plan <- flow_plan(".")               # 读入声明式分层计划（R/pipeline_plan.R）
plan                                # 打印层级与流水线清单

res  <- flow_run_all(plan, out_dir = "pipeline_out")   # 只跑合成数据链路（CI 安全）
flow_summary(res)                   # ran / cached / skipped / failed 计数
flow_changes(plan, out_dir = "pipeline_out")           # 试运行：哪些阶段会重跑

flow_manifest(res, plan)            # 统一 manifest：版本、层级快照、各阶段状态
flow_site("pipeline_out/site", files = files, cards = cards,
          results = res)            # 静态报告站，CSS-only 无 JS
flow_check("tests/smoke_e2e.R")     # 端到端冒烟测试钩子
```

每个阶段对「自身脚本 + 共享输入」取 MD5 指纹，与 `state.json` 比对：
一致且产物齐全就整段跳过（与主流流水线工具的增量执行语义一致）；
输入变了或产物缺失才重跑。断网、只装 base R 也能增量重跑。

## 用 `epiCluster` 做时空扫描

```r
library(epiCluster)

ex <- cluster_example()      # 自带确定性合成示例（注入了时空聚集）
ex$result                   # 主聚集 O/E、p 值、时间窗一目了然

# 自己的数据：契约表 + 邻接（或格网 row/col 自建）
r <- cluster_scan(contract, W = W, n_mc = 999, seed = 42)
r$clusters                  # 排名 / 地区 / 时间窗 / O/E / LLR / p 值
```

Kulldorff 泊松时空扫描：连通 zone × 连续时间窗全部候选一次向量化
算完，999 次蒙特卡洛纯 base R 数秒完成；p 值永不报 0。
纯空间层（epiSpace）回答「哪里聚集」，这一层同时回答
「什么时候、哪里」。零假设数据不报警（自带对照演示）。

## 用 `epiEval` 评估干预效果

```r
library(epiEval)

ex <- eval_example()            # 自带确定性合成示例（12 地区 × 48 期）
ex$result_its                   # ITS：水平变化 RR ≈ 1.40、斜率变化 RR ≈ 1.01
ex$result_did                    # DiD：处理后 RR ≈ 1.46，平行趋势不拒绝

# 自己的数据：干预时点前 ITS，有处理/对照地区时 DiD
its <- eval_its(contract, intervention = "2026-01")
did <- eval_did(panel, treated = c("A区", "B区"),
                intervention_time = "2026-01")
did$pre_trend                    # 平行趋势检验（识别假设体检）
```

预警回答「有没有异常」，扫描回答「何时何地聚集」，效果评估回答
最后一步：「干预之后，计数真的变了吗、变了多少？」两个模型都由
`stats::glm` 完成，纯 base R；DiD 先看平行趋势，拒绝时打印会
明确提示「慎读效应」。

## 用 `epiSeries` 做前瞻预测

```r
library(epiSeries)

ex <- series_example()          # 自带确定性合成示例（12 地区 × 48 期）
ex$result                       # 前 45 期拟合、前瞻 3 期：注入上抬 3/3 越过 95% 上界
ex$backtest                     # 滚动原点回测：先回测再可信

# 自己的数据：NB2 趋势 + 调和季节项外推，区间取负二项分位数
fc <- series_forecast(contract, horizon = 3)
bt <- series_backtest(contract, n_test = 6, horizon = 1)
bt$metrics$coverage95           # 覆盖率 < 0.9 就别急着用点预测
```

预警的基线带是「同期对照」，前瞻预测是「自身趋势外推」，两者超界
可以互相印证。Fisher scoring 与轮廓似然 theta 全部自写、纯 base R，
不引 MASS / forecast。

## 用 `epiSurv` 做年龄标化

```r
library(epiSurv)

ex <- surv_example()            # 自带确定性合成示例（12 地区 × 4 年龄组）
ex$asr                          # 直接法：老年区粗率约 2 倍 → ASR 归一
ex$smr                          # 间接法：注入 1.5× 的地区 SMR ≈ 1.5

# 自己的数据：契约 v0.2 年龄层读入（age 列自动识别）
core <- read_counts(raw, geo = geo, by_age = TRUE)
asr <- surv_standardize(core, per = 100000)
smr <- surv_indirect(core, ref = core_low_risk)   # 参照地区现场估计
smr$table$flag                  # 高于参照 / 低于参照 / 与参照相容
```

粗率比较有个经典陷阱：年龄结构不同，粗率就能差一倍。直接法用同一套
标准权重调平结构差（地区间比较），间接法回答「相比参照高多少倍」
（小样本更稳），两者可互为印证。纯 base R，不引 epitools / popEpi。

## 数据与隐私

仓库只包含合成数据：`demo/make_demo_data.R` 用固定种子生成 31 个虚构地区（`D01`–`D31`）的面板，不对应任何真实行政区。所有示例和默认链路都只跑这份数据。

真实监测数据不随仓库分发，也不上传。把路径写进不入库的 `case_panel/data_paths.local.R`（模板见 `data_paths.example.R`），或通过 `EPISTACK_PANEL_*` 环境变量传入即可；数据始终只读，产出留在本地。

## 目录

```
EpiStack/
├── epi-core/                  # L0：正式 R 包（源码 / 文档 / 单测 / schema）
├── epi-ingest/                # L1：正式 R 包（多源读取 / 质控 / 报告 / 脱敏）
├── epi-alert/                 # L2：正式 R 包（基线 / 分级 / 汇总 / 预警单）
├── epi-space/                 # L3：正式 R 包（Moran / LISA / 热点 / BYM2 模板）
├── epi-robust/                # L3.5：正式 R 包（MAUP / 权重 / Conley SE / 多重比较）
├── epi-ineq/                  # L4：正式 R 包（集中曲线 / CI / SII / 分解 / 可达性）
├── epi-report/                # L5：正式 R 包（SVG 图表 / 装配 / 看板 / 脱敏）
├── epi-flow/                  # L6：正式 R 包（编排 / 指纹缓存 / manifest / 报告站）
├── epi-cluster/               # L7：正式 R 包（连通 zone / 时空扫描 / 蒙特卡洛）
├── epi-eval/                  # L8：正式 R 包（ITS / DiD / 平行趋势检验）
├── epi-series/                # L9：正式 R 包（NB2 前瞻预测 / 滚动回测）
├── epi-surv/                  # L10：正式 R 包（直接法 ASR / 间接法 SMR / 标准人口）
├── ingest_demo/               # L1 演示：合成数据 → 质控单 → 契约等价性
├── alert_demo/                # L2 演示：注入暴发 → 回溯评估 → 预警单
├── space_demo/                # L3 演示：注入角落聚集 → 热点识别 → 分析单
├── ineq_demo/                 # L4 演示：弱势负担格网 → CI/SII → 分解 → 可达性
├── robust_demo/               # L3.5 演示：多尺度 / 多邻接 → 稳健性体检报告
├── report_demo/               # L5 演示：四类 SVG → 装配 → 看板 → 脱敏
├── flow_demo/                 # L6 演示：指纹缓存 → 增量重跑 → 统一 manifest
├── cluster_demo/              # L7 演示：注入时空聚集 → 扫描还原 → 零假设对照
├── eval_demo/                 # L8 演示：注入干预效应 → ITS/DiD 还原 → 零假设对照
├── series_demo/               # L9 演示：注入末期上抬 → 前瞻识别 → 零假设对照
├── surv_demo/                 # L10 演示：粗率悖论调平 → SMR 还原注入 → 零假设对照
├── pilot_sim/                 # v1.0 试点：模拟数据全层集成（L1→L5 一条链路）
├── demo/                      # 合成数据生成器
├── vertical_slice/            # 六层端到端示例
├── case_panel/                # 面板用例（默认模拟数据，--local 读本地私有数据）
├── pipeline.R                 # 编排入口
└── tests/                     # 端到端自检与基线
```

## 文档

- 在线示例：[rythonme.github.io/EpiStack](https://rythonme.github.io/EpiStack/)（报告与看板）
- [ROADMAP.md](ROADMAP.md) —— 各层发布状态
- [docs/monthly/](docs/monthly/) —— 每个发布周期的说明与实测结果
- [CHANGELOG.md](CHANGELOG.md) —— 变更日志
- [epi-core/README.md](epi-core/README.md) —— L0 包的使用与安装细节
- [epi-ingest/README.md](epi-ingest/README.md) —— L1 包的使用与安装细节
- [epi-alert/README.md](epi-alert/README.md) —— L2 包的使用与安装细节
- [epi-space/README.md](epi-space/README.md) —— L3 包的使用与安装细节
- [epi-robust/README.md](epi-robust/README.md) —— L3.5 包的使用与安装细节
- [epi-ineq/README.md](epi-ineq/README.md) —— L4 包的使用与安装细节
- [epi-report/README.md](epi-report/README.md) —— L5 包的使用与安装细节
- [epi-flow/README.md](epi-flow/README.md) —— L6 包的使用与安装细节
- [epi-cluster/README.md](epi-cluster/README.md) —— L7 包的使用与安装细节
- [epi-eval/README.md](epi-eval/README.md) —— L8 包的使用与安装细节
- [epi-series/README.md](epi-series/README.md) —— L9 包的使用与安装细节
- [epi-surv/README.md](epi-surv/README.md) —— L10 包的使用与安装细节

## 许可

MIT
