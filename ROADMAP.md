# 路线图

EpiStack 按层交付：每层都是一个独立 R 包，层间的契约不变。已经发布的版本可以单独安装使用，整条链路也可以一起跑。

## 当前状态

| 层 | 包 | 状态 | 内容 | 版本 |
|---|---|---|---|---|
| L0 | `epiCore` | 已发布 | 契约 schema、地区编码、邻接权重、`read_counts()`、质控、周期映射 | [v0.1](https://github.com/Rythonme/EpiStack/releases/tag/v0.1) · [v0.1.1](https://github.com/Rythonme/EpiStack/releases/tag/v0.1.1) |
| L1 | `epiIngest` | 已发布 | 多源读取、规则化质控、质控单、血统、脱敏、适配器 | [`v0.2.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.2.0) |
| L2 | `epiAlert` | 已发布 | 季节性基线、异常信号、阈值配置 | [`v0.3.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.3.0) |
| L3 | `epiSpace` | 已发布 | Moran / LISA / 热点、BYM2 模板 | [`v0.4.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.4.0) |
| L3.5 | `epiRobust` | 已发布 | MAUP、邻接敏感性、Conley HAC SE、多重比较校正、体检报告 | [`v0.6.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.6.0) |
| L4 | `epiIneq` | 已发布 | 集中指数 / SII / 分解、可达性 | [`v0.5.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.5.0) |
| L5 | `epiReport` | 已发布 | 内联 SVG 图表、单文件报告装配、脱敏、无 JS 看板 | [`v0.7.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.7.0) · [v1.0.0](https://github.com/Rythonme/EpiStack/releases/tag/v1.0.0) |
| L6 | `epiFlow` | 已发布 | 声明式编排、输入指纹缓存与增量重跑、统一 manifest、报告站 | [`v0.8.0`](https://github.com/Rythonme/EpiStack/releases/tag/v0.8.0) · [v1.0.0](https://github.com/Rythonme/EpiStack/releases/tag/v1.0.0) |
| L7 | `epiCluster` | 已发布 | 连通 zone 生长、Kulldorff 泊松时空扫描、蒙特卡洛 p 值、零假设对照 | [`v1.1.0`](https://github.com/Rythonme/EpiStack/releases/tag/v1.1.0) |
| L8 | `epiEval` | 已发布 | ITS（水平/斜率变化 + 调和季节项）、DiD（双向固定效应）、平行趋势检验 | [`v1.2.0`](https://github.com/Rythonme/EpiStack/releases/tag/v1.2.0) |
| L9 | `epiSeries` | 已发布 | NB2 前瞻预测（趋势 + 调和季节项，区间取 NB 分位数）、滚动原点回测（MAE/RMSE/覆盖率） | [`v1.3.0`](https://github.com/Rythonme/EpiStack/releases/tag/v1.3.0) |
| L10 | `epiSurv` | 已发布 | 直接法 ASR（delta 区间）、间接法 SMR（精确 Poisson 区间）、Segi(1960) 标准人口 | [`v1.4.0`](https://github.com/Rythonme/EpiStack/releases/tag/v1.4.0) |

L7 由正式包 `epiCluster` 承担：纯空间层回答「哪里聚集」，时空扫描同时回答
「什么时候、哪里」；连通 zone × 连续时间窗全候选一次向量化算完，
蒙特卡洛纯 base R 数秒完成，零假设数据不报警。

L8 由正式包 `epiEval` 承担：预警回答「有没有异常」，扫描回答「何时何地
聚集」，效果评估回答最后一步「干预之后变了多少」。ITS 与 DiD 都由
`stats::glm` 完成（分段准泊松 / 双向固定效应），DiD 附平行趋势检验，
拒绝时打印明确提示慎读效应。

L9 由正式包 `epiSeries` 承担：预警的基线带是「同期对照」，前瞻预测是
「自身趋势外推」，两者超界互相印证。NB2 的 Fisher scoring 与轮廓似然
theta 全部自写、纯 base R；预测区间取负二项分位数，过散度自动进宽度；
`series_backtest()` 强制「先回测再可信」。

L10 由正式包 `epiSurv` 承担：粗率比较的经典陷阱是年龄结构差被误读为
风险差——直接法用同一把标准权重调平结构（地区间比较），间接法回答
「相比参照高多少倍」（小样本更稳）。契约随之升级 v0.2（可选年龄组
维度，纯增量、下游零感知），标化全部纯 base R 完成。

## v1.0 里程碑（2026-12-04）

- 八包统一升版 `1.0.0` 并随 [v1.0.0 Release](https://github.com/Rythonme/EpiStack/releases/tag/v1.0.0) 发布，一次装齐全链路。
- 新增 `pilot_sim/run_pilot.R` 全层集成模拟数据试点：36 街道 × 24 月 × 2 病种合成面板，L1→L5 一条链路，注入的空间聚集与不平等方向全部被正确还原（详见 [CHANGELOG](CHANGELOG.md)）。
- 后续方向：真实数据试点（只需 `--monthly` 指向本地 CSV 或 case_panel 的本地数据路径）、时间粒度扩展验证、以及按需拆分的部署文档。

L6 已由正式包 `epiFlow` 承担：`pipeline.R` 是编排入口，计划、指纹缓存、增量重跑、manifest、报告站与冒烟自检全部在包内完成。

## 版本约定

- 每个包独立版本，遵循[语义化版本](https://semver.org/lang/zh-CN/)；包里不带跨包依赖，只依赖契约字段本身。
- 契约版本独立于包版本：字段增删或类型变更才提升主版本，并同步 `epi-core/inst/contract/schema.json`。
- 发布物包含源码包 tarball，写进脚本时用固定 URL，便于复现。

## 数据与隐私

- 仓库只含合成数据：`demo/make_demo_data.R` 以固定种子生成 31 个虚构地区（`D01`–`D31`）的面板与邻接，不对应任何真实行政区。
- 真实监测数据不随仓库分发：通过不入库的 `case_panel/data_paths.local.R` 或 `EPISTACK_PANEL_*` 环境变量指向本地文件，数据只读、产物留在本地。
- CI 只跑合成数据；发布站点出现 `*.rds` 或本地数据路径即判失败。

## 已知限制

- 时间粒度支持周 / 月 / 季 / 年，但月度示例目前使用合成数据；换成真实月度直报数据只需 `--monthly` 指向对应 CSV。
- CI 只覆盖 Ubuntu + 最新 R；Windows 与 macOS 由维护者在本地验证。
- 质控规则是可配置的默认值，不同病种的报告阈值需要自行校准。
