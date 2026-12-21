// EpiStack 交付看板 · 唯一数据源
// 状态变化时只改本文件，刷新 项目进展看板.html 即生效，无需改动 HTML。
// status: done | doing | todo | backlog
window.KANBAN_DATA = {
  project: {
    name: "EpiStack",
    subtitle: "传染病监测数据的分析链路 · 分层实现，契约统一",
    repo: "github.com/Rythonme/EpiStack（公开 · MIT）",
    updated: "2026-12-04",
    owner: "Rythonme",
    target: "逐月补全 L6，每层可独立安装（八层已全部交付）"
  },
  columns: [
    { id: "todo",    title: "待办",   color: "#718096" },
    { id: "doing",   title: "进行中", color: "#2c7bc9" },
    { id: "done",    title: "已完成", color: "#2e9e6b" },
    { id: "backlog", title: "后续层", color: "#8e7cc3" }
  ],
  tasks: [
    { id: "E1", title: "L0 契约层 epiCore 0.1.0", desc: "契约 schema、地区编码、邻接权重、read_counts()、质控与周期映射；40 项单测，R CMD check 0 ERROR", tag: "发布", week: "v0.1", status: "done" },
    { id: "E2", title: "六层端到端示例", desc: "合成 16 地区面板跑通 L0 → L6，产出预警清单与单文件 HTML 报告；固定种子，结果可复现", tag: "示例", week: "v0.1", status: "done" },
    { id: "E3", title: "编排与集成基线", desc: "pipeline.R 分层计划、输入指纹缓存、统一 manifest；27 项指标与 10 项结构断言作为回归基线", tag: "工程", week: "v0.1", status: "done" },
    { id: "E4", title: "CI 与报告站", desc: "R CMD build/check 作为门禁，每晚重跑链路并把合成数据报告发布到 Pages", tag: "工程", week: "v0.1.1", status: "done" },
    { id: "E5", title: "源码包分发", desc: "Release 附带源码 tarball，一行 install.packages(URL) 即可安装，无需 clone 与 Rtools", tag: "发布", week: "v0.1.1", status: "done" },
    { id: "E6", title: "L1 接入层 epiIngest 0.2.0", desc: "多源读取、8 类质控规则、质控单、血缘 JSON、脱敏、可选适配器；16 个导出函数，96 项断言", tag: "发布", week: "v0.2.0", status: "done" },
    { id: "E7", title: "L2 预警层 epiAlert 0.1.0", desc: "四种基线方法、连续超限与倍数分级、按地区汇总、单文件预警单；11 个导出函数，86 项断言", tag: "发布", week: "v0.3.0", status: "done" },
    { id: "E8", title: "L3 空间层 epiSpace 0.1.0", desc: "全局 Moran 置换检验、局部 LISA 四象限、显著热点/冷点、BYM2 模板；11 个导出函数，67 项断言", tag: "发布", week: "v0.4.0", status: "done" },
    { id: "E9", title: "L4 不平等层 epiIneq 0.1.0", desc: "人口加权集中曲线与 CI、SII 加权回归、SES 分组分解、距离衰减可达性；12 个导出函数，63 项断言", tag: "发布", week: "v0.5.0", status: "done" },
    { id: "R1", title: "L3.5 稳健性层 epiRobust 0.1.0", desc: "MAUP 多尺度聚合、rook/queen/kNN 权重敏感性、Conley HAC 空间稳健 SE、Bonferroni/BH-FDR 多重比较；单文件 HTML 体检报告；23 项单测，R CMD check 0 ERROR；已作为 L3.5 stage 接入 pipeline.R", tag: "体检", week: "v0.6", status: "done" },
    { id: "R2", title: "L5 报告层 epiReport 0.1.0", desc: "四类内联 SVG 图表（折线/条形/格网/集中曲线）、CSS 主题与单文件装配、report_bundle 汇编、无 JS 交互看板、report_redact 脱敏；18 个导出函数，50 项断言；切片 L5 改用本包，golden 37 项不变", tag: "发布", week: "v0.7", status: "done" },
    { id: "R3", title: "L6 编排层 epiFlow 0.1.0", desc: "声明式计划 flow_plan、输入指纹缓存与增量重跑（targets skip-if-unchanged 语义，纯 base R 复现）、统一 manifest、试运行 flow_changes、静态报告站、golden 冒烟钩子；13 个导出函数，57 项断言；pipeline.R 重写为薄封装，二次运行 9 cached / 0 ran，golden 37 项不变", tag: "编排", week: "v0.8", status: "done" },
    { id: "R4", title: "v1.0 全层集成与模拟试点", desc: "八包统一 1.0.0 并随 v1.0.0 Release 发布；新增 pilot_sim 全层集成试点：36 街道 × 24 月 × 2 病种合成面板，L1 质控→L2 回溯预警→L3 热点→L3.5 稳健→L4 不平等→L5 集成报告一条链路；注入的聚集与不平等方向全部正确还原（Moran +0.70 / CI -0.34 / 率比 3.2）；golden 37 项不变，二次运行 10 cached / 0 ran", tag: "里程碑", week: "v1.0", status: "done" },
    { id: "R5", title: "L7 时空聚集层 epiCluster 1.0.0", desc: "Kulldorff 泊松时空扫描：连通 zone 逐层生长（人口优先、确定性）、时间窗全候选似然比一次向量化算完，999 次蒙特卡洛纯 base R 数秒、p 永不报 0；注入的 4 街道 × 3 月聚集被还原（O/E 2.35、p=0.002、时间窗吻合），零假设面板不报警；4 导出 29 断言；--check 11 阶段全通，二次运行 11 cached / 0 ran", tag: "方法", week: "v1.1", status: "done" },
    { id: "R6", title: "L8 效果评估层 epiEval 1.0.0", desc: "干预效果评估双设计：ITS 分段准泊松 GLM（水平变化 + 斜率变化 + 两阶调和季节项，CI 用残差自由度 t 分位）与 DiD 双向固定效应（处理组抬升 RR + 平行趋势检验，拒绝时明确提示慎读）；同一注入（水平 1.40 / 斜率 1.012）被同时还原：ITS RR 1.400、DiD RR 1.461、平行趋势 p=0.93，零假设均不显著；4 导出 33 断言；--check 12 阶段全通，二次运行 12 cached / 0 ran", tag: "方法", week: "v1.2", status: "done" },
    { id: "R7", title: "L9 前瞻预测层 epiSeries 1.0.0", desc: "NB2 前瞻预测：趋势 + 调和季节项 + 人口 offset，Fisher scoring 与轮廓似然 theta 自写纯 base R（不引 MASS/forecast），区间取 NB 分位数 + 正态包络；滚动原点回测（MAE/RMSE/MAPE/覆盖率）；注入末 3 期 ×2 上抬被前瞻识别（3/3 越过 95% 上界），零假设 0/3 且误差 < 3%，回测 MAPE 0.72%、覆盖 6/6；4 导出 38 断言；--check 13 阶段全通，二次运行 13 cached / 0 ran", tag: "方法", week: "v1.3", status: "done" },
    { id: "R8", title: "L10 年龄标化层 epiSurv 1.0.0 + 契约 v0.2", desc: "epiCore 契约升级 v0.2：age 列自动识别，默认按期加总下游零感知、by_age 保留年龄层（主键扩展+查重同步），golden 仅 3 个版本键变化、链路 27 项结果分毫未动；epiSurv 1.0.0：直接法 ASR（delta 区间，Segi1960 标准人口/自定义权重）与间接法 SMR（精确 Poisson 区间，参照地区现场估计）；粗率比 1.66 → ASR 比 0.99 消除结构悖论，注入 1.5× 被双法还原，零假设区间全覆盖 1；5 导出 41 断言；--check 14 阶段全通，二次运行 14 cached / 0 ran", tag: "方法", week: "v1.4", status: "done" }
  ],
  milestones: [
    { name: "v0.1 · epiCore", date: "2026-11-10", state: "done" },
    { name: "v0.1.1 · 安装渠道", date: "2026-11-11", state: "done" },
    { name: "v0.2.0 · epiIngest", date: "2026-11-13", state: "done" },
    { name: "v0.3 · epiAlert", date: "2026-11-16", state: "done" },
    { name: "v0.4 · epiSpace", date: "2026-11-22", state: "done" },
    { name: "v0.4.1 · 发布物清理", date: "2026-11-22", state: "done" },
    { name: "v0.5 · epiIneq", date: "2026-11-23", state: "done" },
    { name: "v0.6 · epiRobust", date: "2026-11-24", state: "done" },
    { name: "v0.7 · epiReport", date: "2026-12-01", state: "done" },
    { name: "v0.8 · epiFlow", date: "2026-12-04", state: "done" },
    { name: "v1.0 · 全层集成", date: "2026-12-04", state: "done" },
    { name: "v1.1 · epiCluster", date: "2026-12-07", state: "done" },
    { name: "v1.2 · epiEval", date: "2026-12-08", state: "done" },
    { name: "v1.3 · epiSeries", date: "2026-12-14", state: "done" },
    { name: "v1.4 · epiSurv", date: "2026-12-21", state: "done" }
  ],
  changelog: [
    { date: "2026-12-21", text: "v1.4.0：L10 年龄标化层 epiSurv 发布 + 契约升 v0.2。epiCore 年龄组维度纯增量落地（默认加总下游零感知、by_age 保留年龄层）；epiSurv 直接法 ASR 与间接法 SMR 双设计还原注入、粗率悖论被调平、零假设不误报；新增 surv_demo 演示与 surv_l10 编排阶段；--check 14 阶段全通、37 项端到端基线不变。纵向路线（聚集→评估→预测→标化）全部落地。"},
    { date: "2026-12-14", text: "v1.3.0：L9 前瞻预测层 epiSeries 发布。NB2 回归前瞻外推（趋势 + 调和季节项，区间取 NB 分位数、过散度自动进宽度）+ 滚动原点回测（先回测再可信）；注入末期上抬被前瞻识别且零假设不误报；新增 series_demo 演示与 series_l9 编排阶段；--check 13 阶段全通、37 项端到端基线不变。"},
    { date: "2026-12-08", text: "v1.2.0：L8 效果评估层 epiEval 发布。ITS 分段准泊松 GLM（水平/斜率变化 + 调和季节项）与 DiD 双向固定效应（附平行趋势检验），全部 stats::glm 纯 base R；同一注入被双设计同时还原且零假设不误报；新增 eval_demo 演示与 eval_l8 编排阶段；--check 12 阶段全通、37 项端到端基线不变。"},
    { date: "2026-12-07", text: "v1.1.0：L7 时空聚集层 epiCluster 发布。Kulldorff 泊松时空扫描（连通 zone × 连续时间窗全候选向量化 + 条件多项蒙特卡洛，纯 base R）；注入聚集被完整还原且零假设不报警；新增 cluster_demo 演示与 cluster_l7 编排阶段；--check 11 阶段全通、37 项端到端基线不变。"},
    { date: "2026-12-04", text: "v1.0.0：八包统一 1.0.0 一次装齐；新增 pilot_sim 全层集成模拟试点（36 街道 × 24 月 × 2 病种），L1→L5 一条链路跑通，注入的空间聚集与不平等方向全部正确还原；报告站新增试点卡片；golden 37 项逐项不变，二次运行 10 cached / 0 ran。"},
    { date: "2026-12-04", text: "v0.8.0：L6 编排层 epiFlow 发布，pipeline.R 的编排语义（指纹缓存 / 增量重跑 / manifest / 报告站 / 冒烟钩子）全部收进包内，主仓入口重写为薄封装；二次运行 9 cached / 0 ran，golden 37 项与 HTML 关键断言逐项不变；新增 flow_demo 演示与 flow_l6 编排阶段；CI 补上 epiFlow 门禁。"},
    { date: "2026-12-01", text: "v0.7.0：L5 报告层 epiReport 发布，两处切片的手写 SVG/CSS/装配改用包原语，业务文案留在切片，golden 37 项与 HTML 关键断言逐项不变；新增 report_demo 演示与 report_l5 编排阶段；CI 补上 epiRobust/epiReport 门禁。" },
    { date: "2026-11-24", text: "通篇检查：产物日志/manifest 改为相对路径，去掉本机目录；清理调试残留与旧日志；入库文件复核无个人敏感信息（仅保留公开安装链接）。golden 37 项复验仍全过。" },
    { date: "2026-11-24", text: "v0.6.0 已打 tag 并发布 Release（含 epiRobust_0.1.0.tar.gz）；epiRobust 以独立 stage 接入 pipeline.R：7 阶段全跑通，golden 37 项仍全过，站点新增稳健性体检报告卡片。" },
    { date: "2026-11-24", text: "L3.5 稳健性层 epiRobust 0.1.0 建成：四项体检一键出报告。合成演示中 Moran's I 从 +0.9055 在 3× 聚合后翻转为 -0.0009，12 个显著热点经多重比较校正后仅剩 1 个，Conley SE 最大放大 2.04 倍。" },
    { date: "2026-11-23", text: "v0.5.0：L4 不平等层 epiIneq 发布，切片改用 ineq_counts()，CI 与率比与旧实现逐位一致，golden 37 项全过。" },
    { date: "2026-11-22", text: "v0.4.1：示例病种代码统一为 DEMO，epiCore 0.1.1 与 epiIngest 0.2.1 重发，旧 tarball 资产移除。" },
    { date: "2026-11-22", text: "v0.4.0：L3 空间层 epiSpace 发布，切片改用 space_moran()，Moran 的数值与 p 值不变，golden 37 项全过。" },
    { date: "2026-11-16", text: "v0.3.0：L2 预警层 epiAlert 发布，切片改用 alert_counts()，基线、上界与 56 条信号的级别与之前逐行一致。" },
    { date: "2026-11-13", text: "仓库整理：面板用例目录改为 case_panel，v1 周报原型移出仓库；链路与基线数值不变。" },
    { date: "2026-11-13", text: "v0.2.0：L1 接入层 epiIngest 发布，主仓链路改用它输出契约，数值与之前一致。" },
    { date: "2026-11-11", text: "v0.1.1：Release 附带源码 tarball，可用一行命令联网安装。" },
    { date: "2026-11-10", text: "v0.1：epiCore 首个版本，六层示例与编排入口跑通。" }
  ],
  note: "数据与结果均为合成示例；真实监测数据不入库、不上传。"
};
