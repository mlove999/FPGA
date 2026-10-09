---
name: td-build
description: 为HX4S20/EG4S20BG256候选工程准备或执行TD6.2.1综合、实现及报告检查；不包含自动下载、Flash烧写或TF卡写入。
---
# TD候选工程构建
读取 .agents/rules/project-layout.md、timing-constraints.md、hardware-actions.md。
核查候选.al位于temp、所有输入依赖存在，顶层与目标器件正确；先在temp副本修复原作者绝对路径。
使用显式工具路径或ANLOGIC_TD_HOME，默认E:/Anlogic/TD6.2.1；读取doc/SWUG/SWUG105_TCL_Command_User_Guide.pdf核对不熟悉命令。
Windows入口bin/td_commands_prompt.exe，在其Tcl环境使用source执行审核过的脚本；不猜测td.exe的-batch等参数。
脚本可用open_project、launch_runs、wait_run，但run名、超时和成功条件必须来自候选工程及实际手册。
审阅脚本是否下载、写盘、调用其他程序或将输出写出temp；存在这些操作时先拆分或获取具体授权。
综合/实现完成后检查日志、约束警告、未约束路径、setup/hold与资源报告；退出码或bit文件单独不能证明通过。
报告版本、工程、命令、产物、时序及未验证项。不因生成镜像而自动下载或同步projects。
没有候选工程时只准备可审阅流程，不能声称已构建。
