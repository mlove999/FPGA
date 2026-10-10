# m0_player：大拇指EG4S20＋M0底板播放器

当前为用户确认的立方体向左旋转发布版（2026-10-09），已从 `Switch` 候选同步正式工程。器件EG4S20BG256、50MHz输入，板卡为大拇指EG4S20核心板＋M0底板。当前不是完整V1.1赛题功能集，WAV、字幕、FFT、菜单与Flash仍待实现。

## 使用入口

- TD工程：[project/m0_player.al](project/m0_player.al)，顶层 **top**；用于查看源码。
- 当前已确认镜像：[release/cube/player/m0_player.bit](release/cube/player/m0_player.bit)。SHA256：`9d0ad036ec2ec748500a7cd311bb2c2376f0f9bf00acf287f2d187470235ee42`。
- [使用说明](docs/USAGE.md)、[正式迁移验证](docs/VALIDATION.md)、[候选原始验证](docs/validation/cube/verification.json)。
- 原V1.0基础镜像仍在 [release/fixed/player/](release/fixed/player/)，不是本次立方体版本。

KEY0下一张、KEY1轮播开关、SW0复位。默认轮播开启、停留5秒；切换为向左90°立方体旋转和双面淡化，默认60帧约1.008秒。屏幕棱边前15%加速、中70%匀速、后15%减速，最大13像素/帧。PHOTO目录优先，最多4张640×480、24-bit、正高度、BI_RGB BMP。HDMI/PWM输出1kHz测试音；当前没有WAV背景音乐。

## 构建与验证

在工作区根目录运行：

```powershell
python projects/hdmi_multimedia/scripts/prepare_workspace.py
python projects/hdmi_multimedia/scripts/check_layout.py
& projects/hdmi_multimedia/scripts/run_build.ps1
& projects/hdmi_multimedia/scripts/run_sim.ps1
python projects/hdmi_multimedia/scripts/verify_release.py
```

正式脚本准备独立 `temp/m0_player_release_work`，不再复用旧的fixed_work副本。只复制正式源码、IP、约束、工程和验证脚本，重定位include及.al路径；同内容文件不重复写入，构建与仿真输出全部进入temp。`verify_release.py`从正式入口运行也会核查temp副本。Python需numpy/Pillow；默认使用PATH中的python，可用 `-Python` 指定解释器；TD可用 `-TdHome` 或ANLOGIC_TD_HOME，默认E:/Anlogic/TD6.2.1；XSim可用 `-SimBin`，默认E:/vivado2023.2/Vivado/2023.2/bin。

GUI重新编译先执行prepare_workspace.py，然后在TD打开 **temp/m0_player_release_work/project/m0_player.al** 并执行Run All。脚本bit在build/player，GUI bit在project/m0_player_Runs/phy_1，两者都是temp副本里的输出；重新构建不会自动覆盖release。构建输出不能写入projects。

本次正式.al打开及脚本完整构建已验证；手工GUI Run All未复跑。用td_commands_prompt手工launch_runs时发现本机生成错误的启动器路径，补查不计通过；优先使用上述run_build.ps1完成重新构建，失败证据和原因见docs/VALIDATION.md。

实际合成清单为scripts/source_manifest.json（32个HDL输入）；GUI为35个引用，top_diag.v不列入GUI，必须以top作为顶层。headers为AutoExcluded正常，任何必要模块被排除都会被check_layout拒绝。厂家FIFO/PLL的.ipc/VHDL保留归档，当前实际使用Verilog；不要重新生成IP，以免覆盖4096深度及已验证参数。

## 目录与版本

rtl按top/control/input/storage/framebuffer/video/audio/common分层；ip为厂家代码，constraints为目标板约束，project为TD入口，tb和scripts为回归与构建；assets/test_bmps保留基础测试图。docs/validation/cube保留候选原始证据，docs/validation/promotion记录正式迁移后的新证据；候选日志中的temp/m0_cube_switch路径属于生成时历史。

源码与确认镜像的来源见docs/validation/cube/promotion_receipt.json。原正式工程完整备份在temp/m0_player_promotion/before_publish；原基础发布镜像保留不动。正式迁移验证状态以docs/VALIDATION.md为准，不将候选通过代替重新构建证据。

板卡参赛口径：用户已于2026-10-09确认赛事方允许该板。外部IO完整时序及加密IP全链路仿真限制仍存在；本次不下载、不烧Flash、不写TF。
