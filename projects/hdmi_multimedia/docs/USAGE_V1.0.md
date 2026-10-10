# m0_player使用说明

正式目录只保留完整播放器工程。用户已报告上板测试全部成功；发布bit保持原样，后续新构建不会覆盖它。

适用大拇指EG4S20核心板＋M0底板，硬件资料见[当前板卡资料导航](../../../reference/README.md)。

## 打开工程

启动TD6.2.1，File → Open Project，打开：

```text
E:\Desktop\FPGA\projects\hdmi_multimedia\project\m0_player.al
```

器件EG4S20BG256，顶层top。顶层源码为rtl/top/m0_top.v；引脚和时钟约束在constraints。

正式GUI工程用于查看；需重新编译时先用scripts/prepare_workspace.py准备temp/m0_player_fixed_work副本，再打开副本project/m0_player.al执行Run All。直接下载发布bit不需要重新编译。

## 下载文件

只使用这份发布镜像：

```text
E:\Desktop\FPGA\projects\hdmi_multimedia\release\fixed\player\m0_player.bit
```

连接核心板USB-JTAG口和电脑，底板HDMI连接显示器。TD双击Download，识别下载器和FPGA，选择临时SRAM配置模式，添加上述bit，核对路径，点击Run。此次不选择Program Flash。

SW0向下复位，向上运行；下载后向下约0.5秒再向上。掉电后SRAM配置丢失，需要重新下载，Flash固化尚未进行。

## TF与图片

Windows右键TF盘→属性，确认FAT32。本版支持首个MBR FAT32分区或无分区FAT32，不支持exFAT、GPT、子目录。

将assets/test_bmps中的TEST01.BMP～TEST04.BMP复制到TF根目录，安全弹出后插入M0底板卡槽，复位重新读卡。最多读取4张BMP，按目录项顺序播放，不保证按文件名排序。

自己的图片必须640×480、24-bit RGB、BI_RGB非压缩、正高度；不能只更改JPG/PNG后缀。

## 使用功能

- 启动加载第一张有效图片，显示后输出1kHz测试音。
- 核心板矩阵KEY0：下一张，最后一张后回第一张。
- 核心板矩阵KEY1：开启/关闭自动轮播，默认关闭。
- 自动轮播为显示完成后等待5秒，再加载下一张；加载时间另计。
- SW0：重新初始化、扫描卡并加载首图。换卡后需要复位。

你的显示器不支持HDMI音频，底板3.5mm音频输出连接有源音箱AUX输入并为音箱供电；也可使用底板功放扬声器接头的适配扬声器。HDMI和模拟测试音同时输出，无需切换镜像。当前没有TF音乐播放、音量键、OSD或频谱功能。

## 重新构建和仿真

```powershell
& 'E:/Desktop/FPGA/projects/hdmi_multimedia/scripts/run_build.ps1'
& 'E:/Desktop/FPGA/projects/hdmi_multimedia/scripts/run_sim.ps1'
```

脚本在temp/m0_player_fixed_work准备副本。新bit在该目录build/player，日志在reports；release/fixed/player中的已测试bit不会被覆盖。工具路径和验证范围见工程README。

## 排查

下载器未识别：检查数据线、核心板USB-JTAG口、供电和驱动，避免误接UART或底板DAP口。

无图：检查SW0、显示器HDMI输入源、TF的FAT32/MBR、根目录BMP和所选bit路径。先用随工程四张测试图，记录等待时长与LED变化。

无声：检查有源音箱电源、AUX输入和音量；当前显示器HDMI无声不代表播放器音频错误。

KEY0/KEY1无效：确认是核心板矩阵按键；按下后松开并等待加载完成。不要连续同时按多个键。

LED逻辑bit7视频锁定、bit6显示有效、bit5轮播、bit4SD就绪；低4位正常0等待、1扫描、2加载、3等待提交、4显示。错误1读超时、2扇区长度、3分区/启动扇区、4BPB、5目录上限、6簇链、7BMP、8写入应答、9截断、10无图、11整帧超时。正常与错误部分编码共用，需结合屏幕现象判断；LED电平极性按板卡电路核实。

验证证据见[validation/VALIDATION.md](validation/VALIDATION.md)。top_diag.v仅保留为诊断源码，不列入正常GUI工程。
