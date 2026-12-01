# epiReport

EpiStack 体系的 **L5 层**：把各层结果变成能直接转发的报告。
契约结果 → 内联 SVG → 单文件 HTML；另附静态报告站与 CSS 交互看板。

- **零外部依赖**：`Imports` 只有 `stats` / `utils`。不装 pandoc、rmarkdown 也能出图出报告。
- **单文件离线**：HTML 自包含，无外链、无 JavaScript，可直接发出或离线打开。
- **分享前脱敏**：`report_redact()` 用正则把敏感串换成掩码，图表与表格共用转义出口。

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v0.7.0/epiReport_0.1.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiReport)
```

纯 base R，无编译代码，Windows 不需要 Rtools。

## 五分钟上手

```r
library(epiReport)

d <- report_example()                  # 8 地区 × 12 期合成数据

# 四类图，都是内联 SVG 字符串
svg_line(1:12, d$band$upper - 16, upper = d$band$upper)   # 折线 + 基线带
svg_bar(d$grid$region, d$grid$value)                      # 横向条形
svg_grid(d$grid$region, d$grid$row, d$grid$col, d$grid$value)  # 格网热力
svg_lorenz(d$lorenz$cum_pop, d$lorenz$cum_value)          # 集中曲线

# 一站式报告
b <- report_bundle("示例报告",
        kpis = list(n = list(value = 8, label = "地区", tone = "g")),
        sections = list(s1 = list(title = "格网", html = svg_grid(
          d$grid$region, d$grid$row, d$grid$col, d$grid$value))))
report_bundle_page(b, "report.html")
```

推荐入口是 `report_bundle()` + `report_bundle_page()`；也可以只用
`report_page()` 自己装配，或单独调用任一图表/原语函数。

## 能做什么

| 函数 | 作用 |
|---|---|
| `svg_line()` / `svg_bar()` / `svg_grid()` / `svg_lorenz()` | 四类内联 SVG 图 |
| `report_css()` | 两套 CSS 主题（`default` / `compact`） |
| `report_table()` / `report_kpi()` / `report_stages()` / `report_card()` | HTML 装配原语 |
| `report_page()` | 单文件 HTML 写出 |
| `report_site()` | 静态报告站索引 |
| `report_dashboard()` | CSS-only 交互看板（`<details>`，无 JS） |
| `report_redact()` / `report_escape()` | 分享前脱敏与 HTML 转义 |
| `report_bundle()` / `report_bundle_page()` | 一站式汇编与渲染 |
| `report_example()` / `report_methods()` | 合成示例与方法表 |

## 脱敏

报告里的人物、机构或真实地区名，常在转发前才需要遮掉：

```r
tab <- data.frame(region = c("北京朝阳", "上海浦东"), count = c(10, 20))
report_redact(tab, c("朝阳", "浦东"))
#   region    count
#   北京**     10
#   上海**     20
```

数值列不会被改动。脱敏在拼报告前对数据做，不影响上游分析结果。

## 已知限制

- 只做展示：不重算任何指标，输入什么数值就画什么数值。
- 图表是内联 SVG，不依赖浏览器执行脚本；因此没有缩放/筛选等动态交互。
- `report_dashboard()` 的交互来自 HTML `<details>`，老浏览器可能样式不同。
- 脱敏用正则匹配，命中范围由调用方定义；转发前仍应人工复核。

*EpiStack v0.7.0 · 2026-11-25 · MIT*
