# epiSeries

EpiStack 第 9 层（L9）：监测计数的**负二项前瞻预测**。预警回答「有没有异常」，
扫描回答「何时何地聚集」，评估回答「干预起了多大作用」，epiSeries 回答
下一步：「**接下来几期大概是什么水平？区间有多宽？**」

- **NB2 回归**：对数尺度线性趋势 + 调和季节项 + 人口 offset；Fisher
  scoring（IRLS 权重 mu/(1+mu/theta)）自写实现，离散参数 theta 由轮廓
  似然给出——不引 MASS / forecast，`Imports` 只有 `stats` / `utils`
- **区间即分布**：预测区间直接取负二项分布分位数，过散度自动进入区间
  宽度；Pearson 散度 <= 1 时自动退化为泊松（theta = Inf）
- **先回测再可信**：`series_backtest()` 滚动原点重演「只看过去」的拟合
  与外推，报告 MAE / RMSE / MAPE 与 80% / 95% 区间覆盖率
- 输入就是 EpiStack 契约（region / 时期 / count / population），多地区
  自动按时期加总

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v1.3.0/epiSeries_1.0.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiSeries)
```

## 一分钟上手

```r
ex <- series_example()        # 确定性合成示例：12 地区 × 48 期，
                              # 最后 3 期注入 2 倍上抬
ex$result                     # 前 45 期拟合、前瞻 3 期：
                              # 3 期观测全部越过 95% 区间上界
ex$backtest                   # 平滑数据的滚动原点回测

# 自己的数据（契约表来自 epiCore::read_counts()）：
fc <- series_forecast(contract, horizon = 3)          # 或期号指定
bt <- series_backtest(contract, n_test = 6, horizon = 1)
bt$metrics$coverage95        # < 0.9 就别急着用点预测
```

## 设计细节

- 拟合要求 ≥ 12 期；序列短于 3 个季节周期会给出警告
- 未来期设计矩阵与历史共用同一趋势中心与谐波相位（拼接后统一构造），
  人口 offset 取最近一期
- 点预测 = NB 均值；区间 = qnbinom 与正态近似取包络（mu 很大时分位数
  法因离散跳变偏窄）
- 纯 base R，48 期序列 + 6 个回测原点秒级完成

## 本地自测

```r
source("tests/test_epi_series.R", encoding = "UTF-8")   # 不依赖 testthat
```

## 上下游

- 上游：`epiCore::read_counts()` 的契约对象可直接传入
- 同层：`epiAlert` 的基线带是「同期对照」，epiSeries 是「自身趋势外推」，
  两者超界可以互相印证；`epiEval` 在干预后再评估效果
- 下游：`$forecast` / `$backtest$metrics` 可直接进 `epiReport` 的
  卡片与表格
