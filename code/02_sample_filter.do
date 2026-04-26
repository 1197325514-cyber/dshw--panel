*==============================================================================
* Part 2: 样本筛选与异常值处理
* 文件名: code/02_sample_filter.do
* 功能: 根据要求筛选样本并进行Winsorize处理
*==============================================================================

clear all
set more off

* 切换到项目根目录
cd "/Users/lin1001/Downloads/dshw--panel"

local clean "data/clean"

* 全局图形设置（学术风格）
graph set window fontface "Times New Roman"
graph set eps fontface "Times New Roman"
set scheme s2mono

local clean "data/clean"
local output "output"
local root "`c(pwd)'"
local tabdir "`root'/output/tables"
local figdir "`root'/output/figures"
capture mkdir "`root'/output"
capture mkdir "`tabdir'"
capture mkdir "`figdir'"

*==============================================================================
* 2.1 加载主数据集
*==============================================================================
use "`clean'/panel_data_raw.dta", clear

*==============================================================================
* 2.2 样本筛选（严格按照任务要求顺序，记录每步的观测数和公司数）
*==============================================================================
* Helper程序：计算公司数
capture program drop count_firms
program define count_firms, rclass
    tempvar tag
    egen `tag' = tag(stkcd)
    count if `tag'
    return scalar n = r(N)
end

local step = 0
local obs_list = ""
local del_list = ""
local firm_list = ""

* 初始样本
local step = `step' + 1
local obs_list = "`obs_list' `=_N'"
count_firms
local firm_list = "`firm_list' `=r(n)'"
local del_list = "`del_list' -"
display "Step `step' 初始样本: " _N " obs, " r(n) " firms"

*--- 筛选1: 剔除金融、保险行业（证监会行业代码J开头） ---
local step = `step' + 1
local prev_obs = _N
drop if ind_sector == "J"
local del = `prev_obs' - _N
local obs_list = "`obs_list' `=_N'"
count_firms
local firm_list = "`firm_list' `=r(n)'"
local del_list = "`del_list' `del'"
display "Step `step' 剔除金融行业: 删除 `del' obs, 剩余 " _N " obs, " r(n) " firms"

*--- 筛选2: 剔除曾被ST/PT处理的公司（只要曾被ST过，全部年度都剔除） ---
local step = `step' + 1
local prev_obs = _N
drop if ever_st == 1
local del = `prev_obs' - _N
local obs_list = "`obs_list' `=_N'"
count_firms
local firm_list = "`firm_list' `=r(n)'"
local del_list = "`del_list' `del'"
display "Step `step' 剔除ST公司: 删除 `del' obs, 剩余 " _N " obs, " r(n) " firms"

*--- 筛选3: 剔除资不抵债样本（Lev > 1，Lev <0也剔除） ---
local step = `step' + 1
local prev_obs = _N
drop if lev > 1 | lev < 0
local del = `prev_obs' - _N
local obs_list = "`obs_list' `=_N'"
count_firms
local firm_list = "`firm_list' `=r(n)'"
local del_list = "`del_list' `del'"
display "Step `step' 剔除资不抵债: 删除 `del' obs, 剩余 " _N " obs, " r(n) " firms"

*--- 筛选4: 剔除关键变量缺失的观测 ---
local step = `step' + 1
local prev_obs = _N
drop if missing(lev, npr, size, tang, growth, ndts, soe, ind_code)
local del = `prev_obs' - _N
local obs_list = "`obs_list' `=_N'"
count_firms
local n_firms_final = r(n)
local firm_list = "`firm_list' `=r(n)'"
local del_list = "`del_list' `del'"
display "Step `step' 剔除缺失值: 删除 `del' obs, 剩余 " _N " obs, " r(n) " firms"

local n_final = _N
display "✅ 样本筛选完成! 最终样本: `n_final' 观测, `n_firms_final' 公司"

*==============================================================================
* 2.3 保存Winsorize前的变量用于对比
*==============================================================================
foreach var in lev npr tang growth ndts {
    gen `var'_before = `var'
}

*==============================================================================
* 2.4 按年度进行双侧1% Winsorize处理（任务要求）
*==============================================================================
* 安装winsor2如果不存在
capture which winsor2
if _rc != 0 {
    ssc install winsor2, replace
}

* 对指定变量按年度进行winsorize
foreach var in lev npr tang growth ndts {
    winsor2 `var', by(year) cuts(1 99) replace
}

*==============================================================================
* 2.5 绘制Winsorize前后对比箱型图（学术风格）
*==============================================================================
display "绘制Winsorize对比图..."

* 设置图形主题
set scheme s2color
graph set window fontface "Times New Roman"
graph set eps fontface "Times New Roman"

* 杠杆率对比
graph box lev_before lev, ///
    title("杠杆率 (Lev) Winsorize前后对比", size(medlarge)) ///
    ytitle("杠杆率 = 总负债/总资产", size(medsmall)) ///
    legend(order(1 "Winsorize前" 2 "Winsorize后") position(12) ring(0) size(small)) ///
    box(1, color(red%70)) box(2, color(blue%70)) ///
    ylabel(, labsize(small)) ///
    note("注：按年度进行双侧1%缩尾处理", size(vsmall) position(5)) ///
    name(g_w_lev, replace)
graph export "`figdir'/Fig10_winsorize_lev.png", ///
    name(g_w_lev) replace width(1600) height(1000)

* 净利润率对比
graph box npr_before npr, ///
    title("净利润率 (NPR) Winsorize前后对比", size(medlarge)) ///
    ytitle("净利润率 = 净利润/总资产", size(medsmall)) ///
    legend(order(1 "Winsorize前" 2 "Winsorize后") position(12) ring(0) size(small)) ///
    box(1, color(red%70)) box(2, color(blue%70)) ///
    ylabel(, labsize(small)) ///
    note("注：按年度进行双侧1%缩尾处理", size(vsmall) position(5)) ///
    name(g_w_npr, replace)
graph export "`figdir'/Fig11_winsorize_npr.png", ///
    name(g_w_npr) replace width(1600) height(1000)

* 资产增长率对比
graph box growth_before growth, ///
    title("资产增长率 (Growth) Winsorize前后对比", size(medlarge)) ///
    ytitle("资产增长率 = (本期总资产-上期总资产)/上期总资产", size(medsmall)) ///
    legend(order(1 "Winsorize前" 2 "Winsorize后") position(12) ring(0) size(small)) ///
    box(1, color(red%70)) box(2, color(blue%70)) ///
    ylabel(, labsize(small)) ///
    note("注：按年度进行双侧1%缩尾处理", size(vsmall) position(5)) ///
    name(g_w_growth, replace)
graph export "`figdir'/Fig12_winsorize_growth.png", ///
    name(g_w_growth) replace width(1600) height(1000)

* 合并三联图（任务主图 Fig2）
graph combine g_w_lev g_w_npr g_w_growth, cols(3) ///
    title("Fig2：Winsorize前后箱型图对比（Lev/NPR/Growth）", size(medlarge)) ///
    xsize(16) ysize(5) ///
    name(g_w_panel, replace)
graph export "`figdir'/Fig2_winsorize_compare.png", ///
    name(g_w_panel) replace width(2400) height(760)
display "✅ Fig2 已保存到 `figdir'/Fig2_winsorize_compare.png"

* 删除临时变量
drop *_before

*==============================================================================
* 2.6 保存最终清洗后的面板数据
*==============================================================================
save "`clean'/panel_data_final.dta", replace
display "✅ 最终数据已保存到 `clean'/panel_data_final.dta"

*==============================================================================
* 2.7 输出样本筛选流程表（TXT和Excel两种格式）
*==============================================================================

* 先输出TXT版本（直接写入，不依赖数据集）
local step_names `" "初始样本" "剔除金融保险行业" "剔除曾被ST/PT公司" "剔除资不抵债样本" "剔除关键变量缺失样本" "'

capture file close f
file open f using "`output'/tables/sample_filter.txt", write replace
file write f "========================================" _n
file write f "样本筛选流程表" _n
file write f "========================================" _n
file write f %-24s "步骤" %12s "删除观测数" %12s "剩余观测数" %12s "剩余公司数" _n
file write f "------------------------------------------------------------------------" _n
forvalues i = 1/`step' {
    local name: word `i' of `step_names'
    local del: word `i' of `del_list'
    local obs: word `i' of `obs_list'
    local firm: word `i' of `firm_list'
    file write f %-24s "`name'" %12s "`del'" %12s "`obs'" %12s "`firm'" _n
}
file write f "------------------------------------------------------------------------" _n
file write f "最终样本：`n_final' 条观测，`n_firms_final' 家公司" _n
file close f
display "✅ 样本筛选表已保存到 `output'/tables/sample_filter.txt"

* 然后构造数据集输出到Excel（先把"-"替换为缺失值）
clear
set obs `step'
gen step = _n
gen step_name = ""
gen del_obs = .
gen remain_obs = .
gen remain_firm = .

forvalues i = 1/`step' {
    local name: word `i' of `step_names'
    local del: word `i' of `del_list'
    local obs: word `i' of `obs_list'
    local firm: word `i' of `firm_list'
    replace step_name = "`name'" in `i'
    * 第1步del是"-"，跳过赋值（保持缺失）
    capture confirm number `del'
    if !_rc {
        replace del_obs = `del' in `i'
    }
    replace remain_obs = `obs' in `i'
    replace remain_firm = `firm' in `i'
}

* 输出到Excel
export excel using "`output'/tables/sample_filter.xlsx", firstrow(variables) replace
display "✅ 样本筛选表已保存到 `output'/tables/sample_filter.xlsx"

*==============================================================================
* 输出最终数据描述性统计
*==============================================================================
display "========================================"
display "最终数据描述性统计："
display "========================================"
use "`clean'/panel_data_final.dta", clear
summarize lev npr size tang growth ndts soe
estpost summarize lev npr size tang growth ndts soe
esttab using "`output'/tables/desc_stats_raw.csv", replace cells("mean(fmt(4)) sd(fmt(4)) min(fmt(4)) max(fmt(4)) count(fmt(0))") title("最终数据描述性统计") label plain
esttab using "`output'/tables/desc_stats_raw.txt", replace cells("mean(fmt(4)) sd(fmt(4)) min(fmt(4)) max(fmt(4)) count(fmt(0))") title("最终数据描述性统计") label

display "========================================"
display "✅ Part 2 样本筛选与异常值处理全部完成！"
display "========================================"
