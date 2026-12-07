# epiCluster

EpiStack 第 7 层（L7）：监测计数的**时空聚集扫描**。在地区 × 时期的计数表上
运行 Kulldorff 泊松时空扫描统计——同时回答「**什么时候、哪里**」一起异常，
这是纯空间分析（epiSpace 的 Moran / LISA）给不出的维度。

- 零第三方依赖：`Imports` 只有 `stats` / `utils`，断网、不装 Rtools 也能用
- 全部候选窗口一次向量化算完，999 次蒙特卡洛在纯 base R 下数秒完成
- p 值取 `(1 + #{sim ≥ obs}) / (1 + B)`，永不报 0

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v1.1.0/epiCluster_1.0.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiCluster)
```

## 一分钟上手

```r
ex <- cluster_example()        # 自带确定性合成示例：5×5 格网、12 月、注入聚集
ex$result                     # 打印主聚集：O/E、LLR、p 值、时间窗
head(ex$result$clusters)      # 全部候选聚集的明细表
```

自己的数据（契约表来自 `epiCore::read_counts()`，邻接来自
`epiCore::read_counts()$W` 或含 `region / row / col` 的格网表）：

```r
# 一站式：自动生长 zone、自动取 period / year 作时间轴
r <- cluster_scan(contract, n_mc = 999, seed = 42)

# 需要控制扫描粒度时，先生成 zone 再传入
zn <- cluster_zones(W, pop = population, max_zone = 10, order = "population")
r  <- cluster_scan(contract, zones = zn, max_window = 6, n_mc = 999)
r$clusters
```

## 工作原理

| 步骤 | 函数 | 说明 |
|---|---|---|
| 候选生成 | `cluster_zones()` | 从每个种子地区沿邻接逐层生长连通 zone；扩展候选按人口多者优先（确定性、可复现），zone 大小从 1 到 `max_zone` 全覆盖 |
| 统计检验 | `cluster_scan()` | 零假设 E_zt = C·p_z·p_t（地区人口占比 × 时期计数占比）；对每个 zone × 时间窗算泊松似然比 LLR，最大者为主聚集，其余按「时空单元无重叠」贪心取次级 |
| 显著性 | `cluster_scan(n_mc =)` | 条件多项零假设模拟；观测 LLR 与「每次模拟的最大 LLR」分布比较，报告各聚集 p 值 |

主聚集不显著时 `$clusters` 可能为空表——这本身是结论：当前面板没有
值得追的时空异常。`cluster_example(inject = FALSE)` 提供零假设对照。

## 与其他层的关系

- 上游：`epiCore::read_counts()` 的契约表与权重矩阵；没有上游权重时
  用格网 `row / col` 自建 rook 邻接
- 同层：`epiSpace` 找「哪些地区」（截面），`epiCluster` 找「哪些地区 × 哪些时期」
- 下游：`$clusters` 可直接交给 `epiReport` 装配进单文件报告

## 隐私

本包不读网络、不写注册表、不产生任何外部请求；示例数据为确定性合成。
真实监测数据在调用方本地，随报告输出时请配合 `epiReport::report_redact()` 脱敏。
