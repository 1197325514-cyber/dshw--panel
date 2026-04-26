*==============================================================================
* Part 6: 结果汇总图表
* 文件名: code/06_tables_figures.do
* 功能: 生成所有要求的结果图表和汇总表格
*==============================================================================

clear all
set more off

* 切换到项目根目录（避免MCP环境下相对路径失效）
cd "/Users/lin1001/Downloads/dshw--panel"

local root "`c(pwd)'"
local clean "`root'/data/clean"
local output "`root'/output"

*==============================================================================
* 6.1 Winsorize前后箱线图对比（Fig13，必产出）
* 说明：从 panel_data_raw.dta 与 panel_data_final.dta 合并构造
*==============================================================================
capture confirm file "`clean'/panel_data_raw.dta"
if _rc != 0 {
    display as error "未找到 `clean'/panel_data_raw.dta，请先运行 01 数据处理脚本。"
    exit 601
}
capture confirm file "`clean'/panel_data_final.dta"
if _rc != 0 {
    display as error "未找到 `clean'/panel_data_final.dta，请先运行 02 样本筛选脚本。"
    exit 601
}

tempfile t_raw
use "`clean'/panel_data_raw.dta", clear
keep stkcd year lev
rename lev lev_before
save `t_raw', replace

use "`clean'/panel_data_final.dta", clear
keep stkcd year lev
merge 1:1 stkcd year using `t_raw', nogen keep(match)

capture confirm variable lev_before
if _rc != 0 {
    display as error "合并后未得到 lev_before，无法绘制 Fig13。"
    exit 198
}

graph box lev_before lev, ///
    title("Fig13：Lev Winsorize前后对比（匹配样本）") ///
    ytitle("杠杆率(Lev)") ///
    legend(label(1 "Winsorize前") label(2 "Winsorize后")) ///
    scheme(s1color)
graph export "`output'/figures/Fig13_winsorize_boxplot.png", replace width(1200)

*==============================================================================
* 6.2 汇总所有回归结果
*==============================================================================
use "`clean'/panel_data_final.dta", clear
xtset stkcd year

* 重新估计所有模型用于汇总表
reghdfe lev npr size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m1

quietly regife lev npr size tang growth ndts m2_growth, ife(stkcd year, 1) vce(cluster stkcd)
estimates store m1p

quietly reghdfe lev npr size tang growth ndts if soe==1, absorb(stkcd year) vce(cluster stkcd year)
estimates store m2_soe

quietly reghdfe lev npr size tang growth ndts if soe==0, absorb(stkcd year) vce(cluster stkcd year)
estimates store m2_private

gen npr_soe = npr * soe
quietly reghdfe lev npr npr_soe size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m3

gen npr_size = npr * size
gen npr_size2 = npr * size^2
quietly reghdfe lev npr npr_size npr_size2 size tang growth ndts, absorb(stkcd year) vce(cluster stkcd year)
estimates store m5

esttab m1 m1p m2_soe m2_private m3 m5 using "output/tables/Table7_all_models.tex", replace ///
    b(3) se(3) star(* 0.1 ** 0.05 *** 0.01) ///
    title("完整回归结果汇总 (M1-M5)") ///
    mtitles("M1 TWFE" "M1' IFE" "M2a SOE" "M2b Non-SOE" "M3 交互项" "M5 函数系数") ///
    scalars("r2 R-sq") drop(_cons) ///
    varlabels(npr "NPR" npr_soe "NPRxSOE" npr_size "NPRxSize" npr_size2 "NPRxSize^2" size "Size" tang "Tang" growth "Growth" ndts "NDTS" m2_growth "M2增长率")

*==============================================================================
* 6.3 核密度图 (beta_t 分布)
*==============================================================================
preserve
capture confirm file "`clean'/m4_coefs.dta"
if !_rc {
    use "`clean'/m4_coefs.dta", clear
}
else {
    capture confirm file "`output'/tables/m4_time_varying_coefs.csv"
    if !_rc {
        import delimited "`output'/tables/m4_time_varying_coefs.csv", clear
    }
    else {
        restore
        display as error "未找到 M4 系数文件：`clean'/m4_coefs.dta 或 `output'/tables/m4_time_varying_coefs.csv"
        display as error "请先完整运行 code/05_regression_M4_M6.do，再执行本文件。"
        exit 601
    }
}

capture confirm variable year
if _rc != 0 {
    restore
    display as error "M4 系数文件缺少变量 year，无法绘制 Fig14。"
    exit 198
}
capture confirm variable beta
if _rc != 0 {
    restore
    display as error "M4 系数文件缺少变量 beta，无法绘制 Fig14。"
    exit 198
}

count if year >= 2015
local n_after = r(N)
count if year < 2015
local n_before = r(N)
if `n_after' < 2 | `n_before' < 2 {
    restore
    display as error "样本不足以绘制 Fig14 核密度图（year>=2015 或 year<2015 的组别观测<2）。"
    exit 2001
}

twoway (kdensity beta if year >= 2015, lcolor(navy) lpattern(solid)) ///
       (kdensity beta if year < 2015, lcolor(cranberry) lpattern(dash)), ///
       title("NPR系数核密度: 2015前 vs 2015后") ///
       xtitle("NPR 系数") ytitle("密度") ///
       legend(label(1 "2015年后") label(2 "2015年前")) ///
       scheme(s1color)
graph export "`output'/figures/Fig14_beta_density.png", replace width(1200)
display "✅ Fig14 已保存：`output'/figures/Fig14_beta_density.png"
restore

display "Part 6 completed! All figures and tables saved."
