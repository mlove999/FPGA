# 结构设计与单一职责边界

这轮将当前播放器依赖从旧实验目录中提取出来。正式工程仍在`projects/hdmi_multimedia`，候选在`temp/m0_player_structured`。

## 改动范围

1. 应用RTL按功能分成top、control、input、storage、framebuffer、video、audio、common八个目录。
2. 厂家生成代码和加密代码进入ip；约束进入constraints；TD入口进入project。
3. 从`sd_card_bmp.v`逐字提取`key_press_debounce`，当前编译不再依赖整个旧BMP播放器及其未使用的bmp_read。
4. 从`m0_top.v`逐字提取`top_diag`到独立文件。主顶层仍为top，DIAGNOSTIC默认0；诊断行为保留。
5. 移出旧音频ROM、I2S实验、旧顶层、重复SDRAM封装、数码管、无用PLL等53个源/工程文件。原文件仍在正式工程及原始候选中，没有删除参考资料。
6. 显式综合清单由34个文件调整为31个。移除bmp_read、旧sd_card_bmp、seg_decoder、seg_scan、startup_pulse，加入两个拆分文件。GUI不列诊断包装top_diag，另列两个include头，共32个Verilog输入；不再列旧IP生成任务。
7. `hdmi_phy_warpper.v`修正文件名为`hdmi_phy_wrapper.v`，模块名和逻辑保持一致；厂家FIFO文件仍保留原名，目录名说明写/读用途，避免破坏伴生文件关系。
8. 更新include、TD引用、综合与仿真清单、约束路径、工作目录准备脚本。旧发布bit和测试数据保持字节一致。

## 为什么这样划分

| 责任 | 模块 | 输入/输出边界 |
|---|---|---|
| 板级集成 | top | 引脚、时钟、复位、应用模块连线 |
| 用户输入 | keyboard、key_press_debounce | 矩阵列→采样按键→单次按下脉冲 |
| 播放调度 | player_control | 按键/完成事件→扫描、加载、提交请求 |
| 文件与介质 | SPI、sd_card_*、fat32_bmp | 扇区事务→目录/BMP→像素流 |
| 帧缓存 | frame_read_write、frame_fifo_*、sdram | 像素/FIFO→SDRAM事务→显示像素 |
| 帧发布 | frame_commit | 稳定缓冲号＋toggle→VS边界换显示帧 |
| 视频输出 | timing、delay、axis、PHY | 时序/像素→HDMI视频流→差分串化 |
| 音频 | m0_audio | 使能→同源PCM、PWM、ACR节拍 |
| 公共复位 | reset_sync | 异步复位→目标时钟域同步释放 |
| 厂家IP | PLL/FIFO、HDMI/SDRAM加密核心 | 通过已有接口使用，不重写内部逻辑 |

这轮主要改善目录和编译边界，不声称所有RTL已达到严格单一职责。例如FAT32与BMP仍共用一个状态机，PCM/PWM仍共用采样发生器；帧读写与物理视频输出也包含必要子模块。这些模块有稳定的内部时序，后续确有独立复用/扩展需求时再拆分并单独验证。

## 链接关系

```mermaid
flowchart LR
 INPUT[input: 扫描与去抖] --> CONTROL[control: 播放调度]
 CONTROL --> STORAGE[storage: SD与FAT32 BMP]
 STORAGE --> FB[framebuffer: FIFO与SDRAM]
 FB --> VIDEO[video: 时序与像素流]
 VIDEO --> HDMI[ip: HDMI发送核心]
 HDMI --> PHY[video: PHY串化]
 CONTROL --> COMMIT[control: 帧边界提交]
 COMMIT --> FB
 AUDIO[audio: PCM与ACR] --> HDMI
 AUDIO --> PWM[M0 PWM音频]
```

连接顺序由top中的实例和信号确定，不由文件夹或清单排列决定。写入完成与解析完成都被确认后才请求提交，提交等待VS边界；跨域FIFO和toggle握手维持原实现。

## IP配置与约束

部分旧`.ipc`/VHDL与实用Verilog不一致，特别是sys_pll旧配置列100/125/125MHz，而实际使用25/40/40MHz。候选保留这些文件用于来源核查，但不把它们作为GUI自动生成入口。不要用它们覆盖Verilog。

FIFO伴生Tcl模板保留，当前显式构建沿用原流程，没有自动新增时序例外；外部IO完整约束、CDC物理闭合和HDMI音频具体设备记录仍属于既有验证边界。目录重构不改变这个结论。

## 后续同步范围

若获批准，以此候选的rtl、ip、constraints、project、tb、scripts、assets、docs、README和原release替换正式目录。build、reports及临时sources.tcl不进入projects；先保留完整原工程备份。同步后还要校正绝对include和Project Path，并更新第08/09篇源码链接及阅读目录，不能直接将候选含产物目录整体覆盖。
