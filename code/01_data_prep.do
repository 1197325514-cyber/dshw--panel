*==============================================================================
* Part 1: 数据读取与变量构造
* 文件名: code/01_data_prep.do
* 功能: 读取CSMAR原始数据，构造分析所需变量
*==============================================================================

clear all
set more off

* 切换到项目根目录
cd "/Users/lin1001/Downloads/dshw--panel"

local raw "data/raw"
local clean "data/clean"
capture mkdir "`clean'"

*==============================================================================
* Helper: 处理stkcd变量(数值型或字符串型)
*==============================================================================
capture program drop fix_stkcd
program define fix_stkcd
    capture confirm string variable stkcd
    if !_rc {
        destring stkcd, replace
    }
end

capture program drop fix_symbol
program define fix_symbol
    rename symbol stkcd
    capture confirm string variable stkcd
    if !_rc {
        destring stkcd, replace
    }
end

*==============================================================================
* 1.1 读取资产负债表 (FS_Combas)
* 字段: A001000000=资产总计, A002000000=负债合计, A001212000=固定资产净额
*==============================================================================
import delimited "`raw'/balance_sheet.csv", clear encoding("utf8")
* 确保关键数值变量为数值型
destring a001000000 a002000000 a001212000, replace force
gen accper_date = date(accper, "YMD")
format accper_date %td
gen year = year(accper_date)
gen month = month(accper_date)
keep if typrep == "A" & month == 12
rename a001000000 total_assets
rename a002000000 total_liab
rename a001212000 fix_assets
fix_stkcd
keep stkcd year total_assets total_liab fix_assets
tempfile bas
save `bas'
display "Balance sheet: " _N " obs"

*==============================================================================
* 1.2 读取利润表 (FS_Comins) - B002000000=净利润
*==============================================================================
import delimited "`raw'/income_stmt.csv", clear encoding("utf8")
gen accper_date = date(accper, "YMD")
gen year = year(accper_date)
gen month = month(accper_date)
keep if typrep == "A" & month == 12
rename b002000000 net_profit
fix_stkcd
keep stkcd year net_profit
tempfile ins
save `ins'

*==============================================================================
* 1.3 读取现金流量表间接法 (FS_Comscfi)
* 字段: D000103000=折旧, D000104000=无形资产摊销, D000105000=长期待摊费用摊销
*==============================================================================
import delimited "`raw'/cashflow.csv", clear encoding("utf8")
gen accper_date = date(accper, "YMD")
gen year = year(accper_date)
gen month = month(accper_date)
keep if typrep == "A" & month == 12
rename d000103000 depre_fix
rename d000104000 amor_intang
rename d000105000 amor_longterm
fix_stkcd
egen depr_amor = rowtotal(depre_fix amor_intang amor_longterm), missing
keep stkcd year depr_amor
tempfile cfi
save `cfi'

*==============================================================================
* 1.4 读取股权性质 (EN_EquityNatureAll)
* EquityNatureID: "1"=国企, "2"=民营, "3"=外资, "4"=其他
* 注：原始数据中存在复合分类（如"1,2"、"2,3"），按控制权主导地位识别：
*   - 含"1"     → 国企(soe=1)   [国资具有强控制权，优先识别]
*   - 含"2"且不含"1" → 民营(soe=0)
*   - 仅"3"/"4"/空 → 缺失，剔除
* 此修改回收原本被错误剔除的 1,279 行复合分类记录
*==============================================================================
import delimited "`raw'/ownership.csv", clear encoding("utf8")
gen enddate_parsed = date(enddate, "YMD")
gen year = year(enddate_parsed)
fix_symbol
* 复合分类匹配：使用 strpos() 识别字符串中的"1"或"2"
gen soe = .
replace soe = 1 if strpos(equitynatureid, "1") > 0
replace soe = 0 if strpos(equitynatureid, "2") > 0 & strpos(equitynatureid, "1") == 0
drop if soe == .
keep stkcd year soe
tempfile own
save `own'

*==============================================================================
* 1.5 读取行业分类 (STK_INDUSTRYCLASS) - 使用P0207(证监会2012版)
* 制造业(C)使用2位代码，其他使用1位；2位制造业样本<30的合并至"其他制造业"
*==============================================================================
import delimited "`raw'/industry.csv", clear encoding("utf8")
keep if industryclassificationid == "P0207"
fix_symbol
* 解析日期
gen impldate_parsed = date(implementdate, "YMD")
gen year_obs = year(impldate_parsed)
* 构造行业代码
gen ind_sector = substr(industrycode, 1, 1)
gen ind_2digit = substr(industrycode, 1, 2)
gen ind_code = ind_sector
replace ind_code = ind_2digit if ind_sector == "C"
* 统计各2位制造业样本量（避免用preserve/restore防止出错）
bysort ind_code: gen n = _n if ind_sector == "C"
bysort ind_code: replace n = n[_N] if ind_sector == "C"
* 将样本量<30的2位制造业合并为"CZ"(其他制造业)
replace ind_code = "CZ" if ind_sector == "C" & (n < 30 | n == .)
drop n
* 保留每个公司的最新行业分类
bysort stkcd: egen latest_year = max(year_obs)
keep if year_obs == latest_year
bysort stkcd: keep if _n == 1
keep stkcd ind_sector ind_code industrycode
tempfile ind
save `ind'

*==============================================================================
* 1.6 读取ST/PT标记 (TRD_Dalyr) - Trdsta: 2=ST,3=*ST,16=PT
* 数据存储在/第三次作业数据/日个股回报率/下按年份分文件夹
*==============================================================================
display "Processing ST/PT daily data..."
local st_path "/Users/lin1001/Downloads/dshw--panel/第三次作业数据/日个股回报率"
tempfile st_all
save `st_all', emptyok replace

* 遍历所有年份文件夹
local folders "2010-2014 2015-2019 2020-2024 2025"
foreach folder in `folders' {
    * 遍历文件夹下所有TRD_Dalyr*.csv文件
    local files: dir "`st_path'/`folder'" files "TRD_Dalyr*.csv"
    foreach file in `files' {
        display "Loading `st_path'/`folder'/`file'..."
        import delimited "`st_path'/`folder'/`file'", clear encoding("utf8")
        keep stkcd trddt trdsta
        gen trddt_date = date(trddt, "YMD")
        gen year = year(trddt_date)
        keep if year >= 2010 & year <= 2025
        fix_stkcd
        append using `st_all'
        save `st_all', replace
    }
}

* 构造ST标记
use `st_all', clear
gen st_pt = 0
replace st_pt = 1 if inlist(trdsta, 2, 3, 5, 6, 14, 15, 16)
* 年度层面：是否当年被ST
collapse (max) st_pt, by(stkcd year)
tempfile stpt
save `stpt'

* 构造"是否曾被ST"标记：只要公司任何年度被ST过，所有年度都标记为1
bysort stkcd: egen ever_st = max(st_pt)
collapse (max) ever_st, by(stkcd)
tempfile ever_st
save `ever_st'
display "ST data processed: " _N " firms"

*==============================================================================
* 1.7 读取M2增长率 (CME_Mfinamkt1) - Ezm0109=M2同比增长率
*==============================================================================
import delimited "`raw'/m2.csv", clear encoding("utf8")
gen year = real(substr(staper, 1, 4))
gen month = real(substr(staper, 6, 2))
keep if month == 12
* 转换为小数格式
rename ezm0109 m2_growth
replace m2_growth = m2_growth / 100
keep year m2_growth
tempfile m2
save `m2'
display "M2 data loaded: " _N " years"

*==============================================================================
* 1.8 合并所有数据
*==============================================================================
use `bas', clear
merge 1:1 stkcd year using `ins'
drop if _merge == 2
drop _merge
merge 1:1 stkcd year using `cfi'
drop if _merge == 2
drop _merge
merge m:1 stkcd year using `own'
drop if _merge == 2
drop _merge
sort stkcd year
by stkcd: carryforward soe, gen(soe_filled)
replace soe = soe_filled if soe == .
drop soe_filled
merge m:1 stkcd using `ind'
drop if _merge == 2
drop _merge
merge 1:1 stkcd year using `stpt'
drop if _merge == 2
drop _merge
replace st_pt = 0 if st_pt == .

* 合并"曾被ST"标记
merge m:1 stkcd using `ever_st'
drop if _merge == 2
drop _merge
replace ever_st = 0 if ever_st == .

merge m:1 year using `m2'
drop if _merge == 2
drop _merge

*==============================================================================
* 1.9 构造分析变量
*==============================================================================
gen lev = total_liab / total_assets
gen npr = net_profit / total_assets
gen size = ln(total_assets)
gen tang = fix_assets / total_assets
gen ndts = depr_amor / total_assets

* 滞后变量计算Growth
xtset stkcd year
gen l_total_assets = L.total_assets
gen growth = (total_assets - l_total_assets) / l_total_assets

*==============================================================================
* 1.10 保存主数据集
*==============================================================================
label variable lev "杠杆率=总负债/总资产"
label variable npr "净利润率=净利润/总资产"
label variable size "企业规模=ln(总资产)"
label variable tang "有形资产比率=固定资产/总资产"
label variable growth "资产增长率"
label variable ndts "非债务税盾=折旧摊销/总资产"
label variable soe "国企虚拟变量(1=国企, 0=民企)"
label variable st_pt "当年是否被ST/PT(1=是)"
label variable ever_st "是否曾被ST/PT(1=是, 只要任何年度被ST过即标记)"
label variable m2_growth "M2同比增长率"
label variable ind_code "行业分类代码"
label variable ind_sector "行业大类"

*==============================================================================
* 数据验证：检查异常值
*==============================================================================
display "========================================"
display "Data validation before saving:"
display "========================================"

* 检查杠杆率是否在合理范围
count if lev < 0 | lev > 1
display "Obs with Lev <0 or Lev >1: " r(N)

* 检查净利润率极端值
count if npr < -1 | npr > 1
display "Obs with NPR < -1 or NPR >1: " r(N)

* 检查资产增长率极端值
count if growth < -0.9 | growth > 10
display "Obs with Growth < -0.9 or Growth >10: " r(N)

* 检查行业分布
tab ind_sector, missing

* 检查产权性质分布
tab soe, missing

* 检查ST分布
tab ever_st, missing

save "`clean'/panel_data_raw.dta", replace

* 计算公司数和时间区间
tempvar tag
egen `tag' = tag(stkcd)
count if `tag'
local n_firms = r(N)

sum year
local min_year = r(min)
local max_year = r(max)

display "========================================"
display "✅ Part 1 数据读取与构造完成！"
display "========================================"
display "总观测数: " _N
display "公司数: " `n_firms'
display "时间区间: `min_year' - `max_year'"
display "========================================"
summarize lev npr size tang growth ndts soe ever_st
