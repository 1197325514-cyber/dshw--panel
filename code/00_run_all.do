*==============================================================================
* Master Runner: 一键运行全部 do 文件
* 文件名: code/00_run_all.do
*==============================================================================

clear all
set more off

cd "/Users/lin1001/Downloads/dshw--panel"

display "========================================"
display "开始一键运行全部流程（01 -> 06）"
display "========================================"

local dofiles ///
    "code/01_data_prep.do" ///
    "code/02_sample_filter.do" ///
    "code/03_descriptive.do" ///
    "code/04_regression_M1_M3.do" ///
    "code/05_regression_M4_M6.do" ///
    "code/06_tables_figures.do"

foreach f of local dofiles {
    display "----------------------------------------"
    display "运行: `f'"
    capture noisily do "`f'"
    local rc = _rc
    if _rc != 0 {
        display as error "❌ 失败: `f' (rc=`rc')"
        display as error "流程已终止，请先修复该步骤后重试。"
        exit `rc'
    }
    display "✅ 完成: `f'"
}

display "========================================"
display "✅ 全部 do 文件运行完成"
display "输出目录：output/tables 与 output/figures"
display "如需更新网页，请执行：quarto render"
display "========================================"
