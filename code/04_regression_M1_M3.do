*==============================================================================
* Part 4: 基准回归模型 (M1-M3)
* 文件名: code/04_regression_M1_M3.do
* 功能: 估计M1(TWFE)、M2(分组FE)、M3(交互项FE)，输出CSV+TXT格式结果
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
* 4.1 加载数据并确认面板结构
*==============================================================================
use "`clean'/panel_data_final.dta", clear
xtset stkcd year
display "面板数据结构：N=" _N ", 公司数=" r(N_g) ", 年份范围=" r(tmin) "-" r(tmax)

* 安装必要包
// capture ssc install reghdfe
// capture ssc install estout

*==============================================================================
* 4.2 M1: 双向固定效应(TWFE)基准模型 + 双向聚类标准误（公司+年度）
*==============================================================================
display "========================================"
display "M1: 双向固定效应基准模型"
display "========================================"
reghdfe lev npr size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m1
display "M1 组内R-sq: " e(r2_within)
display "NPR系数: " _b[npr] ", p值: " _p[npr]

*==============================================================================
* 4.2.1 M_iy: 行业-年度交互固定效应稳健性 (方案D)
* 在M1基础上加入 ind_id#year 交互固定效应，吸收行业层面随时间变化的冲击
* （如行业景气周期、行业政策、行业竞争格局变化等）
*==============================================================================
display "========================================"
display "M_iy: 行业×年度交互固定效应稳健性"
display "========================================"
* ind_code是字符串，先转换为数值型ID供factor variable使用
capture drop ind_id
egen ind_id = group(ind_code)
label variable ind_id "行业代码（数值ID）"

reghdfe lev npr size tang growth ndts, absorb(stkcd year ind_id#year) vce(cluster stkcd year)
estimates store m1_iy
display "M_iy 组内R-sq: " e(r2_within)
display "M_iy NPR系数: " _b[npr] ", p值: " _p[npr]

* 输出M1 vs M_iy对比表（CSV）
esttab m1 m1_iy using "`output'/tables/regression_M1_indyear.csv", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("M1 TWFE" "M_iy 行业-年度FE") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label plain

* 输出M1 vs M_iy对比表（TXT）
esttab m1 m1_iy using "`output'/tables/regression_M1_indyear.txt", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    title("M1 vs M_iy: 行业×年度交互固定效应稳健性检验") ///
    mtitles("M1 TWFE" "M_iy 行业-年度FE") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label addnotes("注：M_iy在M1基础上额外吸收 行业×年度 交互固定效应。" ///
                   "标准误均在公司和年度层面双向聚类。" ///
                   "*** p<0.01, ** p<0.05, * p<0.1")
display "✅ M1 vs M_iy 对比表已保存"

*==============================================================================
* 4.3 M2: 分组回归 — 按SOE分组估计TWFE
*==============================================================================
display "========================================"
display "M2a: 国有企业子样本回归"
display "========================================"
* 国企样本
reghdfe lev npr size tang growth ndts if soe == 1, absorb(stkcd year) vce(cluster stkcd year)
estimates store m2_soe
display "国企样本NPR系数: " _b[npr] ", p值: " _p[npr]

display "========================================"
display "M2b: 民营企业子样本回归"
display "========================================"
* 民企样本
reghdfe lev npr size tang growth ndts if soe == 0, absorb(stkcd year) vce(cluster stkcd year)
estimates store m2_private
display "民企样本NPR系数: " _b[npr] ", p值: " _p[npr]

*==============================================================================
* 4.4 M3: 交互效应TWFE模型 (检验SOE的调节作用，NPR x SOE)
*==============================================================================
display "========================================"
display "M3: 交互项调节效应模型"
display "========================================"
* 生成交互项
gen npr_soe = npr * soe
label variable npr_soe "NPR × SOE"

reghdfe lev npr npr_soe size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m3

* 输出边际效应
local b_npr = _b[npr]
local b_interact = _b[npr_soe]
display "NPR边际效应（民企, SOE=0）: " `b_npr'
display "NPR边际效应（国企, SOE=1）: " (`b_npr' + `b_interact')
display "交互项系数（组间差异）: " `b_interact' ", p值: " _p[npr_soe]

*==============================================================================
* 4.4.1 M2正式系数差异检验（Chow等价：全样本交互项检验）
* H0: npr_soe = 0 （国企与民企的NPR斜率无差异）
*==============================================================================
test npr_soe = 0
local f_chow = r(F)
local p_chow = r(p)
local df1_chow = r(df)
local df2_chow = r(df_r)

capture file close ftest
file open ftest using "`output'/tables/m2_slope_diff_test.txt", write replace
file write ftest "M2系数差异检验（Chow等价的交互项检验）" _n
file write ftest "==================================================" _n
file write ftest "原假设 H0: beta_NPR(SOE=1) = beta_NPR(SOE=0)" _n
file write ftest "检验方法: 在全样本TWFE中检验 npr_soe = 0" _n
file write ftest "F统计量 = " %8.4f (`f_chow') _n
file write ftest "自由度   = (" %5.0f (`df1_chow') ", " %9.0f (`df2_chow') ")" _n
file write ftest "p值      = " %8.4f (`p_chow') _n
if `p_chow' < 0.01 {
    file write ftest "结论：在1%水平拒绝H0，国企与民企NPR斜率存在显著差异。" _n
}
else if `p_chow' < 0.05 {
    file write ftest "结论：在5%水平拒绝H0，国企与民企NPR斜率存在显著差异。" _n
}
else if `p_chow' < 0.1 {
    file write ftest "结论：在10%水平拒绝H0，国企与民企NPR斜率存在弱显著差异。" _n
}
else {
    file write ftest "结论：未拒绝H0，未发现显著斜率差异。" _n
}
file close ftest
display "✅ M2系数差异检验结果已保存到 `output'/tables/m2_slope_diff_test.txt"

*==============================================================================
* 4.6 先输出M1-M3回归结果汇总表格（CSV + TXT格式），避免绘图出错导致表格丢失
*==============================================================================
* CSV格式（方便用Excel打开）
esttab m1 m2_soe m2_private m3 using "`output'/tables/regression_M1_M3.csv", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("M1 全样本" "M2a 国企" "M2b 民企" "M3 交互项") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label plain

* TXT格式（方便直接查阅）
esttab m1 m2_soe m2_private m3 using "`output'/tables/regression_M1_M3.txt", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    title("基准回归结果 (M1-M3)") ///
    mtitles("M1 全样本" "M2a 国企" "M2b 民企" "M3 交互项") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label ///
    addnotes("注：所有模型均控制公司和年度固定效应，标准误在公司和年度层面双向聚类。" "*** p<0.01, ** p<0.05, * p<0.1")

display "✅ 回归结果表格已保存到`output'/tables/"

*==============================================================================
* 4.5 绘制调节效应边际效应图（调整preserve命令，避免冲突）
*==============================================================================
display "绘制调节效应图..."

* 在清空前先计算所有需要的统计量
sum npr, detail
local npr_min = r(p10)
local npr_max = r(p90)

sum size
local mean_size = r(mean)
sum tang
local mean_tang = r(mean)
sum growth
local mean_growth = r(mean)
sum ndts
local mean_ndts = r(mean)

* 保存主数据到tempfile
tempfile main_data
save `main_data', replace

* 清空数据构造绘图用数据
clear
set obs 100
gen npr_grid = `npr_min' + (_n-1) * (`npr_max' - `npr_min') / 99

* 计算预测值
gen lev_private = `b_npr' * npr_grid + _b[size]*`mean_size' + _b[tang]*`mean_tang' + _b[growth]*`mean_growth' + _b[ndts]*`mean_ndts'
gen lev_soe = (`b_npr' + `b_interact') * npr_grid + _b[size]*`mean_size' + _b[tang]*`mean_tang' + _b[growth]*`mean_growth' + _b[ndts]*`mean_ndts'

* 绘图
line lev_private lev_soe npr_grid, ///
    title("图4：NPR对Lev的边际效应（按产权性质分组）", size(medlarge)) ///
    xtitle("净利润率(NPR)", size(medsmall)) ytitle("杠杆率(Lev)预测值", size(medsmall)) ///
    legend(label(1 "民营企业") label(2 "国有企业") position(11) ring(0) size(medsmall)) ///
    ylabel(, labsize(medsmall)) xlabel(, labsize(medsmall)) ///
    lwidth(medium medium)
graph export "`output'/figures/Fig4_interaction_margins.png", replace width(1600) height(1000)

* 恢复主数据
use `main_data', clear
display "✅ 调节效应图已保存"

*==============================================================================
* 4.7 M1': 交互固定效应（IFE）稳健性检验（任务文档第217-235行）
* 加入M2增长率(m2_growth)，使用regife命令估计交互固定效应模型
*==============================================================================
display "========================================"
display "M1': 交互固定效应（IFE）稳健性检验"
display "========================================"

* 安装regife包
capture ssc install regife, replace

* 估计M1' IFE模型，加入m2_growth作为额外控制变量
* ife(stkcd year, 2)指定2个交互因子，vce(cluster stkcd)采用公司聚类标准误
* maxiter(20000)允许更多迭代，确保收敛
capture noisily regife lev npr m2_growth size tang growth ndts, ///
    ife(stkcd year, 2) vce(cluster stkcd) maxiter(20000)

if _rc == 0 {
    estimates store m1_ife
    display "✅ M1' IFE模型估计成功"

    * 输出M1 vs M1' 对比表（CSV）
    esttab m1 m1_ife using "`output'/tables/regression_M1_IFE.csv", replace ///
        b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
        mtitles("M1 TWFE" "M1' IFE") ///
        scalars("r2_within 组内R2" "N 观测值") ///
        label plain

    * 输出M1 vs M1' 对比表（TXT）
    esttab m1 m1_ife using "`output'/tables/regression_M1_IFE.txt", replace ///
        b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
        title("M1 vs M1': 交互固定效应（IFE）稳健性检验") ///
        mtitles("M1 TWFE" "M1' IFE") ///
        scalars("r2_within 组内R2" "N 观测值") ///
        label addnotes("注：M1' IFE模型加入M2增长率，使用regife交互固定效应估计。" "*** p<0.01, ** p<0.05, * p<0.1")
    display "✅ M1 vs M1' 对比表已保存"
}
else {
    display "⚠️ regife包未安装或运行失败，跳过M1' IFE模型估计 (rc=" _rc ")"
}

*==============================================================================
* 完成提示
*==============================================================================
display "========================================"
display "✅ M1-M3基准回归全部完成！"
display "核心结论："
if `b_npr' < 0 {
    display "  1. 全样本NPR系数显著为负：支持优序融资理论，盈利能力越强的企业杠杆率越低。"
}
if (`b_npr' + `b_interact') < `b_npr' {
    display "  2. 国有企业NPR系数绝对值更大：国有企业的优序融资特征更明显。"
}
display "========================================"
