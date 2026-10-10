# 立方体正式发布与迁移验证

日期2026-10-09；分支Switch。用户确认拖影优化版本效果并授权同步到projects/hdmi_multimedia（原codes目录）。正式发布和迁移验证已完成，本次未下载/烧Flash/写TF。

## 发布与适配

当前镜像：[release/cube/player/m0_player.bit](../release/cube/player/m0_player.bit)。SHA256：`9d0ad036ec2ec748500a7cd311bb2c2376f0f9bf00acf287f2d187470235ee42`，与用户确认的候选逐字节一致。原V1.0镜像release/fixed/player未覆盖，哈希仍为94f2cc7c…1428cb9。

同步范围：候选rtl、ip、constraints、project、tb及生产构建/仿真/查表脚本，正式使用/结构/验证说明及阅读导航。32个实际HDL输入与候选除include路径外内容一致，引脚/时序约束逐字节一致。旧frame_fifo_read由m0_cube_reader替代并归档，未复制候选project/log或旧.db/.prj/.Runs。完整旧正式工程备份在temp/m0_player_promotion/before_publish。

四个include已从候选绝对路径改为正式路径，准备副本时再次重定位；所有include均要求在当前工程内部。.al的Source_Files为相对路径、TOP_MODULE LABEL/MODULE均为top、header以外必需文件不得AutoExcluded。top_diag不列GUI。已核查35个TD引用、32个HDL输入。

正式脚本独立使用temp/m0_player_release_work，避免复用fixed_work旧状态。同内容不反复改写以减少打开工程时文件锁冲突；构建/仿真生成物全在temp。Python/TD/XSim入口可显式配置。BL4已集成完整回归并保存输入哈希；运动比较基线内置scripts/data，不依赖候选历史目录。

## 迁移后的实际结果

| 检查 | 结果 |
|---|---|
| 正式与副本静态依赖 | 通过；include不依赖候选目录、顶层正确、输入完整 |
| TD正式.al打开 | 通过；分析33个GUI Verilog/header文件，成功打开/关闭，见validation/promotion/formal_open.log |
| 命令行multi-run补查 | 未通过，不计成功；td_commands_prompt启动launch_runs生成不存在的td_commands_prompt_commands_prompt.exe，未生成gate.db，见下文 |
| 完整行为回归 | 22项通过；连续默认60帧两次切换共120完整动画帧、11数据流角度、10延迟压力、5peak、5BL4及基础/异常/加载恢复 |
| 正式入口构建 | 完成elaborate/综合/布局布线/bitgen，生成temp副本镜像 |
| 资源 | LUT7152/19600（36.49%）、REG4551/19600（23.22%）、BRAM9K28/64（43.75%）、DSP4/29、PLL2/4，余量门限通过 |
| 当前约束时序 | Setup WNS1.935ns、Hold WNS0.003ns，STNS/HTNS=0，Slow/Fast检查、STA覆盖99.74% |
| 输入一致性 | build/sim/peak/bl4哈希一致；正式→副本归一化合成输入一致；已确认发布bit不变 |
| 上板 | 用户确认候选效果，本次不额外下载；没有迁移后硬件新测量 |

正式重建镜像SHA256为`bbf231cf603e4a1930dc14a23fea33bbc962c1a644d24ba1cbdc42b01bdb4f73`，保留在temp/m0_player_release_work/build/player。路径及构建实例变化后bit哈希不同；本地验证通过，但未用此重建bit替换已确认发布镜像，不宣称两份bit逐字节相同。

证据：[promotion/verification.json](validation/promotion/verification.json)、[发布收据](validation/cube/promotion_receipt.json)、promotion下原始build/sim/peak/bl4日志和逐项日志。cube目录是原候选证据，内含生成时旧路径，不作为当前构建输入。旧V1.0验证另见VALIDATION_V1.0.md。

## 限制与复现

厂家加密SDRAM/HDMI全链路XSim仍未验证；App模型、实际FIFO、自有RTL回归不能代替物理接口。外部IO完整STA未闭合，局部时钟及厂家IP初始化/位宽警告仍保留，hold余量较小。GUI手工Run All未在本次复跑；实际.al已打开，布局布线使用同一.al的single_run脚本完成。

补查用td_commands_prompt.exe执行官方launch_runs/wait_run时，生成run.bat调用不存在的td_commands_prompt_commands_prompt.exe，同时settings里的器件参数为空；打印Run syn_1 success却未生成数据库，等待也未结束。Agent停止该辅助进程，将失败生成目录归档temp/m0_player_promotion/failed_gui_run，移除temp副本内这批无效GUI状态，不将其计为成功。此问题是本机命令行multi-run生成入口的失败，不能据此声称实际TD GUI也失败。正式run_build.ps1已使用经过验证的同.al single_run全流程，不依赖这个生成的run.bat；不要从命令行手工launch_runs或执行失败run.bat。GUI使用TD应用打开重新准备的temp工程；如遇此工具入口异常，使用正式run_build.ps1构建，勿修改安装目录或IP。

当前PHOTO最多4张、目录项顺序；默认轮播5秒、转场1.008秒，时长/direct为构建参数。音乐文件、菜单、字幕、FFT、32图排序与Flash不是本次已实现范围。

从工作区根目录执行scripts/run_build.ps1、run_sim.ps1、verify_release.py（前缀projects/hdmi_multimedia/）；GUI先prepare_workspace.py，再打开temp/m0_player_release_work/project/m0_player.al。当前可直接使用用户确认的cube发布镜像，使用详见USAGE.md。本地验证与使用说明可降低迁移失败风险，不承诺未经实测的设备环境永不失败。
