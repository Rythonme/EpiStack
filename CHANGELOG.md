# 更新日志

遵循[语义化版本](https://semver.org/lang/zh-CN/)。每个包独立版本，发布物同时提供源码 tarball。

## v1.4.0 — 2026-12-21

### 契约升级：epiCore 1.1.0（契约 v0.2，年龄组维度）

- `read_counts()` 自动识别原始表的 age 列（age / age_group / 年龄组等别名）
- 默认 `by_age = FALSE`：按 (date, region, disease) 对年龄组加总，产出与
  无 age 列同构的契约表——下游各层零感知，全栈行为不变
- `by_age = TRUE` 保留年龄层，主键扩展为 date+region+disease+age，
  质控查重同步生效；契约约定携带 age 列时 population 必须为该年龄组人口
- `epi_schema()` 增加 age 可选字段；`inst/contract/schema.json` 同步 0.2.0
- golden 基线按口径变更流程更新：仅 3 个版本键 0.1.0→0.2.0，链路 27 项
  结果分毫未动；epiCore 包测试 37→49 项全过

### 新增 L10：`epiSurv` 1.0.0（年龄标化）

- `surv_standardize()`：直接法 ASR = Σ wᵢ·cᵢ/nᵢ，delta 法 Wald 区间；
  内置 Segi(1960) 世界标准，自定义分组传 weights 即可
- `surv_indirect()`：间接法 SMR = D/E，区间为精确 Poisson
  （`stats::poisson.test`）；参照率可由参照地区现场估计
- `surv_stdpop()` / `surv_example()` / `surv_methods()`：标准人口、
  确定性示例、方法一览；5 导出、5 篇中文 Rd、41 项断言
- 还原验证：老年区/年轻区粗率比 1.66 → ASR 比 0.99（结构差被调平）；
  注入 1.5× 被 ASR（1.41–1.53 倍）与 SMR（1.45–1.53）同时还原；
  零假设全部 SMR 区间覆盖 1
- 新增 `surv_demo/` 演示（粗率悖调平 + 双法还原 + 零假设对照）与
  `surv_l10` 编排阶段

### 其他

- 主仓：站点新增「年龄标化演示」卡片；CI 门禁补 epi-surv 三段；
  `--check` 14 阶段全通、端到端基线 37 项不变、二次运行 14 cached
- 公网 Release v1.4.0 提供 `epiCore_1.1.0.tar.gz` 与 `epiSurv_1.0.0.tar.gz`

## v1.3.0 — 2026-12-14

### 新增 L9：`epiSeries` 1.0.0（负二项前瞻预测）

- **NB2 前瞻预测**：对数尺度线性趋势 + 调和季节项 + 人口 offset；
  Fisher scoring（IRLS 权重 mu/(1+mu/theta)）自写实现，离散参数 theta
  由轮廓似然 `optimize()` 给出——不引 MASS / forecast，纯 base R
- **区间即分布**：点预测 = NB 均值，预测区间取负二项分位数
  （`qnbinom`）与正态近似取包络，过散度自动进入区间宽度；
  Pearson 散度 <= 1 时自动退化为泊松（theta = Inf）
- **滚动原点回测**：`series_backtest()` 逐原点重演「只看过去」的拟合
  与外推，汇总 MAE / RMSE / MAPE 与 80% / 95% 区间覆盖率——
  「先回测再可信」
- 4 个导出（`series_forecast` / `series_backtest` / `series_example` /
  `series_methods`）、4 篇中文 Rd、38 项断言；R CMD check
  0 ERROR / 0 NOTE
- 内置确定性示例：12 地区 × 48 期，末 3 期注入 2 倍上抬——前 45 期
  拟合、前瞻 3 期，观测整体越过 95% 上界（3/3）；零假设 0/3、点预测
  相对误差 < 3%；回测 MAPE 0.72%、95% 覆盖 6/6

### 主仓

- 新增 `series_demo/` 演示与 `series_l9` 编排阶段；报告站新增
  「前瞻预测演示」卡片
- `bootstrap_series.R` 加载引导；CI 补 epiSeries 构建 / 检查 / 单测门禁
- 验证：`--check` 13 阶段全通、37 项端到端基线断言逐项不变；
  二次运行 13 cached / 0 ran

## v1.2.0 — 2026-12-08

### 新增 L8：`epiEval` 1.0.0（干预效果评估）

- **ITS（中断时间序列）**：分段准泊松 GLM（`stats::glm`），同时估计
  干预前趋势、干预首期水平变化与干预后斜率变化；可选两阶调和季节项；
  置信区间用准泊松残差自由度的 t 分位构造，过散度自动吸收
- **DiD（双重差分）**：双向固定效应（地区 + 时期）准泊松 GLM，处理组
  干预后相对抬升的率比即政策效应；附干预前平行趋势检验
  （只用干预前数据拟合 treat:trend 交互），拒绝平行时打印明确提示
  「慎读效应」
- 输入即契约：契约表 / `read_counts()` 返回值直接传入，多地区自动加总
  （ITS）或建面板（DiD）；支持期号 / "YYYY-MM" / Date 三种干预时点写法，
  处理组可用地区名向量或 0/1 列名指定
- 4 个导出（`eval_its` / `eval_did` / `eval_example` / `eval_methods`）、
  4 篇中文 Rd、33 项断言；R CMD check 0 ERROR / 0 NOTE
- 内置确定性示例：12 地区 × 48 期，注入「水平 1.40 + 斜率 1.012」被
  两种设计同时还原（ITS 水平 RR 1.400、DiD RR 1.461、平行趋势
  p = 0.93）；零假设数据两项检验均不显著（自带对照演示）

### 主仓

- 新增 `eval_demo/` 演示与 `eval_l8` 编排阶段；报告站新增「效果评估演示」卡片
- `bootstrap_eval.R` 加载引导；CI 补 epiEval 构建 / 检查 / 单测门禁
- 验证：`--check` 12 阶段全通、37 项端到端基线断言逐项不变；二次运行 12 cached / 0 ran

## v1.1.0 — 2026-12-07

### 新增 L7：`epiCluster` 1.0.0（时空聚集扫描）

- Kulldorff 泊松时空扫描：连通 zone 逐层生长（人口多者优先，确定性可复现）
  × 连续时间窗全候选，似然比一次向量化算完；999 次条件多项蒙特卡洛
  纯 base R 数秒完成，p 值取 (1+#{sim≥obs})/(1+B) 永不报 0
- 次级聚集按「时空单元无重叠」贪心挑选；`high_only = FALSE` 可同时找低值聚集
- 4 个导出（`cluster_zones` / `cluster_scan` / `cluster_example` / `cluster_methods`）、
  4 篇中文 Rd、29 项断言；R CMD check 0 ERROR / 0 NOTE
- 内置确定性示例：注入的 4 街道 × 3 月聚集被完整还原（O/E 2.35、p = 0.002），
  零假设面板不报警（自带对照演示）

### 主仓

- 新增 `cluster_demo/` 演示与 `cluster_l7` 编排阶段；报告站新增「时空聚集扫描演示」卡片
- `bootstrap_cluster.R` 加载引导；CI 补 epiCluster 构建 / 检查 / 单测门禁
- 验证：`--check` 11 阶段全通、37 项端到端基线断言逐项不变；二次运行 11 cached / 0 ran

## v1.0.0 — 2026-12-04

### 全层集成 · 模拟数据试点（pilot_v1）

- 新增 `pilot_sim/run_pilot.R`：确定性生成「样本市」合成监测数据（36 街道 × 24 月 × 2 病种，固定种子 20261204），注入 SES 梯度、冬季季节峰、低 SES 角落空间聚集、末期暴发与五类脏记录，一条链路跑通 L1 接入质控 → L2 回溯预警 → L3 空间热点 → L3.5 稳健性体检 → L4 健康不平等 → L5 集成报告与看板。
- 试点结论与注入完全对上：质控剔除 14 行；回溯评估 864 期、信号 55 条、暴发命中 12 条；全局 Moran I = +0.70（p = 0.001）、LISA 热点 4 个且与注入角落同位；CI = -0.338、低/高 SES 率比 3.18——空间聚集与不平等方向均可由注入参数解释。
- 产物：《全层集成试点报告》（epiReport 单文件装配，含趋势带、排名、格网、集中曲线与稳健性结论）、《试点看板》、`pilot_metrics.json` 指标快照与合成原始表；报告站新增「v1.0 全层集成试点」卡片。
- 编排验证：`Rscript pipeline.R --check` 10 阶段全跑通、37 项端到端基线断言逐项不变；二次运行 10 cached / 0 ran；产物与 manifest 无本机路径泄漏。

### 八包统一 1.0.0

- `epiCore` / `epiIngest` / `epiAlert` / `epiSpace` / `epiRobust` / `epiIneq` / `epiReport` / `epiFlow` 全部升版 `1.0.0` 并随本次 Release 发布源码 tarball；八包 `R CMD check` 全部 0 ERROR / 0 NOTE（仅保留既有的中文文案 WARNING）。
- `epiIngest` 错误提示中的 epiCore 安装 URL 同步指向 `v1.0.0/epiCore_1.0.0.tar.gz`（原先遗留 v0.1.1 旧链接）。
- README 安装段改为 v1.0.0 一次装齐的写法；契约版本保持 `0.1.0` 不变（契约字段未动，包版本与契约版本相互独立）。

## v0.8.0 — 2026-12-04

### epiFlow 0.1.0（L6 编排 / 缓存 / 可复现清单）

- 声明式计划 `flow_plan()`：读入 `R/pipeline_plan.R` 为对象，print 方法展示层级与流水线两张表；无第三方编排器，base R 复现 targets 核心语义。
- 输入指纹缓存：`flow_fingerprint()` 对「阶段脚本 + inputs + shared_inputs」取 MD5；`flow_run()` / `flow_run_all()` 在指纹未变且产物齐全时整段跳过（skip-if-unchanged），状态机 ran / cached / skipped_missing_data / failed / incomplete。
- 增量重跑配套：`flow_changes()` 试运行预告谁会重跑、`flow_summary()` 状态计数、`flow_state_read/write()` 维护 `state.json`、`ids=` 按流水线 id 定向重跑、`force=` 全量重跑。
- 统一可复现清单 `flow_manifest()` / `flow_manifest_write()`：计划版本、契约版本、R 版本、层级快照、各阶段状态与冒烟结果，只记相对路径。
- 静态报告站 `flow_site()`：卡片 + 执行状态表 + 隐私声明，CSS-only 无 JavaScript；`flow_check()` 承接端到端冒烟测试钩子（注入 `EPISTACK_PROJECT_ROOT` 与 `EPISTACK_SMOKE_NOQUIT`，读取 n_pass / n_fail 后恢复环境变量）。
- 自包含示例 `flow_example()`：三轮演示 ran → cached → 改输入重跑，不依赖主仓。
- 13 个导出、11 篇中文 Rd、57 项单测；`R CMD check` 0 ERROR / 0 NOTE。
- 执行前注入 `EPISTACK_PROJECT_ROOT` / `EPISTACK_OUT_DIR`，执行后恢复原值；Windows 下经 `do.call(Sys.setenv, ...)` 命名传参，已实测中文路径。

### 主仓切换

- `pipeline.R` 重写为 epiFlow 调用的入口脚本：编排语义（指纹缓存 / 增量重跑 / manifest / 报告站 / 冒烟钩子）全部移入包内，CLI 参数（`--all / --check / --force / --list / --out`）与输出格式不变。
- `R/pipeline_plan.R`：L6 `current_impl` 改 `formal`、`impl` 指向 `epi-flow/R/*.R`；新增 `flow_l6` 演示流水线；`shared_inputs` 登记 `bootstrap_flow.R` 与 epiFlow 源文件。
- 新增 `flow_demo/run_flow.R`：三阶段迷你流水线连跑三轮演示缓存语义，并用 epiReport 装配单文件《流水线演示》；站点新增「编排层能力演示」卡片。
- 新增 `bootstrap_flow.R` 加载引导；`epi_json.R` 的 JSON 子集实现随之收编为包内 `.flow_json_*`（含截断/损坏 JSON 的边界保护与未闭合字符串报错，主仓原实现遇损坏输入会死循环，此修复只进包不影响既有行为）。
- 验证：`Rscript pipeline.R --check` 9 阶段全跑通、37 项端到端基线断言全过；二次运行 9 cached / 0 ran；epiFlow 单测 57 项全过。

### 其他

- CI 工作流补上 epiFlow 的 build / check / 单测。

## v0.7.0 — 2026-12-01

### epiReport 0.1.0（L5 单文件 HTML 报告）

- 四类内联 SVG 图表原语：折线（可带基线带与圆点）、降序条形、格网热力、集中曲线；零外部资源、零 JavaScript。
- CSS 主题 `report_css()`（default / compact 两套）、装配原语 `report_table()` / `report_kpi()` / `report_stages()` / `report_card()`、一站式 `report_page()`（含 banner 警示条位）与静态站索引 `report_site()`。
- 汇编 `report_bundle()` / `report_bundle_page()`；无 JS 交互看板 `report_dashboard()`（`<details>` 展开）；分享前脱敏 `report_redact()`。
- `report_example()` 确定性合成示例与 `report_methods()` 方法速查表；18 个导出、19 篇中文 Rd、50 项单测。
- 两处端到端示例 L5 改用本包：`vertical_slice/run_e2e.R` 与 `case_panel/run_panel.R` 删除手写 SVG/CSS/装配，图表、主题与页面装配由 epiReport 提供，业务文案与数据聚合留在示例脚本内；37 项端到端基线数值与 HTML 关键断言逐项不变。
- 新增 `report_demo/run_report.R` 独立演示（能力报告 / 看板 / 脱敏三件产物）与 `report_l5` 编排阶段。

### 其他

- 主仓版本号自 v0.6.0 起跟随当次发布层（README 顶部版本行在 v0.5.0 发布时漏更，本次一并修正为 v0.7.0）。
- CI 工作流补上 epiRobust 与 epiReport 的 build / check / 单测（epiRobust 的 testthat 在 CI 未装时降级跳过）。
- `bootstrap_report.R`：与各层同款的加载引导（正式包优先，断网回退 source）。

## 未发布

- （暂无）

## v0.6.0 — 2026-11-24

新增 L3.5 卫星包 `epiRobust` 0.1.0，并接入主仓 `pipeline.R` 编排链路。

**空间稳健性体检**

- `robust_maup()`：规则格网整数倍聚合，多尺度重算 Moran's I 与 LISA，输出结论区间与符号翻转判定。
- `robust_weights()`：rook / queen / kNN 三种邻接下的方向与显著性对比。
- `robust_conley()`：Bartlett 核 Conley HAC 标准误，多距离截断与朴素 SE 对照；退化截断返回 NA 而非假标准误。
- `robust_multiplicity()`：Bonferroni 与 BH-FDR 校正，报告显著地区丢失数。
- `robust_check()` / `robust_report()`：一键体检与单文件离线 HTML 报告。Moran / LISA 公式和置换口径与 `epiSpace` 逐字一致；`Imports` 只有 `stats` / `utils`。

**验证**

- 23 项单元测试全过；`R CMD check` 0 ERROR / 1 WARNING（中文文案可移植性提示，与前几层一致）/ 0 NOTE。
- 合成演示：原始尺度 I = +0.9055，3× 聚合后翻转为 -0.0009；12 个显著热点经多重比较校正后仅剩 1 个；Conley SE 最大放大 2.04 倍。

## v0.5.0 — 2026-11-23

新增 L4 卫星包 `epiIneq` 0.1.0，并接入主仓链路。

**健康不平等**

- `ineq_counts()`：一站式入口，契约表 + SES → 集中曲线 / CI → SII → Gini → 分组分解 → 距离衰减可达性 → 七项指标摘要。
- `ineq_ci()` / `ineq_curve()`：人口加权集中曲线，CI = 1 − 2×曲线下面积（梯形法），负值表示负担集中于低 SES；手算可逐位复算。
- `ineq_sii()`：SES 人口累积中点位置对率做人口加权回归，斜率即两端预测率差，附标准误与置换无关的 p 值。
- `ineq_groups()` / `ineq_decompose()`：数值阈值或中位数二分、分位数分组；组间 / 组内 / 余量单列，率差、率比与可避免分值同出。
- `ineq_access()`：设施点距离衰减可达性，坐标单位由调用方决定；无坐标时跳过，其余指标照常给出。
- 输出：控制台摘要、CSV（三张表）、单文件 HTML 分析单；`Imports` 只有 `stats` / `utils`。

**主仓**

- L4 由正式包承担：`epiIneq`；`vertical_slice/run_e2e.R` 与 `case_panel/run_panel.R` 用 `ineq_counts()` 取代手写 CI 与率比，在各自分组口径（cut = 0.5 / median）下与旧实现逐位一致，37 项端到端基线断言未改。
- 新增 `ineq_demo/run_ineq.R` 与 `ineq_l4` 编排阶段：4×4 合成格网注入弱势高负担，CI / SII 均为负且率比 > 1，曲线与 CI 自洽。
- CI 增加 epiIneq 的 build / check / 单测；站点新增不平等分析单入口。

## v0.4.1 — 2026-11-22

统一示例数据的病种代码为 `DEMO`，并重新发布受影响的两个包。

- 源码、测试、文档与合成输入中的示例病种代码统一为 `DEMO`；契约字段、校验规则与数值结果不变，37 项端到端基线断言全过。
- `epiCore` 升至 0.1.1、`epiIngest` 升至 0.2.1，Release 分别位于 `v0.1.2` 与 `v0.2.1`；旧 tarball 资产已移除，安装链接同步更新。
- 站点隐私扫描改为拦截真实/私有数据文件名，不再按病种名匹配（否则会误伤 `demo-report.html`）。

## v0.4.0 — 2026-11-22

新增 L3 卫星包 `epiSpace` 0.1.0，并接入主仓链路。

**空间统计**

- `space_moran()`：全局 Moran's I 与双侧置换检验，`I = (n/S0)·Σw_ij z_i z_j / Σz_i²`；给定 seed 可逐位复现。
- `space_lisa()` / `space_hotspot()`：逐地区局部 I 与置换 p，按 HH / LL / HL / LH 分象限；只有显著时才标注热点、冷点或空间离群。
- `space_weights()` / `space_neighbors()`：校验权重的结构对称、无自环、无孤立地区，或从格网坐标构造 rook / queen 权重；行标准化后数值不对称属正常。
- `space_counts()` 一站式入口：权重校验 → 全局 → 局部 → 热点 → 摘要；观测值按权重矩阵的地区名对齐。
- `space_bym2_template()`：产出 BYM2 的数据清单、INLA 邻接图代码与模型模板，INLA 列为 Suggests，本包不拟合、不写文件。
- 输出：控制台摘要、CSV（逐地区 + 摘要）、单文件 HTML 分析单。

**主仓**

- L3 由正式包承担：`epiSpace`；`vertical_slice/run_e2e.R` 用 `space_moran()` 取代手写 Moran，Moran's I 与 p 值与旧实现逐项一致，37 项端到端基线断言未改。
- 新增 `space_demo/run_space.R` 与 `space_l3` 编排阶段：4×4 合成格网注入角落聚集，热点识别命中且全部落在注入区域。
- CI 增加 epiSpace 的 build / check / 单测；站点新增空间分析单入口。

## v0.3.0 — 2026-11-16

新增 L2 卫星包 `epiAlert` 0.1.0，并接入主仓链路。

**基线**

- `alert_baseline()` / `alert_counts()`：四种方法——`seasonal`（同季节窗口对数正态上界）、`pooled`（不分季节，年度默认）、`moving`（最近若干期算术均值加 k 倍标准差）、`poisson`（单侧泊松上分位）；默认按时间粒度自动选择。
- 历史只取评估期之前、且只取更早年份的同期观测，回溯评估时本期不进入自己的基线。
- `assess` 决定评估范围：`"all"` 逐期回溯（默认）、`"latest"` 只评最新周期、或年份向量。

**分级与输出**

- `alert_rules()` / `alert_rules_read()` / `alert_rules_write()`：连续期数与超出倍数两条线并看，阈值存 JSON 随项目走，校验不合格直接报错。
- `alert_summary()` 按地区汇总各级条数、最高级别与最大倍数；`alert_report()` 输出控制台、CSV 或单文件 HTML 预警单。
- `alert_methods()` 列出方法与适用粒度，`alert_example()` 提供确定性合成数据供示例与自检。

**主仓**

- L2 由正式包承担：`epiAlert`；`vertical_slice/run_e2e.R` 改用 `alert_counts()`，基线、上界、连续期数与级别与旧实现逐行一致，端到端基线未改。
- 新增 `alert_demo/run_alert.R` 与 `alert_l2` 编排阶段：注入 3 期暴发，回溯与当期各评估一遍，产物进站点。

## v0.2.0 — 2026-11-13

新增 L1 卫星包 `epiIngest` 0.2.0，并接入主仓链路。

**读取**

- `ingest_source()` / `ingest_read()` / `ingest_profile()`：CSV、TSV 与任意分隔符文本，自动识别 UTF-8 / GBK / BOM，支持目录或路径向量的多文件合并。
- `$data` 只保留契约列，`$raw` 保留原始列，`$meta` 记录编码、分隔符、md5 与强制转换失败数。
- `ingest_profile()` 输出列类型、缺失率、日期范围与重复键，用于读之前先看一眼。

**质控**

- `qc_rules()` / `qc_apply()` / `qc_report()`：必填、唯一键、数值范围、未来日期、日期断档、地区白名单、MAD/IQR 异常值、跨字段一致性八类规则。
- `error` 级剔除该行，`warn` 级保留并标记，逐行记录到行号；`ingest_on_warn()` 可全局把 warn 也当作剔除或报错。
- 规则可 `qc_rules_write()` 存成 JSON 随项目走；报告输出到控制台、CSV（含逐行明细）或单文件 HTML。

**其他能力**

- `ingest_lineage()` 记录文件 md5、规则哈希与行数变化，可写 JSON 归档。
- `ingest_desensitize()` 提供加盐 SHA-256 假名与可选日期平移；盐值不写入元数据。
- 适配器：Excel（`readxl`）、数据库（`DBI`）、HTTP 接口（base R，自带 JSON 解析）、栅格 zonal 统计（`terra`）。全部在 `Suggests`，缺包时 `epi_ingest_capabilities()` 明确报出缺哪个，不静默降级。
- `ingest_counts()` 直接输出 `epi_contract`，内部只调用一次 `epiCore::read_counts()`，与直接调用的结果一致。

**主仓**

- L1 由正式包承担：`epiIngest`；`vertical_slice/run_e2e.R` 改用 `ingest_counts()`，契约与邻接结果不变。
- 新增演示阶段 `ingest_demo/`：合成数据 → 读取画像 → 质控单 → 契约比对 → 血缘。
- `bootstrap_ingest.R` 优先使用已安装的包，装不上回退源码加载。

## v0.1.1 — 2026-11-11

- `epiCore` 提供源码 tarball 资产，可用一行 `install.packages("<Release URL>", repos = NULL, type = "source")` 安装，无需 clone 仓库、无需 Rtools。
- 补齐中英文 README 的安装与快速开始章节。
- Windows 上用 `remotes::install_github()` 安装子目录包时，外部 `tar` 无法处理中文文件名；先 `Sys.setenv(TAR = "internal")` 再装，或改用 Release tarball。

## v0.1 — 2026-11-10

首个版本，`epiCore` 0.1.0。

- 契约：`date, region, count, population, disease`，附 `geo` 编码表与 `W` 邻接权重；`epi_schema()` / `validate_contract()` 校验主键唯一、计数非负、人口为正。
- 读取：`read_counts()` 完成列名别名匹配、BOM 与行政后缀清理、日期解析（`YYYY` / `YYYY-MM` / `YYYY-MM-DD`）、去重与脏行剔除、人口分母回填、周期映射、邻接构建。
- 地区与空间：`normalize_region()`、`epi_region_codes()`、`epi_adjacency()`（格网 rook/queen）、`epi_read_graph()`（INLA `.graph`），自动对称化并对孤岛报错。
- 周期：`epi_period()` 支持 week / month / quarter / year 与自动推断。
- 交付：40 项单测、可 `R CMD INSTALL` 安装、`bootstrap_core.R` 断网源码回退；六层端到端示例与编排入口 `pipeline.R`。
