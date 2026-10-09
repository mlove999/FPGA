# m0_player：大拇指EG4S20＋M0底板播放器

板卡参赛口径：用户于2026-10-09确认已向赛事方核实，**大拇指EG4S20核心板＋M0底板可以用于本赛题**。

当前工程作为 **初始版本 V1.0**，用户已确认基础功能上板成功。后续扩展从此基线开发。TF素材独立放在 [../tf_test_media/](../tf_test_media/README.md)，构建输出仍使用temp副本。

## 打开与使用

- TD6.2.1入口：[project/m0_player.al](project/m0_player.al)，器件EG4S20BG256，顶层模块 **top**。
- 本次确认成功的GUI镜像：[release/fixed/player/m0_player.bit](release/fixed/player/m0_player.bit)。
- 使用说明：[docs/USAGE.md](docs/USAGE.md)。
- 逐文件解释：[第09篇](../../explain/09_m0_player逐文件源码与模块连接详解.md)。

KEY0下一张，KEY1开关自动轮播，SW0复位。TF使用FAT32根目录，最多4张640×480、24-bit、正高度、BI_RGB BMP；HDMI与M0 PWM输出同源1kHz测试音。Flash、OSD、淡入淡出和频谱尚未完成。

## 目录

```text
rtl/top/          板级集成
rtl/control/      播放调度与帧边界提交
rtl/input/        矩阵扫描与去抖
rtl/storage/      SPI、SD、FAT32/BMP
rtl/framebuffer/  帧读写调度与SDRAM封装
rtl/video/        时序、像素流、HDMI PHY
rtl/audio/        PCM、PWM、ACR
rtl/common/       复位同步
ip/               厂家生成及加密代码
constraints/      M0引脚与时序约束
project/          唯一TD播放器工程入口
tb/               行为自检
scripts/          准备副本、检查、构建和仿真
assets/           测试图片
release/fixed/    本次GUI发布镜像和报告
docs/             操作、结构与验证说明
```

GUI工程不列`top_diag.v`；文件仍保留用于诊断。部分厂家`.ipc`/VHDL与实际Verilog参数不一致，使用现有Verilog，不重新生成IP。

## 构建

正式工程用于保存源码和发布镜像。需要重新构建时先准备temp副本：

```powershell
& 'E:/Desktop/FPGA/projects/hdmi_multimedia/scripts/run_build.ps1'
& 'E:/Desktop/FPGA/projects/hdmi_multimedia/scripts/run_sim.ps1'
```

脚本将副本放到`temp/m0_player_fixed_work`。GUI编译也打开该副本的`project/m0_player.al`，不要在projects执行Run All。GUI bit位于该副本`project/m0_player_Runs/phy_1/m0_player.bit`；脚本bit位于`build/player/m0_player.bit`。重新编译不会覆盖release中的已确认镜像。

## 验证与发布

初始发布镜像由用户确认成功，Setup WNS1.808ns、Hold WNS0.003ns；LUT12414/19600、REG7967/19600、BRAM18/64、DSP0。发布bit保持原样，release/fixed为现有目录名，不表示需要继续应用补丁。

完整验证范围见[初始版本验证说明](docs/VALIDATION.md)。外部IO完整时序、加密IP端到端仿真与HDMI音频专门实测仍有未验证项。
