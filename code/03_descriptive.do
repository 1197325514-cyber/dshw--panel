*==============================================================================
* Part 3: 描述性统计
* 文件名: code/03_descriptive.do
* 功能: 生成描述性统计表、相关系数矩阵和时序图（输出CSV+TXT+PNG格式）
*==============================================================================

clear all
set more off
cd "/Users/lin1001/Downloads/dshw--panel"

local clean "data/clean"
local output "output"

* 全局图形设置
graph set window fontface "Times New Roman"
set scheme s2mono

*==============================================================================
* 3.1 加载数据
*==============================================================================
use "`clean'/panel_data_final.dta", clear

* 安装必要包
// capture ssc install estout

*==============================================================================
* 3.2 分组描述性统计（全样本、国企、民企）
* 输出：CSV + TXT格式，包含N/Mean/SD/P10/P25/P50/P75/P90
*==============================================================================
* 全样本
estpost summarize lev npr size tang growth ndts, detail
estimates store desc_full

* 国有企业
estpost summarize lev npr size tang growth ndts if soe==1, detail
estimates store desc_soe

* 民营企业
estpost summarize lev npr size tang growth ndts if soe==0, detail
estimates store desc_private

* 输出CSV格式
esttab desc_full desc_soe desc_private using "`output'/tables/descriptive_all.csv", replace ///
    cells("count(fmt(0)) mean(fmt(4)) sd(fmt(4)) p10(fmt(4)) p25(fmt(4)) p50(fmt(4)) p75(fmt(4)) p90(fmt(4))") ///
    mtitle("全样本" "国有企业" "民营企业") ///
    label plain

* 输出TXT格式
esttab desc_full desc_soe desc_private using "`output'/tables/descriptive_all.txt", replace ///
    cells("count(fmt(0)) mean(fmt(4)) sd(fmt(4)) p10(fmt(4)) p25(fmt(4)) p50(fmt(4)) p75(fmt(4)) p90(fmt(4))") ///
    mtitle("全样本" "国有企业" "民营企业") ///
    title("主要变量描述性统计") ///
    label ///
    addnotes("注：所有连续变量已按年度进行双侧1%的Winsorize处理。")

display "✅ 描述性统计表格已保存到output/tables/descriptive_all.csv和.txt"

*==============================================================================
* 3.3 国企与民企变量均值差异t检验
*==============================================================================
capture file close f
file open f using "`output'/tables/ttest_soe.txt", write replace
file write f "国有企业 vs 民营企业 变量均值差异 t 检验结果" _n
file write f "========================================================" _n
file write f "变量            国企均值     民企均值       差异        t值       p值   显著性" _n
file write f "--------------------------------------------------------------------------------" _n

local varlist "lev npr size tang growth ndts"
local varlabel "Lev NPR Size Tang Growth NDTS"

local i = 1
foreach var of local varlist {
    local label : word `i' of `varlabel'
    qui ttest `var', by(soe)
    * mu_1 = soe==0 (民企), mu_2 = soe==1 (国企)
    local mean_private = r(mu_1)
    local mean_soe = r(mu_2)
    local diff = `mean_soe' - `mean_private'
    local t = r(t)
    local p = r(p)

    * 显著性标记
    local star = ""
    if `p' < 0.01 {
        local star = "***"
    }
    else if `p' < 0.05 {
        local star = "**"
    }
    else if `p' < 0.1 {
        local star = "*"
    }

    file write f %-10s "`label'" "  " %10.4f (`mean_soe') "  " %10.4f (`mean_private') "  " %10.4f (`diff') "  " %8.2f (`t') "  " %7.4f (`p') "  " "`star'" _n
    local i = `i' + 1
}
file write f "--------------------------------------------------------------------------------" _n
file write f "注：*** p<0.01, ** p<0.05, * p<0.1" _n
file close f

display "✅ t检验结果已保存到output/tables/ttest_soe.txt"

*==============================================================================
* 3.4 Pearson相关系数矩阵（标注显著性）
*==============================================================================
* 输出CSV格式
estpost correlate lev npr size tang growth ndts soe, matrix listwise
esttab using "`output'/tables/correlation_matrix.csv", replace ///
    unstack not noobs compress plain label

* 输出带显著性的TXT格式
esttab using "`output'/tables/correlation_matrix.txt", replace ///
    unstack not noobs compress ///
    title("Pearson相关系数矩阵") ///
    label ///
    addnotes("注：*** p<0.01, ** p<0.05, * p<0.1")

display "✅ 相关系数矩阵已保存到output/tables/correlation_matrix.csv和.txt"

*==============================================================================
* 3.5 Fig3: 主要变量相关系数热力图
*==============================================================================
capture which heatplot
if _rc != 0 {
    ssc install heatplot, replace
}

capture which colrspace
if _rc != 0 {
    ssc install colrspace, replace
}

quietly corr lev npr size tang growth ndts soe
matrix C = r(C)
matrix colnames C = Lev NPR Size Tang Growth NDTS SOE
matrix rownames C = Lev NPR Size Tang Growth NDTS SOE

heatplot C, ///
    values(format(%4.2f) size(medsmall) color(black)) ///
    cuts(-1(0.25)1) ///
    color(hcl diverging, intensity(.7)) ///
    legend(off) ///
    ytitle("") xtitle("") ///
    title("Fig3: Correlation Heatmap of Main Variables", size(medium))
graph export "`output'/figures/Fig3_corr_heatmap.png", replace width(1400) height(1100)
display "✅ Fig3 热力图已保存"

*==============================================================================
* 3.6 时序趋势图（学术风格，PNG格式）
*==============================================================================
* 保存主数据到tempfile，使用use/save替代preserve/restore避免状态冲突
tempfile main_data
save `main_data', replace

* 图1：杠杆率(Lev)年度均值趋势（分产权性质）
collapse (mean) lev_mean=lev, by(year soe)
reshape wide lev_mean, i(year) j(soe)

line lev_mean0 lev_mean1 year, ///
    title("图1：杠杆率(Lev)年度均值趋势（分产权性质）", size(medlarge)) ///
    xtitle("年份", size(medsmall)) ytitle("杠杆率(Lev)均值", size(medsmall)) ///
    legend(label(1 "民营企业") label(2 "国有企业") position(11) ring(0) size(medsmall)) ///
    ylabel(, labsize(medsmall)) xlabel(, labsize(medsmall)) ///
    lwidth(medium medium) lpattern(solid solid)
graph export "`output'/figures/Fig1_lev_trend.png", replace width(1600) height(1000)
display "✅ 杠杆率趋势图已保存"

* 图8：净利润率(NPR)年度均值趋势（分产权性质）
use `main_data', clear
collapse (mean) npr_mean=npr, by(year soe)
reshape wide npr_mean, i(year) j(soe)

line npr_mean0 npr_mean1 year, ///
    title("图8：净利润率(NPR)年度均值趋势（分产权性质）", size(medlarge)) ///
    xtitle("年份", size(medsmall)) ytitle("净利润率(NPR)均值", size(medsmall)) ///
    legend(label(1 "民营企业") label(2 "国有企业") position(11) ring(0) size(medsmall)) ///
    ylabel(, labsize(medsmall)) xlabel(, labsize(medsmall)) ///
    lwidth(medium medium) lpattern(solid solid)
graph export "`output'/figures/Fig8_npr_trend.png", replace width(1600) height(1000)
display "✅ 图8（NPR趋势图）已保存"

* 图9：杠杆率(Lev)分年度箱型分布图
use `main_data', clear
graph box lev, over(year, label(angle(45) labsize(medsmall))) ///
    title("图9：杠杆率(Lev)分年度箱型分布图", size(medlarge)) ///
    ytitle("杠杆率(Lev)", size(medsmall)) ///
    ylabel(, labsize(medsmall))
graph export "`output'/figures/Fig9_lev_boxplot.png", replace width(1600) height(1000)
display "✅ 图9（杠杆率箱型图）已保存"

*==============================================================================
* 完成提示
*==============================================================================
display "========================================"
display "✅ 描述性统计分析全部完成！"
display "所有结果保存路径："
display "  - 表格：`output'/tables/"
display "  - 图表：`output'/figures/"
display "========================================"
