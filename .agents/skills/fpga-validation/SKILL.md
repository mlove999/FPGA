---
name: fpga-validation
description: 审查或验证本项目的FPGA候选工程，覆盖RTL自检、CDC、约束、赛题功能和验证证据；适用于temp中的工程与故障定位。
---
# FPGA候选工程验证
从项目根目录读取 .agents/rules/project-layout.md、simulation-validation.md；涉及时钟和引脚另读clock-reset-cdc.md、timing-constraints.md。
先明确用户请求的模块/故障及可观察成功条件，读取实际.al及参考证据，核查工具是否可用。
检查显式依赖，包括.cwc、IP初始化文件；官方.al含非标准XML内容时不要盲目强制XML解析。
按风险做静态审查、自检仿真与报告核查，重点验证TF/BMP异常、缓冲边界、音视频节拍和按键恢复。
所有改动与生成物在temp；不要运行reference中的写盘脚本。
报告缺陷的具体条件和位置，分别注明仿真、综合、时序与上板是否已执行；缺失事实不能宣称通过。
构建流程读取$td-build的入口；只有已获相应授权时才执行硬件/介质写入或projects同步。
