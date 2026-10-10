# 安路 FPGA 竞赛项目指导
更新日期：2026-10-09。本文是唯一项目指导文件；开始任务先阅读本文，再按需读取 .agents/rules/。

## 目标与赛题
- 比赛：全国大学生嵌入式芯片与系统设计竞赛2026 FPGA创新设计赛道（安路赛道）。
- 已选赛题1：基于安路EG4S20的HDMI多媒体播放系统。
- 基础链路：SPI读TF卡 → BMP解析 → SDRAM帧缓存 → HDMI视频输出。
- 解析PPT要求640×480、24-bit非压缩BMP，支持按键切换与自动轮播。
- 基础音频要求：48kHz HDMI测试音及音视频同步。
- 最终固化，上电即可运行；基础与扩展整合在同一最终镜像。
- 算法、控制和数据处理由FPGA实现；外设不得带额外处理器替代核心功能。
- 扩展口径有差异：指南列为可选加分；2026-09-05解析PPT要求至少1项。
- 规划覆盖至少1项扩展，最终以比赛最新官方通知核实；已确认字幕、卡片转场、WAV播放与真实FFT频谱扩展，详见explain/11_HDMI多媒体播放器最终功能清单.md。
- 官方证据与差异见 reference/INDEX.md 和 .agents/rules/competition-requirements.md。

## 开发板与工具链
- 用户最新确认开发板为大拇指EG4S20核心板＋M0底板，当前工程器件EG4S20BG256、输入晶振50MHz；实物PCB版本尚未记录。
- 解析PPT强调HX4S20C / EG4S20BG256；HX4S20是赛题资料中的平台，不是当前用户实物板卡。用户于2026-10-09确认已向赛事方核实，大拇指EG4S20核心板＋M0底板允许用于当前赛题；后续以此已确认口径开展开发。
- 工具链：Tang Dynasty 6.2.1，默认安装位置 E:/Anlogic/TD6.2.1。
- 脚本优先支持显式工具路径或环境变量ANLOGIC_TD_HOME，不改动安装目录。
- Windows Tcl入口：bin/td_commands_prompt.exe；在其环境中source审核过的脚本。
- Tcl命令依据安装目录doc/SWUG/SWUG105_TCL_Command_User_Guide.pdf核实，不猜测批处理参数。
- 当前引脚、IO标准与供电以大拇指EG4S20核心板手册、M0底板原理图及板卡和引脚说明交叉核对，入口reference/README.md。
- HX4S20及其他底板的约束仅供对照，不直接用于当前硬件；同为EG4S20BG256不代表底板接线相同。
- 仿真器及器件仿真库需先核实可用，不虚构已安装工具或已通过结果。

## 目录职责
- projects/：经用户批准的正式工程与配套素材；当前包含hdmi_multimedia初始基础播放器和独立tf_test_media测试包。当前工程为初始版本V1.0；构建输出仍进入temp/。
- temp/：候选代码、迁移工程、testbench、构建输出、日志及验证报告。
- reference/：原始参考资料与来源映射；不直接改造归档例程。
- explain/：面向你阅读的原理、模块/代码和流程讲解；阅读目录为explain/README.md。
- .agents/：统一保存主题规则、策略说明、技能及手动工作流；配置文件按下文说明使用。
- .agents/skills/<技能名>/SKILL.md：可发现的技能定义；同级.md文件仅作导航。
- AGENTS.md：唯一项目指导文件兼Codex可发现入口，详细规范按需读取相关规则。
- 候选工程建议使用rtl、tb、constraints、ip、scripts、build、reports子目录。
- 官方工程树形可保留，前提是依赖、输出位置及顶层均清晰。
- 所有新工程开发、构建与仿真在temp内进行；构建生成物不得写入reference或外部源。

## 代码流转与操作边界
- temp → projects 必须取得用户对具体文件和范围的明确批准，不因测试通过自动同步。
- 申请同步时列出变更文件、验证结果、已知问题和预计覆盖内容。
- 只同步批准范围；下一批改动重新判断是否获得授权。
- 下载到开发板需单独确认目标板和镜像，不把构建许可视为下载许可。
- Flash烧写需确认器件、地址、覆盖范围及恢复方案。
- TF卡写入或清理需确认盘符、容量、内容和影响；不得自动执行sync_to_sd.py。
- 未获得上述操作许可时，可准备镜像、命令及说明，停止于实际写入之前。
- 具体规则见 .agents/rules/project-layout.md 和 .agents/rules/hardware-actions.md。

## 参考资料导航
- reference/00_赛题与规则/：赛题指南、解析PPT和官方资料指引。
- reference/01_开发板与板卡手册/：B大拇指核心板及M0底板手册为当前依据；A HX4S20手册保留作背景。
- reference/02_芯片与数据手册/：EG4S20、存储及音频扩展备选资料。
- reference/03_原理图/：B M0综合底板原理图为当前接线依据；A HX4S20原理图仅用于平台对照。
- reference/04_示例工程与实验/：官方播放例程及相关基础实验。
- reference/05_开发工具与软件/：工具使用、仿真及驱动说明。
- reference/06_学习资料/：Verilog、工程流程及教学资料。
- 优先阅读 reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex4_tf/。
- 音频参考为同级lab_ex5_i2s/；部分说明沿用纯视频文案，以HDL、配置和赛题证据核查。
- 官方.al可能含原作者绝对路径；先复制到temp并修正，再尝试构建。
- reference/INDEX.md记录逐文件取舍；reference/MANIFEST.csv提供来源、去向及SHA256。
- 外部源A：E:/Desktop/HX4S20_Contest_202606；源B：E:/Desktop/EG4S20。
- 两个外部源一律只读；仅复制，不修改、删除或移动。
- 软件、驱动安装包、视频及压缩包只保留外部索引；未解包内容不视为已审阅。
- 资料指引将相关例程误标为赛题二，不能据此改变赛题归属。

## 主题规范与工作流
- 目录及流转：.agents/rules/project-layout.md。
- 讲解资料：.agents/rules/explanations.md；长期阅读的说明写入explain/并更新目录。
- HDL编码：.agents/rules/hdl-style.md；命名：.agents/rules/naming.md。
- 时钟、复位及CDC：.agents/rules/clock-reset-cdc.md。
- 引脚和时序：.agents/rules/timing-constraints.md。
- 仿真与验收：.agents/rules/simulation-validation.md。
- 赛题证据：.agents/rules/competition-requirements.md。
- 硬件与介质：.agents/rules/hardware-actions.md。
- HDL审查读取 .agents/agents/code-reviewer.md；时序审查读取 .agents/agents/timing-reviewer.md。
- .agents/commands/提供检查、仿真、构建、审查和故障修复的手动流程。
- 项目技能：$fpga-validation 和 $td-build；内容见 .agents/skills/对应目录/SKILL.md。
- agents和commands文档不会自动注册子代理或斜杠命令，也不自动授权委派。

## 验证与沟通
- 默认中文，保留必要英文术语；先理解目标，信息不足时先核查可查事实再提问。
- 发现问题先定位原因，再提出修复；记录可重现输入、命令、工具版本和输出。
- 验证分别记录：静态检查、行为仿真、综合、实现/时序、上板实测。
- 检查时序约束警告、未约束路径、setup/hold、资源和CDC，不以生成bit文件代替验收。
- 例程依赖完整和复制SHA256一致仅证明归档质量，不能证明功能、时序或上板通过。
- 未运行的检查明确标为未验证；没有正式工程时不声称完成编译或比赛功能。
- .agents/settings.json是项目策略说明；config.toml为配置参考，rules/*.rules可显式校验。
- Codex不自动从.agents/config.toml加载原生项目配置；指导依靠本文与技能，不能覆盖托管权限。

## 当前状态与下一阶段
- 当前正式工程为用户确认的立方体向左旋转发布版（2026-10-09）：projects/hdmi_multimedia，TD入口project/m0_player.al，顶层top，器件EG4S20BG256。
- 当前镜像release/cube/player/m0_player.bit，SHA256以9d0ad036开头，与用户确认的Switch候选逐字节一致；原release/fixed/player中的V1.0镜像保持不变。
- 当前支持PHOTO优先、最多4张BMP、切图、默认轮播、立方体转场和HDMI/PWM测试音。四拍读取/FIFO保护及运动速度优化已同步；WAV、菜单、字幕、FFT及Flash固化尚未完成。
- 开发者先读explain/13_开发者快速上手与工作区指南.md，最终扩展需求以第11篇V1.1清单为准；V1.1是需求版本，不是已实现工程版本。
- 当前正式脚本构建副本temp/m0_player_release_work；旧temp/m0_player_fixed_work仅作历史，新功能使用独立temp候选。最新迁移验证见projects/hdmi_multimedia/docs/VALIDATION.md，按明确批准范围发布到projects。
- 保留实现报告和行为验证日志。外部IO完整时序、HDMI音频具体实测设备条件及Flash方案仍待核实。
