# 立方体发布版使用说明

适用大拇指EG4S20核心板＋M0底板，EG4S20BG256，50MHz。用户确认本次候选效果后已同步正式工程；本次Agent未执行下载。旧版操作另见USAGE_V1.0.md。

## 镜像与工程

当前镜像：`E:/Desktop/FPGA/projects/hdmi_multimedia/release/cube/player/m0_player.bit`。

SHA256：`9d0ad036ec2ec748500a7cd311bb2c2376f0f9bf00acf287f2d187470235ee42`。它与用户确认的候选逐字节相同；无需为了使用再次编译。release/fixed中的bit是保留的V1.0。

用户自行通过核心板USB-JTAG临时下载SRAM；请核对目标板和上述镜像，下载后SW0复位。SRAM掉电丢失，Flash尚未固化。

正式TD入口为 `projects/hdmi_multimedia/project/m0_player.al`，顶层top、源码rtl/top/m0_top.v。重新编译须先运行scripts/prepare_workspace.py，再打开 `temp/m0_player_release_work/project/m0_player.al`。不要打开旧fixed_work或m0_card_switch工程，也不要将top_diag设置为播放器顶层。脚本编译见README。

本次已验证的重编译入口为正式scripts/run_build.ps1，完成同一.al的综合与布局布线。TD命令行手工launch_runs有启动器生成异常，不用它替代该脚本；实际GUI Run All本轮未复跑，详见VALIDATION.md。

## TF与照片

FAT32，支持首个MBR FAT32分区或无分区FAT32。根目录PHOTO文件夹优先；缺少PHOTO时兼容根目录BMP；PHOTO存在但为空时不会回退根目录。用户已准备好的PHOTO文件可直接使用，不需要改写TF。

当前最多4张、目录项顺序；尚不按文件名排序。BMP必须640×480、24-bit、正高度、BI_RGB非压缩。换卡或改素材后复位重新扫描；不支持exFAT/GPT、任意子目录递归或JPEG/PNG。

## 操作与效果

- KEY0下一张；加载/动画忙时忽略新请求，不排队。
- KEY1开关自动轮播，默认开启；每次转场完成后停留5秒再加载下一张。
- SW0重新初始化、扫描卡并加载首图，清除错误锁存。
- 首图直接显示；后续A正面和B右侧相邻面整体向左旋转90°。A淡出、B淡入，默认1.008秒；中点各87.5%亮度，结束B原色正面。
- 测试音为1kHz、48kHz采样，HDMI和M0模拟PWM支路；当前没有TF WAV音乐、音量菜单、字幕或FFT。

SDRAM仍为双帧、4096像素FIFO；源读取按四字对齐/补齐。动画采用屏幕棱边运动曲线，棱边最大13像素/帧，避免旧中段18像素/帧的运动峰值。照片保留完整分辨率，梯形外填黑为预期效果。

## 异常核查

无图先核对cube镜像、SW0、HDMI输入源、FAT32和PHOTO内BMP格式。切换需先完整加载目标图，TF加载时间不包含在动画1秒内；静止等待加载是当前行为。

LED高四位：bit7视频锁定、bit6图像有效、bit5轮播、bit4SD就绪；低四位为状态/错误。0xC是锁存读欠流，D2～D7全亮且D0/D1灭即0xFC。SW0可清除，正常切换验收不应出现0xC。其他错误沿用基础版编码，需结合屏幕现象。

GUI无法运行时先执行check_layout.py，核对引用路径、top和模块排除状态；重新prepare后只打开新副本。不要重新生成厂家IP或把旧.db/.prj/.Runs复制过来。

用户可用相同素材至少20轮切换比较，观察结束后干净、无异常闪屏/花纹、测试音持续。数字回归通过不能替代显示器响应或外部接口实测；若停止后仍残留或LED变0xC，记录素材与阶段继续定位。
