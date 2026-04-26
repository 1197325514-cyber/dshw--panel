*==============================================================================
* Part 5: 高级模型 (M4-M6)
* 文件名: code/05_regression_M4_M6.do
* 功能: 估计M4(时变系数)、M5(Size调节效应)、M6(平衡面板门槛模型)
*==============================================================================

clear all
set more off
cd "/Users/lin1001/Downloads/dshw--panel"

local clean "data/clean"
local output "output"

* 全局图形设置
graph set window fontface "Times New Roman"
set scheme s2mono

* 安装必要包
// capture ssc install reghdfe
// capture ssc install estout

*==============================================================================
* 5.1 加载数据并设置面板
*==============================================================================
use "`clean'/panel_data_final.dta", clear
xtset stkcd year
display "面板数据：观测值=" _N "，年份范围=" r(tmin) "-" r(tmax)

*==============================================================================
* 5.2 M4: 时变系数模型 (NPR系数随年份变化)
* 方法：双向FE + 年度×NPR交互项，提取2010-2025各年的边际系数
*==============================================================================
display "========================================"
display "M4: 时变系数模型"
display "========================================"

reghdfe lev i.year#c.npr size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m4

tempfile coefs_file
postfile m4coef year beta se using `coefs_file', replace

levelsof year, local(years)
foreach t of local years {
    capture confirm matrix e(b)
    capture scalar btmp = _b[`t'.year#c.npr]
    if _rc == 0 {
        local beta = _b[`t'.year#c.npr]
        local se = _se[`t'.year#c.npr]
        post m4coef (`t') (`beta') (`se')
    }
}
postclose m4coef

use `coefs_file', clear
sort year
gen ci_low = beta - 1.96 * se
gen ci_high = beta + 1.96 * se
export delimited using "`output'/tables/m4_time_varying_coefs.csv", replace
save "`clean'/m4_coefs.dta", replace

twoway (rarea ci_low ci_high year, color(navy%18) lcolor(navy%0)) ///
       (connected beta year, mcolor(navy) lcolor(navy) msymbol(circle) msize(medium)), ///
       title("图5：NPR系数时变趋势（2010-2025）", size(medlarge)) ///
       xtitle("年份", size(medsmall)) ytitle("NPR 系数", size(medsmall)) ///
       yline(0, lpattern(dash) lcolor(red%70)) ///
       xlabel(2010(2)2025, labsize(medsmall)) ///
       legend(off)
graph export "`output'/figures/Fig5_time_varying_beta.png", replace width(1600) height(1000)
display "✅ M4时变系数图和系数表已保存"

*==============================================================================
* 5.3 M5: 函数系数模型 (Size作为调节变量)
* 要求：绘制边际效应 + 95%置信带，并标注P10/P25/P50/P75/P90
*==============================================================================
display "========================================"
display "M5: Size调节效应模型"
display "========================================"

use "`clean'/panel_data_final.dta", clear
xtset stkcd year

* 按作业要求采用“多项式调节 + margins”：
* β(Size)=β0+β1*Size+β2*Size^2
* 关键：使用factor-variable语法，确保margins正确识别 dydx(npr)
reghdfe lev c.npr c.size tang growth ndts ///
    c.npr#c.size c.npr#c.size#c.size, ///
    absorb(stkcd year) vce(cluster stkcd year)
estimates store m5

local b0 = _b[c.npr]
local b1 = _b[c.npr#c.size]
local b2 = _b[c.npr#c.size#c.size]
local turning = -`b1'/(2*`b2')

sum size, detail
local p10 = r(p10)
local p25 = r(p25)
local p50 = r(p50)
local p75 = r(p75)
local p90 = r(p90)

* 连续网格边际效应 + 95%置信带
margins, dydx(npr) at(size=(`p10'(0.05)`p90'))
marginsplot, ///
    recast(line) recastci(rarea) ///
    plotopts(lcolor(navy) lwidth(medthick)) ///
    ciopts(color(navy%18) lcolor(navy%0)) ///
    title("图6：NPR对Lev的边际效应随企业规模变化", size(medlarge)) ///
    xtitle("企业规模 Size = ln(总资产)", size(medsmall)) ///
    ytitle("NPR 边际效应", size(medsmall)) ///
    yline(0, lpattern(dash) lcolor(red%70)) ///
    xline(`p10', lpattern(shortdash) lcolor(gs8)) ///
    xline(`p25', lpattern(shortdash) lcolor(gs8)) ///
    xline(`p50', lpattern(shortdash) lcolor(gs8)) ///
    xline(`p75', lpattern(shortdash) lcolor(gs8)) ///
    xline(`p90', lpattern(shortdash) lcolor(gs8)) ///
    note("虚线分别为P10/P25/P50/P75/P90；拐点Size≈`: di %5.2f `turning''", size(vsmall))
graph export "`output'/figures/Fig6_beta_size.png", replace width(1600) height(1000)

esttab m5 using "`output'/tables/regression_M5.csv", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    title("M5 Size调节效应回归结果") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label plain

esttab m5 using "`output'/tables/regression_M5.txt", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    title("M5 Size调节效应回归结果") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label addnotes("注：模型控制公司和年度固定效应，标准误双向聚类。" "*** p<0.01, ** p<0.05, * p<0.1")
display "✅ M5回归结果与95%置信带图已保存"

*==============================================================================
* 5.4 M6: 门槛模型（按作业要求先构造平衡面板）
* 说明：为兼容环境，采用平衡面板 + 手动网格搜索 + FE估计。
* 同时执行2015-2025子样本稳健性检验。
*==============================================================================
display "========================================"
display "M6: 平衡面板门槛模型"
display "========================================"

use "`clean'/panel_data_final.dta", clear
keep if inrange(year, 2010, 2025)
bysort stkcd: egen nT = count(year)
keep if nT == 16
drop nT
xtset stkcd year

local n_bal_all = _N
tempvar tag_all
egen `tag_all' = tag(stkcd)
count if `tag_all'
local n_firm_bal_all = r(N)

* 5.4.1 全样本平衡面板门槛搜索
tempfile bal_all grid_all
save `bal_all', replace

sum size, detail
local p05 = r(p5)
local p95 = r(p95)
local n_grid = 60

postfile gridA gamma rss using `grid_all', replace
forvalues i = 1/`n_grid' {
    local gamma = `p05' + (`p95' - `p05') * (`i' - 1) / (`n_grid' - 1)

    use `bal_all', clear
    gen d = (size > `gamma')
    gen npr_low = npr * (1 - d)
    gen npr_high = npr * d

    capture noisily reghdfe lev npr_low npr_high size tang growth ndts, ///
        absorb(stkcd year) vce(cluster stkcd year) resid
    if _rc == 0 {
        predict double ehat, resid
        gen double e2 = ehat^2
        quietly summarize e2, meanonly
        local rss = r(sum)
        post gridA (`gamma') (`rss')
    }
}
postclose gridA

use `grid_all', clear
sort rss
local gamma_all = gamma[1]
local rss_min_all = rss[1]

* 最优门槛下最终估计
use `bal_all', clear
gen d = (size > `gamma_all')
gen npr_low = npr * (1 - d)
gen npr_high = npr * d
label variable npr_low "NPR × (Size ≤ γ)"
label variable npr_high "NPR × (Size > γ)"

reghdfe lev npr_low npr_high size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m6

test npr_low = npr_high
local p_wald_all = r(p)
local f_wald_all = r(F)
local b_low_all = _b[npr_low]
local b_high_all = _b[npr_high]
local diff_all = `b_high_all' - `b_low_all'

* 5.4.2 子样本稳健性：2015-2025（平衡）
use `bal_all', clear
keep if inrange(year, 2015, 2025)
bysort stkcd: egen nT_sub = count(year)
keep if nT_sub == 11
drop nT_sub
xtset stkcd year

local n_bal_sub = _N
tempvar tag_sub
egen `tag_sub' = tag(stkcd)
count if `tag_sub'
local n_firm_bal_sub = r(N)

tempfile bal_sub grid_sub
save `bal_sub', replace

sum size, detail
local p05s = r(p5)
local p95s = r(p95)
postfile gridS gamma rss using `grid_sub', replace
forvalues i = 1/`n_grid' {
    local gamma = `p05s' + (`p95s' - `p05s') * (`i' - 1) / (`n_grid' - 1)

    use `bal_sub', clear
    gen d = (size > `gamma')
    gen npr_low = npr * (1 - d)
    gen npr_high = npr * d

    capture noisily reghdfe lev npr_low npr_high size tang growth ndts, ///
        absorb(stkcd year) vce(cluster stkcd year) resid
    if _rc == 0 {
        predict double ehat, resid
        gen double e2 = ehat^2
        quietly summarize e2, meanonly
        local rss = r(sum)
        post gridS (`gamma') (`rss')
    }
}
postclose gridS

use `grid_sub', clear
sort rss
local gamma_sub = gamma[1]

use `bal_sub', clear
gen d = (size > `gamma_sub')
gen npr_low = npr * (1 - d)
gen npr_high = npr * d

reghdfe lev npr_low npr_high size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
test npr_low = npr_high
local p_wald_sub = r(p)
local b_low_sub = _b[npr_low]
local b_high_sub = _b[npr_high]
local diff_sub = `b_high_sub' - `b_low_sub'

* 5.4.3 输出门槛结果文档
capture file close f
file open f using "`output'/tables/m6_threshold_results.txt", write replace
file write f "面板门槛回归结果 (M6，平衡面板2010-2025)" _n
file write f "====================================" _n
file write f "平衡样本观测值 = " %10.0f (`n_bal_all') "，公司数 = " %8.0f (`n_firm_bal_all') _n
file write f "最优门槛值 γ = " %6.4f (`gamma_all') _n
file write f "低规模组(Size <= γ) NPR系数 = " %8.4f (`b_low_all') _n
file write f "高规模组(Size >  γ) NPR系数 = " %8.4f (`b_high_all') _n
file write f "差异(高-低) = " %8.4f (`diff_all') _n
file write f "Wald检验 F = " %8.4f (`f_wald_all') ", p = " %8.4f (`p_wald_all') _n
file write f "" _n
file write f "与M5拐点比较：" _n
file write f "M5估计的拐点 Size* = " %6.4f (`turning') _n
file write f "M6估计的门槛 gamma = " %6.4f (`gamma_all') _n
file close f

capture file close fs
file open fs using "`output'/tables/m6_threshold_subsample_2015_2025.txt", write replace
file write fs "M6子样本稳健性（平衡面板2015-2025）" _n
file write fs "====================================" _n
file write fs "平衡样本观测值 = " %10.0f (`n_bal_sub') "，公司数 = " %8.0f (`n_firm_bal_sub') _n
file write fs "最优门槛值 γ = " %6.4f (`gamma_sub') _n
file write fs "低规模组(Size <= γ) NPR系数 = " %8.4f (`b_low_sub') _n
file write fs "高规模组(Size >  γ) NPR系数 = " %8.4f (`b_high_sub') _n
file write fs "差异(高-低) = " %8.4f (`diff_sub') _n
file write fs "Wald检验 p值 = " %8.4f (`p_wald_sub') _n
file close fs

* 5.4.4 绘制Fig7：门槛搜索LR统计量曲线（以RSS构造相对统计量）
use `grid_all', clear
sort gamma
gen lr_stat = (rss - `rss_min_all') / `rss_min_all'
line lr_stat gamma, ///
    title("图7：门槛搜索相对LR统计量", size(medlarge)) ///
    xtitle("门槛值 gamma (Size)", size(medsmall)) ///
    ytitle("相对LR统计量", size(medsmall)) ///
    xline(`gamma_all', lpattern(dash) lcolor(blue) lwidth(medium)) ///
    note("注：虚线为最优门槛值gamma=`: di %6.4f `gamma_all''", size(vsmall) position(5))
graph export "`output'/figures/Fig7_threshold_rss.png", replace width(1600) height(1000)

*==============================================================================
* 5.5 M4-M6回归结果汇总
*==============================================================================
use "`clean'/panel_data_final.dta", clear
xtset stkcd year
reghdfe lev npr size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m1

esttab m1 m4 m5 m6 using "`output'/tables/regression_M4_M6_summary.csv", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    mtitles("M1 基准" "M4 时变" "M5 调节" "M6 门槛") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label plain

esttab m1 m4 m5 m6 using "`output'/tables/regression_M4_M6_summary.txt", replace ///
    b(4) se(4) star(* 0.1 ** 0.05 *** 0.01) ///
    title("M4-M6高级模型回归结果汇总") ///
    mtitles("M1 基准" "M4 时变" "M5 调节" "M6 门槛") ///
    scalars("r2_within 组内R2" "N 观测值") ///
    label addnotes("注：所有模型均控制公司和年度固定效应，标准误双向聚类。" "*** p<0.01, ** p<0.05, * p<0.1")

display "========================================"
display "✅ M4-M6全部完成（含平衡面板门槛与子样本稳健性）"
display "========================================"
