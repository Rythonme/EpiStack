# epiFlow

EpiStack 体系的 **L6 层**：把声明式分层计划变成可增量重跑的编排。
计划 → 输入指纹缓存 → 阶段执行 → 统一 manifest → 静态报告站。

- **零外部依赖**：`Imports` 只有 `tools`。断网、只装 base R 也能完整编排。
- **增量重跑**：每个阶段对「自身脚本 + 共享输入」取 MD5 指纹，输入未变且产物齐全就整段跳过（targets 的 skip-if-unchanged 语义）。
- **可复现清单**：manifest 记录计划版本、契约版本、R 版本与各阶段状态，只记相对路径。

## 安装

```r
install.packages(
  "https://github.com/Rythonme/EpiStack/releases/download/v0.8.0/epiFlow_0.1.0.tar.gz",
  repos = NULL, type = "source"
)
library(epiFlow)
```

纯 base R，无编译代码，Windows 不需要 Rtools。

## 五分钟上手

```r
library(epiFlow)

plan <- flow_plan(".")                # 读入 R/pipeline_plan.R（含层级与流水线声明）
print(plan)                           # 两张表：层级清单 + 流水线清单

res <- flow_run_all(plan, out_dir = "pipeline_out")   # 只跑合成数据链路，CI 安全
flow_summary(res)                     # total / ran / cached / skipped / failed

flow_changes(plan, out_dir = "pipeline_out")   # 试运行：不执行脚本，预告谁会重跑
flow_run_all(plan, ids = "vertical_slice")     # 只重跑一条流水线
flow_run_all(plan, force = TRUE)               # 忽略缓存全量重跑
```

也可以不用本仓库计划，直接编排自己的阶段：

```r
plan <- list(
  shared_inputs = "common.R",
  pipelines = list(
    list(id = "gen",    script = "01_gen.R",    outputs = "counts.csv"),
    list(id = "report", script = "02_report.R", outputs = "report.html")
  ))
res <- flow_run_all(plan, out_dir = "out")
```

阶段执行前会设置 `EPISTACK_PROJECT_ROOT` / `EPISTACK_OUT_DIR` 环境变量
（执行后恢复），脚本里用 `Sys.getenv("EPISTACK_OUT_DIR")` 找到自己的产物目录。

## 能做什么

| 函数 | 作用 |
|---|---|
| `flow_plan()` | 读入声明式编排计划（含 print 方法） |
| `flow_fingerprint()` | 输入指纹（MD5，缺失文件记 MISSING） |
| `flow_state_read()` / `flow_state_write()` | 阶段缓存状态 `state.json` 读写 |
| `flow_run()` / `flow_run_all()` | 单阶段 / 多阶段执行（跳过判定内建） |
| `flow_changes()` | 试运行：哪些阶段下次会重跑 |
| `flow_summary()` | 阶段结果计数与总耗时 |
| `flow_manifest()` / `flow_manifest_write()` | 统一可复现清单 |
| `flow_site()` | 静态报告站（卡片 + 状态表 + 隐私声明，无 JS） |
| `flow_check()` | 端到端冒烟测试钩子（读 n_pass / n_fail） |
| `flow_example()` | 自包含三轮演示：ran → cached → 改输入重跑 |

## 缓存语义

```
阶段状态判定（flow_run）：
  requires 指向的数据缺失        → skipped_missing_data（CI 安全）
  指纹未变 且 产物齐全           → cached（一行脚本都不执行）
  其余                          → source 执行 → ran / incomplete / failed
```

指纹覆盖「阶段自身脚本 + 计划声明的 inputs + 共享 shared_inputs」，
其中任何一个文件的内容变了，该阶段就会重跑。缓存粒度是「阶段」而非
「数据行」，正好匹配月度批处理的节奏；`state.json` 保存上次指纹，
可以安全地删除后全量重建。

## 与本仓库 pipeline.R 的关系

`pipeline.R` 是编排入口：把计划交给 `flow_run_all()`，外加仓库根目录特有的
站点卡片清单；编排语义全部在本包。计划文件的唯一约定是定义
`EPI_STACK_PLAN` 列表（`pipelines` 必填，元素含 `id` / `script` /
`outputs`），层级与产物契约不因实现调整而变化。

## 单元测试

```bash
Rscript epi-flow/tests/test_epi_flow.R   # 57 项断言，零第三方依赖
```
