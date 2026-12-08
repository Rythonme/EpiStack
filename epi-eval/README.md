# epiEval

EpiStack 第 8 层（L8）：监测计数的**干预效果评估**。回答政策评估的核心问题——
「**干预之后，计数真的变了吗？变了多少？**」提供两种互补设计：

- **ITS（中断时间序列）**：分段准泊松 GLM，同时估计干预前趋势、干预首期
  水平变化与干预后斜率变化，可选两阶调和季节项；适合没有对照组、只有
  干预点前后序列的场景
- **DiD（双重差分）**：双向固定效应（地区 + 时期）准泊松 GLM，对照组吸收
  全市共同冲击，并附干预前平行趋势检验；适合「处理地区 vs 对照地区」面板

- 零第三方依赖：`Imports` 只有 `stats` / `utils`，两个模型都由 `stats::glm`
  完成，断网、不装 Rtools 也能用
- 输入就是 EpiStack 契约（region / 时期 / count / population），率比模型
  以人口为 offset
- 置信区间用准泊松残差自由度的 t 分位构造，过散度自动吸收

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v1.2.0/epiEval_1.0.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiEval)
```

## 一分钟上手

```r
ex <- eval_example()          # 确定性合成示例：12 地区 × 48 期，
                              # 处理组 R09–R12 在第 37 期起注入抬升
ex$result_its                 # ITS：水平变化 RR ≈ 1.40、斜率变化 RR ≈ 1.01
ex$result_did                 # DiD：处理后 RR ≈ 1.46、平行趋势不拒绝

# 自己的数据（契约表来自 epiCore::read_counts()）：
its <- eval_its(city_series, intervention = "2026-01")   # 或期号 / Date
did <- eval_did(panel, treated = c("A区", "B区"),
                intervention_time = "2026-01")
```

## 设计细节

| 设计 | 模型 | 识别假设 |
|------|------|----------|
| `eval_its` | `count ~ t + post + t:post + offset(log(pop))`（+ 调和季节项） | 无未预期的混杂冲击 |
| `eval_did` | `count ~ treated_post + factor(region) + factor(t) + offset(log(pop))` | 干预前平行趋势（附检验） |

- `pre_trend$p_value >= 0.05` 才宜解读 DiD 效应；拒绝平行时打印会明确提示
- ITS 至少 6 期干预前 + 3 期干预后；季节项需要 ≥ 24 期
- 纯 base R，48 期 × 12 地区面板秒级完成

## 本地自测

```r
source("tests/test_epi_eval.R", encoding = "UTF-8")   # 不依赖 testthat
```

## 上下游

- 上游：`epiCore::read_counts()` 的契约对象可直接传入
- 同层：`epiAlert` 回答「有没有异常」，`epiCluster` 回答「何时何地聚集」，
  `epiEval` 回答「干预起了多大作用」
- 下游：结果对象（`$coefs` / `$effect` / `$group_period`）可直接进
  `epiReport` 的卡片与表格
