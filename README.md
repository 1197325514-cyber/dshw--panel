# 上市公司资本结构影响因素分析

> 作业要求：[`ex_P03_Panel-capital_strucuture.md`](./ex_P03_Panel-capital_strucuture.md)

## GitHub 仓库

https://github.com/1197325514-cyber/dshw--panel

## Quarto Book 链接

https://1197325514-cyber.github.io/dshw--panel/

## 个人信息

- 姓名：林川胜
- 邮箱：Lincs0710@outlook.com

## 数据来源

- 数据库：CSMAR
- 下载时间：2026-04-24
- 样本区间：2010-2025（年度）
- 最终样本：3,724 家公司，28,265 个公司-年观测

## 样本筛选流程（任务 1.3）

| 筛选步骤 | 剔除观测数 | 剩余观测数 | 剩余公司数 |
|---|---:|---:|---:|
| 初始样本（2010-2025） | — | 62,629 | 5,825 |
| 剔除金融、保险行业（证监会代码 J） | 1,163 | 61,466 | 5,722 |
| 剔除曾被 ST/PT 处理公司 | 12,367 | 49,099 | 4,864 |
| 剔除资不抵债样本（Lev > 1 或 Lev < 0） | 29 | 49,070 | 4,863 |
| 剔除关键变量缺失观测 | 20,805 | 28,265 | 3,724 |
| 最终样本 | — | 28,265 | 3,724 |

异常值处理：`Lev`、`NPR`、`Tang`、`Growth`、`NDTS` 均按年度执行双侧 1% Winsorize。

## 工具与环境

- Stata 19.5（主建模）
- Quarto 1.9.36（报告渲染与 Pages）
- 主要 Stata 扩展包：`reghdfe`、`winsor2`、`estout`、`regife`、`heatplot`

## 任务完成度总览（对照 exP03）

| 模块 | 要求 | 完成情况 | 结果文件 |
|---|---|---|---|
| 数据处理 | 样本筛选 + Winsorize + 流程表 | 已完成 | `output/tables/sample_filter.*` |
| 描述统计 | 全样本/SOE/非SOE 分组 + t 检验 | 已完成 | `descriptive_all.*`, `ttest_soe.txt` |
| 相关系数 | Pearson 矩阵 + 热力图 | 已完成 | `correlation_matrix.*`, `Fig3` |
| M1 | TWFE + 双向聚类 | 已完成 | `regression_M1_M3.*` |
| M1' | IFE + m2_growth | 已完成 | `regression_M1_IFE.*` |
| M2 | SOE/非SOE 分组回归 + 系数差异检验 | 已完成 | `m2_slope_diff_test.txt` |
| M3 | 交互项 + 调节效应图 | 已完成 | `Fig4` |
| M4 | 时变系数 + 95%CI 图 | 已完成 | `m4_time_varying_coefs.csv`, `Fig5` |
| M5 | 函数系数（含置信带与分位点标记） | 已完成 | `regression_M5.*`, `Fig6` |
| M6 | 平衡面板门槛流程 + 2015-2025 子样本 | 已完成 | `m6_threshold_results.txt`, `m6_threshold_subsample_2015_2025.txt`, `Fig7` |
| Quarto 报告 | Chapter 1-5 | 已完成 | `qmd/`, `docs/` |

## 主要发现（3-5 条）

1. M1 显示 `NPR -> Lev` 系数显著为负（-0.5442***），支持优序融资理论。
2. 产权异质性显著：国企组系数更负（-0.8154***）且与民企组差异显著（F=7.2158, p=0.0169）。
3. M4 时变系数在 2010-2025 呈 U 形：2018 年附近负向效应最弱，之后再增强。
4. M5-M6 显示规模异质性与非线性：M5 拐点 `Size*=21.9397`，M6 门槛 `γ=21.6447`，两者位置接近。
5. IFE（M1'）下 `NPR` 仍显著为负，说明核心结论对不可观测时变冲击稳健。

## 四个核心讨论问题（任务 4.3）

1. 理论检验：综合 M1-M3，A 股样本整体更支持优序融资理论（`NPR` 显著负），且该关系在国企样本更强。
2. 时序稳定性：M4 显示 2014-2018 阶段负向关系减弱，2019 后再增强，与去杠杆与后续宏观环境变化相吻合。
3. 信息不对称机制：M5/M6 不完全支持“小企业更符合优序融资”；在本样本中规模效应呈非线性且时期相关，门槛大致在 `Size≈21.64-22.85` 区间。
4. IFE vs TWFE：M1' 的 `NPR` 绝对值较 M1 收缩，但符号和显著性不变，说明 M1 结论稳健，且部分效应受时变异质冲击影响。

## 图形清单（`output/figures/`）

### 任务书要求的核心 7 图

- `Fig1_lev_trend.png`：Lev 时序均值（分 SOE/非SOE）
- `Fig2_winsorize_compare.png`：Winsorize 前后箱线图对比
- `Fig3_corr_heatmap.png`：主要变量相关系数热力图
- `Fig4_interaction_margins.png`：SOE 调节效应边际图（M3）
- `Fig5_time_varying_beta.png`：时变系数图（M4）
- `Fig6_beta_size.png`：函数系数图（M5）
- `Fig7_threshold_rss.png`：门槛检验统计量图（M6）

### 扩展图（用于完整报告展示）

- `Fig8_npr_trend.png`
- `Fig9_lev_boxplot.png`
- `Fig10_winsorize_lev.png`
- `Fig11_winsorize_npr.png`
- `Fig12_winsorize_growth.png`
- `Fig13_winsorize_boxplot.png`
- `Fig14_beta_density.png`

## 主要输出文件

### 表格与结果（`output/tables/`）

- `sample_filter.txt`, `sample_filter.xlsx`
- `descriptive_all.csv`, `descriptive_all.txt`
- `ttest_soe.txt`
- `correlation_matrix.csv`, `correlation_matrix.txt`
- `regression_M1_M3.csv`, `regression_M1_M3.txt`
- `regression_M1_IFE.csv`, `regression_M1_IFE.txt`
- `regression_M1_indyear.csv`, `regression_M1_indyear.txt`
- `m2_slope_diff_test.txt`
- `regression_M5.csv`, `regression_M5.txt`
- `m4_time_varying_coefs.csv`
- `m6_threshold_results.txt`
- `m6_threshold_subsample_2015_2025.txt`
- `regression_M4_M6_summary.csv`, `regression_M4_M6_summary.txt`

### 报告文件

- Quarto 源文件：`index.qmd` + `qmd/*.qmd`
- Pages 输出：`docs/`

## 一键复现

```stata
cd "/Users/lin1001/Downloads/dshw--panel"
do "code/00_run_all.do"
```

渲染报告：

```bash
cd /Users/lin1001/Downloads/dshw--panel
quarto render
```

## 提交与仓库规范（对照任务书）

- 仓库名称：`dshw--panel`（Public）
- 不上传原始数据：`data/raw/`
- 可保留清洗数据与结果：`data/clean/`, `output/`
- README 头部已提供 GitHub 与 Quarto Book 链接

推荐 `.gitignore` 关键规则：

```gitignore
data/raw/
data/clean/*.dta
*.log
.ipynb_checkpoints/
.DS_Store
__pycache__/
```

## 说明

- `docs/` 用于 GitHub Pages 部署，应提交到仓库。
- CSMAR 2025 年报可能持续更新，后续可滚动复估关键模型。
