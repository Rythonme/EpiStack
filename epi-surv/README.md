# epiSurv

EpiStack 第 10 层（L10）：**年龄标化**。预警回答「有没有异常」，扫描回答
「何时何地聚集」，评估回答「干预变了多少」，预测回答「接下来什么水平」，
epiSurv 回答比较的前提问题：「**这个差异是真的，还是年龄结构差异？**」

- **直接法 ASR**（`surv_standardize`）：`ASR = Σ wᵢ·cᵢ/nᵢ`，同一把标准
  权重量所有地区；delta 法 Wald 区间，各年龄组独立 Poisson
- **间接法 SMR**（`surv_indirect`）：期望数 = Σ 年龄组人口 × 参照年龄别率，
  SMR 区间为精确 Poisson（`stats::poisson.test`）；参照率可由参照地区
  （历史 / 低风险组）现场估计
- **内置标准人口**（`surv_stdpop`）：Segi(1960) 世界标准，18 个五岁组
  每千人权重合计恰为 100；自定义分组传 `weights` 即可
- 纯 base R，不引 epitools / popEpi / stdReg；`Imports` 只有 stats / utils

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v1.4.0/epiSurv_1.0.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiSurv)
```

## 一分钟上手

```r
ex <- surv_example()      # 确定性合成示例：12 地区 × 4 年龄组
ex$asr                    # 老年区粗率约 2 倍 → ASR 归一（结构调平）
ex$smr                    # 注入 1.5× 的地区 SMR ≈ 1.5，精确区间

# 自己的数据（契约 v0.2 年龄层读入）：
core <- read_counts(raw, geo = geo, by_age = TRUE)   # age 列自动识别
asr <- surv_standardize(core, per = 100000)
smr <- surv_indirect(core, ref = core_low_risk)      # 参照地区现场估计
asr$table                            # region / crude / asr / lo / hi
smr$table$flag                       # 高于参照 / 低于参照 / 与参照相容
```

## 设计细节

- 输入统一：契约对象（v0.2 `by_age = TRUE`）或带 age 列的长表；
  同键重复行自动按地区 × 年龄组聚合
- 契约约定：携带 age 列时 population 必须为**该年龄组人口**（区域总
  人口不可回填年龄组）；缺人口、空标签、负计数均显式报错
- 直接法需要年龄别人口（数据要求高）；间接法只需总观察数与期望数，
  小样本更稳——两者可互为印证
- 年龄组必须与标准权重一一对应，缺失即报错，不做静默归并

## 本地自测

```r
source("tests/test_epi_surv.R", encoding = "UTF-8")   # 不依赖 testthat
```

## 上下游

- 上游：`epiCore::read_counts(..., by_age = TRUE)` 的年龄层契约对象
  可直接传入（契约 v0.2 新增年龄组维度，无 age 列时全栈行为不变）
- 下游：`$table` 可直接进 `epiReport` 的卡片与表格；ASR 序列可接
  `epiSeries` 做前瞻，SMR 标记可接 `epiAlert` 做分级
