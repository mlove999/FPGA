# m0_player逐文件源码与模块连接详解

> 2026-10-08更新：正式工程已替换为按职责划分的fixed版本，入口为`projects/hdmi_multimedia/project/m0_player.al`。链接已更新；本文保留的旧路径标题和未启用例程属于历史解释，仍保留的旧例程链接指向reference；已清理的历史产物仅保留说明。当前目录与发布镜像以工程README为准。

日期：2026-10-08；入口更新：2026-10-09。对象是重新搬运后的 **大拇指EG4S20核心板＋M0底板** 工程，当前入口 [projects/hdmi_multimedia/project/m0_player.al](../projects/hdmi_multimedia/project/m0_player.al)，顶层 [rtl/top/m0_top.v](../projects/hdmi_multimedia/rtl/top/m0_top.v) 中的 `top`。本文说明每个代码/配置文件如何实现、如何连接，以及是否真正进入当前播放器；历史文件位置请结合第10篇目录映射阅读。

## 阅读范围与判断方法

覆盖正式目录中的Verilog、VHDL、SystemVerilog、Python、PowerShell、Tcl，以及.al/.ipc/.adc/.sdc、构建清单和MIF初始化数据。发布bit、报告、图片及文档属于产物/资料，不是运行代码。文件目录保留原例程，因此存在旧顶层和同名IP；**不要把所有.v递归加入编译**。

“当前使用”由top实例化链、generate有效分支和显式源码清单判断。“保留未使用”不表示可以立即删除：其中有原生GUI配置、初始化或旧源码依赖。加密文件只说明可见接口，不臆测内部RTL。本文是代码解释，不新增功能、不更改源码。

## 1. 当前模块连接树

```text
top (rtl/m0_top.v，DIAGNOSTIC=0)
├─ sys_pll / video_pll                   五路派生时钟、锁定状态
├─ m0_reset_sync ×4                      四个时钟域复位
├─ m0_keyboard                           矩阵KEY0/KEY1
├─ m0_player_control
│  └─ key_press_debounce ×2              位于SD/sd_card_bmp.v
├─ sd_card_top
│  ├─ sd_card_sec_read_write             卡初始化、扇区命令
│  ├─ sd_card_cmd                        命令/数据块转字节
│  └─ spi_master                         字节转SPI引脚波形
├─ m0_fat32_bmp                          文件系统、BMP、像素流
├─ m0_frame_commit                       VS边界发布完整帧
├─ frame_read_write
│  ├─ wfifo_32_32_512                    SD→内存
│  ├─ rfifo_32_32_512                    内存→像素
│  ├─ frame_fifo_write                  地址翻转、写调度
│  └─ frame_fifo_read                   顺序读调度
├─ sdram (SD/sdram.v)
│  ├─ sdr_as_ram / 初始化刷新读写加密依赖
│  └─ EG_PHY_SDRAM_2M_32                封装内8MiB存储
├─ video_timing_data
│  └─ color_bar → include video_define  只用时序，不用彩条RGB
├─ video_delay                          数据/同步对齐
├─ video_rgb_to_axis_640x480             像素转HDMI视频流
├─ m0_audio                             同源PCM、PWM、ACR触发
├─ hdmi_1_4b_transmitter_core_wrapper    加密HDMI发送核心
└─ hdmi_phy_wrapper
   └─ lane_lvds_10_1 ×4 → EG_LOGIC_ODDR  四通道串化
```

## 2. 数据流和控制流是两条不同的链

```mermaid
flowchart LR
 TF[TF卡] --> SPI[SPI与扇区读取]
 SPI --> FAT[FAT32与BMP]
 FAT --> WF[写异步FIFO]
 WF --> RAM[SDRAM双缓冲]
 RAM --> RF[读异步FIFO]
 RF --> ALIGN[video_delay]
 ALIGN --> AXIS[RGB转视频流]
 AXIS --> HDMI[HDMI加密核心]
 HDMI --> PHY[PHY与四路串化]
 PHY --> SCREEN[HDMI接口]
 KEY[矩阵按键] --> CTRL[播放器控制]
 CTRL --> FAT
 CTRL --> COMMIT[VS边界提交]
 COMMIT --> RAM
 TIMING[视频计数与同步] --> ALIGN
 TIMING --> COMMIT
 AUDIO[48k采样 1kHz音频] --> HDMI
 AUDIO --> PWM[F3 PWM模拟音频]
```

数据流搬运字节/像素，控制流决定何时扫描、加载、写哪个缓冲、何时显示。TF速度不必等于视频扫描速度：先缓存整张图片，HDMI重复读当前帧，同时另一缓冲加载下一张。

### 2.1 关键接口连线表

| 发送方 → 接收方 | 顶层信号 | 含义与协议 |
|---|---|---|
| keyboard → control | next_n/auto_n | 低有效按键电平，再去抖转单次事件 |
| control → files | scan_start/load_start/load_index | 同sdclk域的一拍启动及图号 |
| files → card | sec_req/sec_addr | 扇区请求保持至end，地址为LBA |
| card → files | sec_valid/sec_data/sec_end | 每valid一个字节，512字节后结束 |
| files → frames | write_req/pixel_valid/pixel_data | 请求/ACK先清FIFO，再发像素；像素由ready背压 |
| frames → files | write_ack/pixel_ready | ACK跨域双级同步；ready来自写域FIFO状态 |
| control → frames | write_index | 当前写缓冲，启动握手期间保持稳定 |
| frames → control | frame_written→finish_toggle | 内存域脉冲转toggle，控制域三级同步检测 |
| files → control | source_done/scan_done/image_count/error | 同域解析状态；source_done不代表内存已写完 |
| control → commit | commit_req/commit_buf | 请求toggle及稳定缓冲编号，ACK前不更改 |
| commit → control | commit_ack | 像素域完成后ACK，控制域同步 |
| commit → frames | display_buf | 当前读缓冲；每帧读请求锁存 |
| timing → frames | read_req→延迟3拍 | 请求保持到ACK，跨域由调度采样 |
| frames → timing | read_ack→双级同步 | 确认新帧读取请求 |
| delay_video ↔ frames | read_en/read_data[31:8] | 每有效像素读FIFO并对齐RGB |
| axis → hdmi | axis_data/valid/user/last | RGB24、有效、帧首、行尾，当前适配器不可任意停顿 |
| audio → hdmi/PWM | pcm/audio_valid/acr_valid/audio_pwm | 同样本送两路；HDMI左右相同 |

### 2.2 时钟和数据表示

| 域 | 频率 | 模块 |
|---|---:|---|
| clk | 50MHz | PLL输入、LED同步 |
| sdclk | 25MHz | SPI控制、文件解析、播放器控制、矩阵按键 |
| memclk / memshift | 40MHz / 180°移相40MHz | 帧读写和SDRAM |
| pixelclk | 25MHz | 时序、读FIFO出队、提交、PCM、HDMI并行输入 |
| serialclk | 125MHz | DDR串化，每通道250Mbit/s |

扇区是512字节；BMP是B/G/R三个字节；应用像素是RGB24；SDRAM一个像素存 `{RGB24,8'h00}` 的32bit字。两个缓冲字地址0和307200，各1228800字节，共约2.344MiB。

SDRAM输入第y行像素x写到 `base+(479-y)*640+x`，抵消正高度BMP倒序行。显示读端始终按顶行到末行顺序读。HDMI总时序800×525，25MHz对应约59.524Hz。

## 3. 从复位到第一张图的完整过程

1. SW0运行且两个PLL锁定，各域复位同步释放。首帧以前HDMI输出黑画面，PCM为0/PWM中点。
2. card先低速初始化，再切6.25MHz SCK；control等sd_ready后发scan_start。
3. files读取BPB、FAT和根目录，得到至多4张图的簇/大小，发scan_done。
4. control选第0张和写缓冲0；files读BMP头并验证，发write_req。
5. frames清写FIFO并ACK；files撤请求、等ACK回低，才发首像素。
6. 像素经写FIFO送mem域，write调度按翻转地址入SDRAM；files发source_done，内存最终发frame_written。
7. control收齐两种完成后翻转commit_req，保持commit_buf=0。
8. commit在VS下降沿更新display_buf=0和valid，再回ACK；读请求延迟后锁存新缓冲地址。
9. 读FIFO连续送像素，经delay/axis/HDMI/PHY出图；同源测试音启动。
10. 下一张写另一缓冲，旧画面继续显示；完整写完后再在帧边界提交，不显示半张图。

```mermaid
sequenceDiagram
 participant C as control
 participant F as files
 participant M as frames/memory
 participant V as commit/video
 C->>F: load_start和load_index
 F->>M: write_req
 M-->>F: ACK高 清FIFO
 F->>M: 撤write_req
 M-->>F: ACK低 允许像素
 F->>M: pixel_valid RGB
 F-->>C: source_done
 M-->>C: frame_written toggle
 C->>V: commit_toggle与buf
 Note over V: 等VS下降沿
 V-->>C: 更新display_buf并ACK
 V->>M: 新帧read_req 锁存显示地址
```

## 4. 逐文件说明

每个条目都有状态、实现方式与连接关系。标题中的路径相对正式工程根；点击链接直接阅读源码。生成IP往往一个文件定义多个模块，正文列出检测到的模块名；加密区无法通过文本枚举内部模块。

### 4.1 [rtl/m0_audio.v](../projects/hdmi_multimedia/rtl/audio/m0_audio.v)

**参与状态：** 当前使用。

**模块：** `m0_audio`。

**实现方式：** accumulator每25MHz周期加48000，到达25000000时产生valid并减去阈值；间隔520/521周期，平均48kHz。phase循环0～47，sine函数利用半周和四分之一周期对称查13个幅度值，生成约20%满幅的signed16bit正弦。

pcm={sample,8'd0}，24bit容器有效16bit精度。8bitcarrier每周期递增，duty=sample[15:8]+128，比较carrier<duty输出约97.656kHz PWM。每48次valid发一次acr_valid。enable=0时PCM为0，PWM约50%占空比，phase回0；采样/ACR节拍继续运行。

**连接关系：** pixelclk/rst_pixel/display_valid → 本模块；pcm同时接HDMI左右声道，pwm直接接F3，acr_valid接HDMI ACR端口。N6144与CTS25000在top中固定，不由该文件输出。

### 4.2 [rtl/m0_fat32_bmp.v](../projects/hdmi_multimedia/rtl/storage/m0_fat32_bmp.v)

**参与状态：** 当前使用。

**模块：** `m0_fat32_bmp`。

**实现方式：** 用一个512字节数组接收扇区，le16/le32按小端读字段。状态机先检查LBA0：接受FAT32直接引导或首MBR分区0B/0C，再检查BPB的512字节扇区、2的幂簇大小、FAT数和大小、簇总数及根簇。通过保留扇区和FAT区计算data_base，尊重活动FAT选择。

根目录按32字节步进，跳过删除、卷标、子目录及LFN项，读取短项的BMP扩展名、起始簇和大小；最多4张，顺序为物理目录顺序。目录与文件都通过FAT低28bit表项追踪碎片簇链，表项扇区是fat_base+(cluster>>7)，字节偏移是(cluster低7位)<<2。每簇扇区数为2的幂，乘除使用移位。

加载检查BM、DIB≥40、640×正480、planes1、24bit、compression0、有效偏移及足够长度。按pixel_offset跳过头，依次缓存B/G，再消费R生成RGB。component=2且pixel_ready低时暂停，保护写FIFO。WRITE_ACK接到高ACK后撤请求，WRITE_RELEASE等待ACK低，避免FIFO清空期丢第一像素。307200个像素送完发source_done。

READ_WAIT检查512字节和约8秒超时，目录最多4096扇区；无效BPB/BMP/簇链等调用fail设置错误。FAILED撤请求后回IDLE，但control锁存错误。不支持GPT/exFAT、子目录、任意尺寸、负高度和自动跳过坏BMP。

**连接关系：** 上游sec_req/sec_addr接sd_card_top，sec_data/sec_valid/sec_end返回扇区；scan/load来自control。write_req及像素送frames，同步后的ACK和pixel_ready返回解析器。image_count、scan_done、source_done、error_code、ready回control。

### 4.3 [rtl/m0_frame_commit.v](../projects/hdmi_multimedia/rtl/control/m0_frame_commit.v)

**参与状态：** 当前使用。

**模块：** `m0_frame_commit`。

**实现方式：** request_toggle三级同步，request_buf两级同步，vs_d保存上一拍VS。只有vs_d && !vs且同步请求不等于ack_toggle时，才更新buffer、置valid并把ack_toggle改成请求值。发送方在ACK前保持载荷稳定，这是bundled-data握手。

**连接关系：** control → request_toggle/request_buf；timing → vs；输出buffer/valid成为display_buf/display_valid。ACK回control。buffer选择frames读基地址，valid控制黑屏及测试音启用。

### 4.4 [rtl/m0_keyboard.v](../projects/hdmi_multimedia/rtl/input/m0_keyboard.v)

**参与状态：** 当前使用。

**模块：** `m0_keyboard`。

**实现方式：** 计数到ROW_CYCLES=25000后切换行，25MHz时每行1ms；key_row为当前行的反相one-hot选择。列输入c0/c1双级同步。在行0驻留末尾读取col0和col1，分别保存next_n和auto_n，其余行仍扫描但不映射播放功能。

**连接关系：** 输入来自M0四列、输出接四行；next_n/auto_n送control，后者再调用key_press_debounce。本模块负责矩阵采样，20ms去抖不在此文件实现。

### 4.5 [rtl/m0_player_control.v](../projects/hdmi_multimedia/rtl/control/m0_player_control.v)

**参与状态：** 当前使用。

**模块：** `m0_player_control`。

**实现方式：** 顶层覆盖CLOCK_HZ为25MHz，AUTO_SECONDS为5。两个key_press_debounce产生按下脉冲。finish与commit_ack经过三级同步，finish相邻级异或检测事件。状态0等待SD；1等待扫描并加载第0张；2同时等source_done与内存完成；3等待帧提交ACK；4显示并处理下一张；5锁存错误。

shown是已显示索引，load_index是本次加载索引，write_buf是非显示缓冲。收到提交ACK后才承认新图已显示。下一张超过count回到0，write_buf选~commit_buf。按键请求用pending合并，快速点击不形成无限队列。轮播在显示状态计5秒，再开始读取下一张。加载看门狗约30秒，错误关闭自动模式且须复位恢复。

**连接关系：** 向files发scan_start/load_start/load_index，向frames发write_index，向commit发commit_toggle/commit_buf。输入source_done不能代替frame_written事件：前者只表示解析器送完，后者表示SDRAM写入调度完成。

### 4.6 [rtl/m0_reset_sync.v](../projects/hdmi_multimedia/rtl/common/m0_reset_sync.v)

**参与状态：** 当前使用。

**模块：** `m0_reset_sync`。

**实现方式：** 三级寄存器在arst到来时全部置1；arst撤销后，每个目标时钟边沿移入0。输出最后一级，完成异步断言、约三个目标周期同步释放。这样各域不会在PLL未锁定时运行。

**连接关系：** top分别为sdclk、memclk、pixelclk、serialclk实例化rs/rm/rp/rt。输出rst_sd/rst_mem/rst_pixel/rst_serial，不能拿其中一域的复位直接替代其他域。

### 4.7 [rtl/m0_top.v](../projects/hdmi_multimedia/rtl/top/m0_top.v)

**参与状态：** 当前顶层；内部top_diag只作保留诊断。

**模块：** `top`, `top_diag`。

**实现方式：** 文件定义top和top_diag。正式入口top默认DIAGNOSTIC=0。先实例化sys_pll/video_pll，再以SW0和两个PLL lock形成全局复位，并给各时钟域分别同步释放。连接键盘、SD驱动、文件解析、控制器、帧提交、内存、视频和音频。

写入使用{pixel_data,8'd0}，读出取read_data[31:8]，每帧307200个32bit字，两个基地址为0和307200。内存写完后翻转finish_toggle；写ACK和读ACK分别双级同步。每帧读请求延迟3个像素周期，保证显示缓冲先提交。display_valid=0时送黑画面并关闭测试音。

HDMI设置640×480、RGB、VIC1、48K；EDID触发固定0，M0无FPGA DDC线路。LED状态两级同步到50MHz。DIAGNOSTIC=1时不启用帧缓存，改用IP测试图与音频；这不是当前发布功能。

**连接关系：** 所有应用模块由本文件组装；不是由文件列表顺序决定运行顺序。实例名keyboard/files/control/commit/frames/memory/timing/delay_video/axis/audio/hdmi/phy对应后文连接表。top_diag只包装top的另一参数值，正式.al顶层为top。

### 4.8 [scripts/build_direct.tcl](../projects/hdmi_multimedia/scripts/build_direct.tcl)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 根据脚本位置定root，在build/player创建工作目录；import_device→read_hdl→read_adc/read_sdc→optimize_rtl/gate→legalize→place→route→update_timing→各类报告→export_db→bitgen，最后发完成标记。默认top/player，保留diagnostic参数分支但正式PS入口只允许player。

**连接关系：** source_manifest生成sources.tcl提供34个显式Verilog输入；约束从src/user_source读取。必须在temp副本运行。

### 4.9 [scripts/check_sources.tcl](../projects/hdmi_multimedia/scripts/check_sources.tcl)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 在build/source_check导入器件、显式读源码与ADC/SDC，执行optimize_rtl并输出FORMAL_SOURCE_CHECK_PASSED后exit。

**连接关系：** 只作读取/RTL优化检查，不等于完整place/route/bit生成；本轮重新搬运没有自动执行这一步。

### 4.10 [scripts/io_timing.tcl](../projects/hdmi_multimedia/scripts/io_timing.tcl)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 打印M0_SPI_IO_BUDGET_20NS_NOT_STA_VERIFIED标记；注释保留SCK半周期80ns、卡/板线60ns、剩20ns预算。当前没有生效输入延迟命令。

**连接关系：** build_direct调用；明确标记外部IO未完整STA验证，不能把打印预算理解为时序约束闭合。

### 4.11 [scripts/prepare_workspace.py](../projects/hdmi_multimedia/scripts/prepare_workspace.py)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 从自身路径找到正式根，复制src/rtl/tb/assets到temp/hdmi_multimedia_native_work。替换.v/.vhd/.al/.ipc里的正式绝对根路径为工作根，复制Tcl/PS脚本，根据source_manifest生成sources.tcl，建立reports。

**连接关系：** 构建/仿真入口先调用它；不改projects、不生成发布bit。旧temp文件不会自动全部清除。

### 4.12 [scripts/run_build.ps1](../projects/hdmi_multimedia/scripts/run_build.ps1)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 解析TD/Python路径，先准备temp副本，将set build_kind与source命令通过管道送td_commands_prompt；日志落reports。检查完成标记，再解析SWNS/HWNS，缺标记或负余量抛异常。

**连接关系：** 调用prepare_workspace.py→build_direct.tcl，工具退出码不足以证明构建成功；不会覆盖release。

### 4.13 [scripts/run_sim.ps1](../projects/hdmi_multimedia/scripts/run_sim.ps1)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 先准备temp副本，再调用sim_staged.ps1，把输出写reports/sim_run.log；停止错误策略阻止失败被忽略。

**连接关系：** 使用正式源码的工作副本，不直接在projects产生XSim目录。

### 4.14 [scripts/sim_staged.ps1](../projects/hdmi_multimedia/scripts/sim_staged.ps1)

**参与状态：** 主机工具脚本，不是FPGA电路。

**实现方式：** 列出应用、去抖、SPI、视频适配及5个TB，xvlog -sv编译，逐一xelab/xsim运行11个top。每步检查退出码，每测试日志要求^PASS行，finally恢复工作目录。

**连接关系：** 依赖本机Vivado2023.2 XSim；排除加密HDMI/SDRAM，不能声称全链路仿真。

### 4.15 [scripts/source_manifest.json](../projects/hdmi_multimedia/scripts/source_manifest.json)

**参与状态：** 脚本构建输入清单。

**实现方式：** JSON数组列出34个Verilog文件。两份include头另由include读取，IP包装直接读已验证.v。不通过递归收集所有.v，避免重复top、sdram和旧IP冲突。

**连接关系：** prepare_workspace生成临时sources.tcl供build/check使用。它与原生.al保留的旧源码/IP项不是相同范围，34个输入也不等于34个模块都在当前top中实例化。

### 4.16 [src/td_project/al_ip/AUDIO_SAMPLE_ROM.ipc](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/AUDIO_SAMPLE_ROM.ipc)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** XML保存原IP参数及正弦MIF路径，用于生成器。

**连接关系：** 旧ROM I2S播放器读它，当前m0_audio使用case函数。

### 4.17 [src/td_project/al_ip/AUDIO_SAMPLE_ROM.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/AUDIO_SAMPLE_ROM.v)

**参与状态：** 原生工程保留；当前top不实例化。

**模块：** `AUDIO_SAMPLE_ROM`。

**实现方式：** EG_LOGIC_BRAM初始化ROM，地址6bit、样本24bit，同步读端口doa/addra/clka；生成代码包含初始化常量和RAM原语。

**连接关系：** 旧ROM I2S播放器读它，当前m0_audio使用case函数。

### 4.18 [src/td_project/al_ip/AUDIO_SAMPLE_ROM.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/AUDIO_SAMPLE_ROM.vhd)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** 对应原IP的VHDL entity/architecture、原语与初始化/参数配置；当前构建选Verilog，保留版本不保证与后续.v修改一致。

**连接关系：** 旧ROM I2S播放器读它，当前m0_audio使用case函数。

### 4.19 [src/td_project/al_ip/PLL.ipc](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL.ipc)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** XML保存原IP参数及PLL通道频率/相位，用于生成器。

**连接关系：** 原生.al保留PLL.ipc，当前top只用sys_pll与video_pll。

### 4.20 [src/td_project/al_ip/PLL.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL.v)

**参与状态：** 原生工程保留；当前top不实例化。

**模块：** `PLL`。

**实现方式：** 旧EG_PHY_PLL封装两路输出，由50MHz输入经反馈/输出分频形成视频像素和5倍串行时钟；不是当前25MHz/125MHz video_pll。

**连接关系：** 原生.al保留PLL.ipc，当前top只用sys_pll与video_pll。

### 4.21 [src/td_project/al_ip/PLL.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL.vhd)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** 对应原IP的VHDL entity/architecture、原语与初始化/参数配置；当前构建选Verilog，保留版本不保证与后续.v修改一致。

**连接关系：** 原生.al保留PLL.ipc，当前top只用sys_pll与video_pll。

### 4.22 [src/td_project/al_ip/PLL_HDMI_AUDIO.ipc](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL_HDMI_AUDIO.ipc)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** XML保存原IP参数及PLL通道频率/相位，用于生成器。

**连接关系：** 旧音频测试顶层调用；当前top无该第三PLL。

### 4.23 [src/td_project/al_ip/PLL_HDMI_AUDIO.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL_HDMI_AUDIO.v)

**参与状态：** 原生工程保留；当前top不实例化。

**模块：** `PLL_HDMI_AUDIO`。

**实现方式：** 旧EG_PHY_PLL输出三路，供视频、串行和音频MCLK。音频采样率还取决于后级串行分频，不能凭文件名认定精确48k。

**连接关系：** 旧音频测试顶层调用；当前top无该第三PLL。

### 4.24 [src/td_project/al_ip/PLL_HDMI_AUDIO.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/td_project/al_ip/PLL_HDMI_AUDIO.vhd)

**参与状态：** 原生工程保留；当前top不实例化。

**实现方式：** 对应原IP的VHDL entity/architecture、原语与初始化/参数配置；当前构建选Verilog，保留版本不保证与后续.v修改一致。

**连接关系：** 旧音频测试顶层调用；当前top无该第三PLL。

### 4.25 [src/td_project/m0_player.al](../projects/hdmi_multimedia/project/m0_player.al)

**参与状态：** 唯一正式TD GUI入口。

**实现方式：** 原生TD工程描述保存器件、top、源码/ADC/SDC/IP路径、AutoExcluded属性、文件集及syn/phy Runs。多数依赖为相对路径，Project Path为绝对目录。字面UsedInP&R沿用TD原生格式，严格XML工具需归一化解析，不能盲改厂商格式。

**连接关系：** GUI根据它建工程树；脚本构建根据source_manifest显式读取。当前顶层rtl/m0_top.v；top_tf_hdmi_audio.v虽在文件夹中，不在本工程输入。

### 4.26 [src/user_source/constraints_source/pin.adc](../projects/hdmi_multimedia/constraints/pin.adc)

**参与状态：** 当前物理约束。

**实现方式：** 用set_pin_assignment绑定clk R7、rst_n A9、TF F13/F15/F14/D14、PWM F3、矩阵行列、LED和HDMI正端P1/N1/P4/J3；普通IO LVCMOS33、HDMI LVDS33、PULLTYPE NONE。

**连接关系：** 约束名字必须匹配top端口；HDMI负端由差分映射，SDRAM封装内PAD不在此表手配。完整球位依据见第08篇及reference/README。

### 4.27 [src/user_source/constraints_source/timing.sdc](../projects/hdmi_multimedia/constraints/timing.sdc)

**参与状态：** 当前时钟约束。

**实现方式：** create_clock定义clk端口20ns即50MHz，derive_clocks派生PLL时钟。没有用全局false_path掩盖路径。外部IO预算仍不完整，不能仅看到derive_clocks就声称所有输入/输出时序已覆盖。

**连接关系：** build_direct与GUI工程加载；实际PLL频率来自当前.v，不来自旧注释。

### 4.28 [src/user_source/hdl_source/audio_arc_calculate.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/audio_arc_calculate.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `audio_arc_calculate`。

**实现方式：** 名称arc沿用原文件，功能为ACR。每ACR_N>>7个audio_valid（N6144时48个）输出一次acr_valid，同时锁存期间像素时钟计数+1为CTS、输出N。

**连接关系：** 旧I2S_receiver PCM valid驱动；当前m0_audio自带每48样本触发，top固定CTS/N。

### 4.29 [src/user_source/hdl_source/hdmi1.4b_transmitter_core/hdmi_1_4b_transmitter_core_wrapper.enc.v](../projects/hdmi_multimedia/ip/hdmi/hdmi_1_4b_transmitter_core_wrapper.enc.v)

**参与状态：** 当前使用；主体加密。

**模块：** `hdmi_1_4b_transmitter_core_wrapper`。

**实现方式：** 可见wrapper定义视频时序、RGB格式、VIC、音频采样率和DDC参数，并接受video AXIS、左右PCM、ACR N/CTS，输出10bit TMDS通道及锁定状态。主体由pragma protect封装，不能逐状态解释内部编码/包调度或宣称已审阅加密实现。

**连接关系：** top用640×480/RGB/48K配置，视频来自axis、音频来自m0_audio；DDC触发0，通道给PHY。当前XSim自检不包含此加密核心端到端仿真。

### 4.30 [src/user_source/hdl_source/hdmi_audio_tone_i2s_64fs.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/hdmi_audio_tone_i2s_64fs.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `hdmi_audio_tone_i2s_64fs`。

**实现方式：** DDS最高位生成方波音阶，6bit计数0～63、64bit移位寄存器，在BCLK相关边沿串行发送24bit样本加零填充，并切LRCK选择左右声道；每音符保持指定帧数。

**连接关系：** 旧top_tf_hdmi_audio→I2S_receiver链路使用；当前PCM直接给HDMI，不经过I2S。

### 4.31 [src/user_source/hdl_source/hdmi_audio_tone_pcm_scale.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/hdmi_audio_tone_pcm_scale.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `hdmi_audio_tone_pcm_scale`。

**实现方式：** 分数采样累加器产生48k节拍，32bitDDS相位根据音阶表递增，最高位选择±AMP生成方波；每NOTE_HOLD_SAMPLES换音符。PCM输出使用寄存样本，有流水延迟。

**连接关系：** 原生.al保留、当前top不用；不能把它的音阶描述写成当前m0_audio的1kHz正弦。

### 4.32 [src/user_source/hdl_source/hdmi_phy_warpper.v](../projects/hdmi_multimedia/rtl/video/hdmi_phy_wrapper.v)

**参与状态：** 当前使用。

**模块：** `hdmi_phy_wrapper`。

**实现方式：** 文件名warp拼写沿用原工程，模块名为hdmi_phy_wrapper。逐bit反转各10bit通道，再实例化四个lane_lvds_10_1，分别串化三个数据通道和时钟通道。

**连接关系：** HDMI核心ch0/ch1/ch2/chclk → PHY → 四个HDMI正端口，差分负端由工具/原语映射。此文件不负责TMDS编码。

### 4.33 [src/user_source/hdl_source/I2S_receiver.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/I2S_receiver.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `I2S_receiver`。

**实现方式：** 把BCLK/LRCK/DOUT各打三拍，检测BCLK上升沿，按LRCK移入左右64bit寄存器；声道边界锁存左数据、右声道结束发audio_valid，取高24bit输出。它要求源I2S时隙布局与该接收格式匹配。

**连接关系：** 旧音频链路由I2S发生器连接；当前top未实例化，不是M0外部音频接口的必需模块。

### 4.34 [src/user_source/hdl_source/include/global_def.v](../projects/hdmi_multimedia/ip/sdram/global_def.v)

**参与状态：** 当前include。

**实现方式：** 定义DATA_WIDTH32、ADDR_WIDTH21、DM_WIDTH4、ROW_WIDTH11、BA_WIDTH2；SDR_CLK_PERIOD=1e9/40e6=25ns，SELF_REFRESH_INTERVAL按64ms/2048行计算为1250周期。

**连接关系：** SD/sdram.v及可见加密wrapper引用；时钟变化必须同步刷新参数。

### 4.35 [src/user_source/hdl_source/include/sdr_as_ram.enc.v](../projects/hdmi_multimedia/ip/sdram/sdr_as_ram.enc.v)

**参与状态：** 当前使用；主体加密。

**模块：** `sdr_as_ram`。

**实现方式：** 可见接口把App读写线性地址封装为SDRAM命令与DQ接口，参数self_refresh_open启用刷新。注释说明地址行/银行/列分解；具体仲裁和时序在加密区，本文不猜测内部实现。

**连接关系：** SD/sdram.v实例化；与初始化/刷新和读写加密文件同组编译。

### 4.36 [src/user_source/hdl_source/include/sdr_init_ref.enc.v](../projects/hdmi_multimedia/ip/sdram/sdr_init_ref.enc.v)

**参与状态：** 当前加密控制器依赖。

**模块：** `sdr_init_ref`。

**实现方式：** 可见sdr_init_ref接口接受初始化请求/模式、刷新请求及读写忙状态，输出初始化完成、刷新握手和RAS/CAS/WE等命令。主体加密，旧注释刷新数字不作为当前40MHz配置依据。

**连接关系：** 服务sdr_as_ram控制器；参数来自global_def，与用户像素解析器没有直接连接。

### 4.37 [src/user_source/hdl_source/include/sdr_wrrd.enc.v](../projects/hdmi_multimedia/ip/sdram/sdr_wrrd.enc.v)

**参与状态：** 当前加密控制器依赖。

**实现方式：** 文件主要是SDRAM读写控制的加密区，头部有宽度宏。模块定义及状态不可直接读取，不能假定其精确突发/行命令实现。

**连接关系：** 与sdr_as_ram/sdr_init_ref一起作为显式构建输入，具体内部调用以厂商可解密工具 elaboration 为准。

### 4.38 [src/user_source/hdl_source/IP/afifo_16_256.tcl](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/afifo_16_256.tcl)

**参与状态：** 保留未使用。

**实现方式：** 旧FIFO的Gray指针跨域延迟模板，按clkw/clkr周期设置最大延迟。

**连接关系：** 当前build_direct不加载；保留源结构依赖，非当前顶层约束。

### 4.39 [src/user_source/hdl_source/IP/afifo_16_256.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/afifo_16_256.v)

**参与状态：** 保留未使用。

**模块：** `afifo_32_16_256`, `fifo_cross_domain_addr_process_al_afifo_32_16_256`, `ram_infer_afifo_32_16_256`。

**实现方式：** 实际声明afifo_32_16_256及其指针/推断RAM模块，属于旧生成变体；名称与文件名不一致，内部实现也是异步FIFO地址同步和RAM缓存。

**连接关系：** 当前显式清单不引用，不能替换rfifo_32_32_512。

### 4.40 [src/user_source/hdl_source/IP/afifo_16_256.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/afifo_16_256.vhd)

**参与状态：** 保留未使用。

**实现方式：** 旧VHDL生成版本，entity/architecture封装FIFO及RAM/指针逻辑；不是当前有效Verilog FIFO实现。

**连接关系：** 不会与当前.v同时使用，旧生成语言版本不能当成互换保证。

### 4.41 [src/user_source/hdl_source/IP/afifo_16_256_sim.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/afifo_16_256_sim.v)

**参与状态：** 保留未使用。

**模块：** `afifo_16_256`。

**实现方式：** TD生成的16bit FIFO仿真/网表版本，主模块afifo_16_256，包含原语连接而非新的播放器算法。

**连接关系：** 保留旧实验，不在当前11项行为自检输入中。

### 4.42 [src/user_source/hdl_source/IP/afifo_16_32_256.ipc](../projects/hdmi_multimedia/ip/write_fifo/afifo_16_32_256.ipc)

**参与状态：** 原生TD保留的IP配置。

**实现方式：** XML记录EG4_Soft_FIFO实例名、宽度/深度及生成选项，是IP生成器输入，不是执行状态机。当前实际电路使用相邻已验证.v；不自动重生成。

**连接关系：** 原生.al的IP项引用本文件。再次生成可能覆盖.v并改变配置/命名，需先核对一致性。

### 4.43 [src/user_source/hdl_source/IP/afifo_16_32_256.tcl](../projects/hdmi_multimedia/ip/write_fifo/afifo_16_32_256.tcl)

**参与状态：** IP配套约束；非当前脚本自动加载。

**实现方式：** 获取clkw/clkr周期，对Gray指针到同步器端点设置datapath-only最大延迟，预算为两个时钟最短周期减0.3；找不到时钟时保留默认周期。

**连接关系：** 这是IP约束模板，不是顶层时序闭合证明。build_direct只显式read_sdc并source io_timing，未自动source这些FIFO Tcl；需核实GUI/IP流程是否应用及匹配端点。

### 4.44 [src/user_source/hdl_source/IP/afifo_16_32_256.v](../projects/hdmi_multimedia/ip/write_fifo/afifo_16_32_256.v)

**参与状态：** 当前使用。

**模块：** `wfifo_32_32_512`, `fifo_cross_domain_addr_process_al_wfifo_32_32_512`, `ram_infer_wfifo_32_32_512`。

**实现方式：** 文件名沿用旧命名，实际主模块是wfifo_32_32_512，有效配置32bit宽、512深。包含主FIFO、fifo_cross_domain_addr_process和ram_infer子模块；本域二进制指针驱动RAM地址，Gray指针跨域同步后还原/比较，产生full/empty及usedw，RAM读写各用独立时钟。不要按文件名推断16→32或深度256。

**连接关系：** frame_read_write直接实例化wfifo_32_32_512。写FIFO：SD域写入，mem域读取；读写请求阶段复位FIFO，状态用于调度和背压。

### 4.45 [src/user_source/hdl_source/IP/afifo_32_16_256.ipc](../projects/hdmi_multimedia/ip/read_fifo/afifo_32_16_256.ipc)

**参与状态：** 原生TD保留的IP配置。

**实现方式：** XML记录EG4_Soft_FIFO实例名、宽度/深度及生成选项，是IP生成器输入，不是执行状态机。当前实际电路使用相邻已验证.v；不自动重生成。

**连接关系：** 原生.al的IP项引用本文件。再次生成可能覆盖.v并改变配置/命名，需先核对一致性。

### 4.46 [src/user_source/hdl_source/IP/afifo_32_16_256.tcl](../projects/hdmi_multimedia/ip/read_fifo/afifo_32_16_256.tcl)

**参与状态：** IP配套约束；非当前脚本自动加载。

**实现方式：** 获取clkw/clkr周期，对Gray指针到同步器端点设置datapath-only最大延迟，预算为两个时钟最短周期减0.3；找不到时钟时保留默认周期。

**连接关系：** 这是IP约束模板，不是顶层时序闭合证明。build_direct只显式read_sdc并source io_timing，未自动source这些FIFO Tcl；需核实GUI/IP流程是否应用及匹配端点。

### 4.47 [src/user_source/hdl_source/IP/afifo_32_16_256.v](../projects/hdmi_multimedia/ip/read_fifo/afifo_32_16_256.v)

**参与状态：** 当前使用。

**模块：** `rfifo_32_32_512`, `fifo_cross_domain_addr_process_al_rfifo_32_32_512`, `ram_infer_rfifo_32_32_512`。

**实现方式：** 文件名沿用旧命名，实际主模块是rfifo_32_32_512，有效配置32bit宽、512深。包含主FIFO、fifo_cross_domain_addr_process和ram_infer子模块；本域二进制指针驱动RAM地址，Gray指针跨域同步后还原/比较，产生full/empty及usedw，RAM读写各用独立时钟。不要按文件名推断16→32或深度256。

**连接关系：** frame_read_write直接实例化rfifo_32_32_512。读FIFO：mem域写入，pixel域读取；读写请求阶段复位FIFO，状态用于调度和背压。

### 4.48 [src/user_source/hdl_source/IP/sdram.ipc](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/sdram.ipc)

**参与状态：** 旧生成存储IP；当前不使用。

**实现方式：** 存储原语的生成配置XML；不等于SD/sdram.v内含应用控制器的实现。

**连接关系：** 当前选择SD/sdram.v，它自己实例化EG_PHY_SDRAM_2M_32；同名模块冲突时应查显式源码清单，不能全部自动收集。

### 4.49 [src/user_source/hdl_source/IP/sdram.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/sdram.v)

**参与状态：** 旧生成存储IP；当前不使用。

**模块：** `sdram`。

**实现方式：** 定义名为sdram的EG_PHY_SDRAM封装，直接对应硬件内存原语；不等于SD/sdram.v内含应用控制器的实现。

**连接关系：** 当前选择SD/sdram.v，它自己实例化EG_PHY_SDRAM_2M_32；同名模块冲突时应查显式源码清单，不能全部自动收集。

### 4.50 [src/user_source/hdl_source/IP/sdram.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/IP/sdram.vhd)

**参与状态：** 旧生成存储IP；当前不使用。

**实现方式：** 存储原语的VHDL封装；不等于SD/sdram.v内含应用控制器的实现。

**连接关系：** 当前选择SD/sdram.v，它自己实例化EG_PHY_SDRAM_2M_32；同名模块冲突时应查显式源码清单，不能全部自动收集。

### 4.51 [src/user_source/hdl_source/IP/sys_pll.ipc](../projects/hdmi_multimedia/ip/sys_pll/sys_pll.ipc)

**参与状态：** 原生TD保留的IP配置。

**实现方式：** PLL配置XML，保存输入频率、输出通道与生成选项。部分参数可能保留旧例程值；当前已验证.v是实际构建来源，点击重新生成前应核对频率/相位。

**连接关系：** GUI IP树显示它，构建脚本直接读.v；配置存在不代表本轮重生成过IP。

### 4.52 [src/user_source/hdl_source/IP/sys_pll.v](../projects/hdmi_multimedia/ip/sys_pll/sys_pll.v)

**参与状态：** 当前使用。

**模块：** `sys_pll`。

**实现方式：** EG_PHY_PLL原语配置FIN、REFCLK_DIV、FBCLK_DIV和输出分频/相位；反馈通过BUFG。50MHz输入；clk0=25MHz控制、clk1=40MHz内存、clk2=40MHz移相180°。硬件PLL不是用普通always计数模拟出来的时钟。

**连接关系：** top实例sys_pll_m0，其lock参与全局复位。实际频率以已验证.v和时序报告为准。

### 4.53 [src/user_source/hdl_source/IP/sys_pll.vhd](../projects/hdmi_multimedia/ip/sys_pll/sys_pll.vhd)

**参与状态：** 保留生成语言版本，当前脚本不使用。

**实现方式：** 对应PLL的VHDL entity/architecture及原语参数。保留版本可能与后续修改的.v不完全同步，不能仅凭相同名字断言当前频率一致。

**连接关系：** 当前source_manifest选择.v；不要把两种语言同名模块同时加入编译。

### 4.54 [src/user_source/hdl_source/IP/video_pll.ipc](../projects/hdmi_multimedia/ip/video_pll/video_pll.ipc)

**参与状态：** 原生TD保留的IP配置。

**实现方式：** PLL配置XML，保存输入频率、输出通道与生成选项。部分参数可能保留旧例程值；当前已验证.v是实际构建来源，点击重新生成前应核对频率/相位。

**连接关系：** GUI IP树显示它，构建脚本直接读.v；配置存在不代表本轮重生成过IP。

### 4.55 [src/user_source/hdl_source/IP/video_pll.v](../projects/hdmi_multimedia/ip/video_pll/video_pll.v)

**参与状态：** 当前使用。

**模块：** `video_pll`。

**实现方式：** EG_PHY_PLL原语配置FIN、REFCLK_DIV、FBCLK_DIV和输出分频/相位；反馈通过BUFG。50MHz输入；clk0=25MHz像素、clk1=125MHz串化。硬件PLL不是用普通always计数模拟出来的时钟。

**连接关系：** top实例video_pll_m0，像素音频同域，lock参与全局复位。实际频率以已验证.v和时序报告为准。

### 4.56 [src/user_source/hdl_source/IP/video_pll.vhd](../projects/hdmi_multimedia/ip/video_pll/video_pll.vhd)

**参与状态：** 保留生成语言版本，当前脚本不使用。

**实现方式：** 对应PLL的VHDL entity/architecture及原语参数。保留版本可能与后续修改的.v不完全同步，不能仅凭相同名字断言当前频率一致。

**连接关系：** 当前source_manifest选择.v；不要把两种语言同名模块同时加入编译。

### 4.57 [src/user_source/hdl_source/key_remove_shakes.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/key_remove_shakes.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `key_remove_shakes`。

**实现方式：** 四级同步按键，检测下降沿后启动100000周期延迟，延迟结束且仍按下时发一次触发；实际毫秒数随时钟变化。

**连接关系：** 旧HDMI EDID触发路径使用，当前matrix→key_press_debounce。

### 4.58 [src/user_source/hdl_source/lane_lvds_10_1.v](../projects/hdmi_multimedia/rtl/video/lane_lvds_10_1.v)

**参与状态：** 当前使用。

**模块：** `lane_lvds_10_1`。

**实现方式：** 像素域S_odd_even每拍翻转，串行域两级采样后异或得load事件，再延迟形成装载使能。装入10bit，之后每串行周期左移2bit，取最高两位给ODDR。DEVICE=EG选择EG_LOGIC_ODDR，每个125MHz周期输出两个bit。

**连接关系：** hdmi_phy_wrapper实例化四份；相位/位序依赖25MHz与125MHz派生时钟关系。不同器件分支保留但当前仅EG分支有效。

### 4.59 [src/user_source/hdl_source/python/audio_1khz_24bit_48deep.mif](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/python/audio_1khz_24bit_48deep.mif)

**参与状态：** 保留初始化数据，当前m0_audio不用。

**实现方式：** 24bit×48点测试音查表数据。MIF用WIDTH/DEPTH、地址及十六进制数据定义ROM初值，负样本按二补码表示。

**连接关系：** MIF本身没有状态机；需宽度/深度匹配的ROM IP和地址控制器才能播放。当前基线不从这些文件播放音乐。

### 4.60 [src/user_source/hdl_source/python/audio_sine_24bit_48deep_scale8.mif](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/python/audio_sine_24bit_48deep_scale8.mif)

**参与状态：** 保留初始化数据，当前m0_audio不用。

**实现方式：** 24bit×48点缩放正弦数据，AUDIO_SAMPLE_ROM.ipc的init_file指向它。MIF用WIDTH/DEPTH、地址及十六进制数据定义ROM初值，负样本按二补码表示。

**连接关系：** MIF本身没有状态机；需宽度/深度匹配的ROM IP和地址控制器才能播放。当前基线不从这些文件播放音乐。

### 4.61 [src/user_source/hdl_source/python/song_48k.mif](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/python/song_48k.mif)

**参与状态：** 保留初始化数据，当前m0_audio不用。

**实现方式：** 48bit×516096地址左右PCM数据，约10.752秒/48kHz；容量远超当前48点ROM配置。MIF用WIDTH/DEPTH、地址及十六进制数据定义ROM初值，负样本按二补码表示。

**连接关系：** MIF本身没有状态机；需宽度/深度匹配的ROM IP和地址控制器才能播放。当前基线不从这些文件播放音乐。

### 4.62 [src/user_source/hdl_source/python/wav_to_mif.py](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/python/wav_to_mif.py)

**参与状态：** 离线辅助工具，当前不运行。

**实现方式：** wave库读取48kHz、1/2声道、16/24bit PCM WAV；单声道复制左右，16bit左移8位转24bit，24bit小端做符号扩展。s24_to_hex写二补码，输出48bit宽MIF，每地址拼左24bit+右24bit。没有重采样或MP3解码。

**连接关系：** 生成ROM初始化数据，只能构建前使用，不是FPGA运行时WAV播放器；不能拿输出48bit MIF直接填24bit AUDIO_SAMPLE_ROM。

### 4.63 [src/user_source/hdl_source/rom/i2s_rom_player_single_pll_fix64_rom_ip.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/rom/i2s_rom_player_single_pll_fix64_rom_ip.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `i2s_rom_player_single_pll_fix64`。

**实现方式：** AUDIO_SAMPLE_ROM存48点正弦；Q16相位累加把音阶步进转换成整数ROM地址，每12000样本换音符。capture_pending和初始化状态补偿同步ROM读延迟；把样本装左右64bit时隙输出I2S。

**连接关系：** ROM连接AUDIO_SAMPLE_ROM生成IP；保留旧例程，当前m0_audio使用函数查表，不实例化BRAM音频ROM。

### 4.64 [src/user_source/hdl_source/SD/ax_debounce.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/SD/ax_debounce.v)

**参与状态：** 保留旧去抖，当前不使用。

**模块：** `ax_debounce`。

**实现方式：** DFF1/DFF2同步，变化清计数，稳定至MAX_TIME*1000*FREQ后更新button_out，再比较前后稳定值生成正/负边沿。默认FREQ50表示50MHz下20ms，不会自动根据连接时钟改变。

**连接关系：** 旧独立按键实验使用；当前矩阵键盘后使用key_press_debounce，因此本文件不是KEY0/KEY1的有效去抖。

### 4.65 [src/user_source/hdl_source/SD/bmp_read.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/SD/bmp_read.v)

**参与状态：** 显式脚本输入，但当前top未实例化。

**模块：** `bmp_read`。

**实现方式：** 旧状态机ST_SCAN逐物理扇区寻找BM/尺寸/bpp/压缩字段；找到后记录sector，按文件长度跳过占用扇区。加载从指定起始sector读头，再按相邻LBA连续读像素，B/G/R三字节组合并发写valid。它不读取FAT链，要求扫描范围内且数据连续。

**连接关系：** 只被旧sd_card_bmp路径调用；m0_fat32_bmp已经替代它。不能用其扫描上限说明当前128GB FAT32读取限制。

### 4.66 [src/user_source/hdl_source/SD/color_bar.v](../projects/hdmi_multimedia/rtl/video/color_bar.v)

**参与状态：** 当前仅使用时序输出。

**模块：** `color_bar`。

**实现方式：** include video_define，以水平/垂直计数器生成同步与DE，并按有效横坐标划分8条颜色带。当前VIDEO_640_480选择800×525总时序，水平16/96/48、垂直10/2/33，负同步。

**连接关系：** video_timing_data实例化它，只接hs/vs/de，rgb_r/g/b悬空。当前图片来自SDRAM，不是该文件的彩条。

### 4.67 [src/user_source/hdl_source/SD/frame_fifo_read.v](../projects/hdmi_multimedia/rtl/framebuffer/frame_fifo_read.v)

**参与状态：** 当前使用。

**模块：** `frame_fifo_read`。

**实现方式：** 请求三级同步，ACK期间清读FIFO并锁存基地址/长度。FIFO空余够一突发（wrusedw<512-256）且写不忙时，逐字发App_rd_en、递增地址。发送256个读命令后等待rd_delay达到10，给返回流水时间，再决定下一突发或整帧结束。

**连接关系：** frames内部读调度，SDRAM有效返回写入rfifo。video_delay每有效像素出队。文件接入Sdr_busy等信号不代表所有条件都参与每条分支，判断以实际if表达式为准。

### 4.68 [src/user_source/hdl_source/SD/frame_fifo_write.v](../projects/hdmi_multimedia/rtl/framebuffer/frame_fifo_write.v)

**参与状态：** 当前使用。

**模块：** `frame_fifo_write`。

**实现方式：** 请求三级同步，长度和buffer索引两级采样后在ACK阶段锁存，同时清FIFO。请求撤销后释放ACK/清零，再检查FIFO是否够突发或已收齐尾部，且读调度不忙才写。逐命令计burst_cnt、整帧计write_cnt，最终S_END发write_finish。实际256字突发。地址用wr_x跨突发持续记录行位置，行内+1，行末减1279，起点base+306560，实现BMP垂直翻转。

**连接关系：** 属于frames内部，发App_wr_en/App_wr_addr并驱动FIFO出队；O_wr_busy供读调度避让。write_finish最终被top转换为toggle，不能只用像素解析完成替代。

### 4.69 [src/user_source/hdl_source/SD/frame_read_write.v](../projects/hdmi_multimedia/rtl/framebuffer/frame_read_write.v)

**参与状态：** 当前使用。

**模块：** `frame_read_write`。

**实现方式：** 实例化wfifo_32_32_512和rfifo_32_32_512，分别跨SD→内存、内存→像素域；写FIFO数据输出接App_wr_din，读FIFO输出接read_data。frame_fifo_write/read调度事务，忙信号互联避免冲突，App_wr_dm固定0000。write_ready=!full && write_used<508，512深度预留4字。BURST_SIZE实际256，传给两个子模块。

**连接关系：** top中frames；write_en/pixel_data来自files，read_en来自video_delay；App读写地址/使能/data连接SD/sdram.v。read_addr_index来自commit。

### 4.70 [src/user_source/hdl_source/SD/sd_card_bmp.v](../projects/hdmi_multimedia/rtl/input/key_press_debounce.v)

**参与状态：** 部分使用：仅key_press_debounce。

**模块：** `sd_card_bmp`, `key_press_debounce`。

**实现方式：** 文件包含两个模块。sd_card_bmp是旧播放器：用bmp_read按物理扇区扫描找图片，保存起始扇区，控制手动/轮播和双缓冲，非当前FAT32路径。key_press_debounce则是当前有效依赖：两级同步输入，变化连续保持20ms后更新稳定值，仅高→低发一次press_pulse。

**连接关系：** 当前control只实例化key_press_debounce两次；不要因它位于此文件而误以为sd_card_bmp外层也在运行。旧外层连接bmp_read和sd_card_top。

### 4.71 [src/user_source/hdl_source/SD/sd_card_cmd.v](../projects/hdmi_multimedia/rtl/storage/sd_card_cmd.v)

**参与状态：** 当前使用，写分支未启用。

**模块：** `sd_card_cmd`。

**实现方式：** 启动先在CS高时发送11个FF字节提供至少74个时钟；命令前再发FF，然后按MSB顺序发送命令号/参数/CRC共6字节，并发FF轮询R1。匹配cmd_r1后读附加响应；块读等FE token，读取512数据字节和2个CRC字节，只给前512字节block_read_valid。CRC字节被消费但未完整校验。写分支输出FE、512字节、CRC填充，检查数据响应及busy结束。

**连接关系：** 上层sec_read_write决定要发什么命令；下层spi_master每次完成一个字节并给spi_wr_ack。nCS_ctrl在此生成，不是由上层文件解析器直接控制。

### 4.72 [src/user_source/hdl_source/SD/sd_card_sec_read_write.v](../projects/hdmi_multimedia/rtl/storage/sd_card_sec_read_write.v)

**参与状态：** 当前使用。

**模块：** `sd_card_sec_read_write`。

**实现方式：** 状态机执行CMD0→CMD8（额外读4字节）→CMD55/ACMD41；ACMD41成功后置sd_init_done并换高速分频。空闲按请求锁存扇区地址，读发CMD17再等待块结束，写分支发CMD24。S_CMD16保留但当前ACMD41成功直接进入读写等待；按高容量卡块地址工作，没有完整CMD58分类。

**连接关系：** sd_card_top内部连接sd_card_cmd。向上暴露初始化完成、扇区字节valid/end；读取失败的上层超时由files处理，卡初始化本身可能一直等待。

### 4.73 [src/user_source/hdl_source/SD/sd_card_top.v](../projects/hdmi_multimedia/rtl/storage/sd_card_top.v)

**参与状态：** 当前使用。

**模块：** `sd_card_top`。

**实现方式：** 封装sd_card_sec_read_write、sd_card_cmd与spi_master，用导线连接扇区接口、48bit命令、块请求及字节收发接口。SPI固定CPOL=1、CPHA=1。不是在这里解析FAT或BMP。

**连接关系：** top实例card，上层files只看到扇区接口；底层四根SPI信号接TF。写请求在top绑0。

### 4.74 [src/user_source/hdl_source/SD/sdram.v](../projects/hdmi_multimedia/rtl/framebuffer/sdram.v)

**参与状态：** 当前使用的SDRAM封装。

**模块：** `sdram`。

**实现方式：** include global_def，实例化sdr_as_ram并启用自动刷新，App_ref_req绑0。将控制器RAS/CAS/WE、bank、row、DM、DQ接EG_PHY_SDRAM_2M_32特殊原语；CS有效、CKE常开。隐藏了实际内存PAD，顶层无需外部SDRAM端口。

**连接关系：** frames的App_*接此模块；Sdr_init_done/ref_vld/busy/rd_en/dout回frames。与IP/sdram.v存在同名模块，当前显式清单选择本文件，不能两份一起编译。

### 4.75 [src/user_source/hdl_source/SD/seg_decoder.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/SD/seg_decoder.v)

**参与状态：** 脚本输入，当前不使用。

**模块：** `seg_decoder`。

**实现方式：** 组合case把4bit十六进制0～F映射为低有效7段码；默认全灭。无时钟、无数字转换计数器。

**连接关系：** 旧播放器把状态码接bin_data，段码给seg_scan；当前top用8个LED而非数码管。

### 4.76 [src/user_source/hdl_source/SD/seg_scan.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/SD/seg_scan.v)

**参与状态：** 脚本输入，当前不使用。

**模块：** `seg_scan`。

**实现方式：** 计数达到CLK_FREQ/(SCAN_FREQ*6)-1切到下一位，scan_sel循环0～5；每拍根据位号输出一位低有效片选和对应8bit段码，完成六位动态复用。

**连接关系：** 旧top_tf_hdmi_audio连接seg_decoder；当前top无seg_sel/seg_data端口。

### 4.77 [src/user_source/hdl_source/SD/spi_master.v](../projects/hdmi_multimedia/rtl/storage/spi_master.v)

**参与状态：** 当前使用。

**模块：** `spi_master`。

**实现方式：** IDLE锁存data_in；DCLK_IDLE计分频，DCLK_EDGE翻转时钟并按CPHA选择移位/采样，16个边沿后进入LAST_HALF_CYCLE，再ACK和ACK_WAIT。MOSI取移位寄存器最高位，MISO逐bit移入。末尾半周期与ACK等待避免第8位和下一个字节衔接错误。实际SCK=clk/[2*(div+2)]。

**连接关系：** 由sd_card_cmd驱动wr_req/data_in；data_out/wr_ack返回命令层。25MHz、div0时6.25MHz，mode3；没有FAT概念。

### 4.78 [src/user_source/hdl_source/SD/video_define.v](../projects/hdmi_multimedia/rtl/video/video_define.v)

**参与状态：** 当前include头文件。

**实现方式：** 用宏选择视频模式，列出分辨率及前肩/同步/后肩/极性常量；当前启用VIDEO_640_480。不是独立module，不需要实例化。

**连接关系：** color_bar通过include读取，构建显式源码表可以不单列它，但文件必须存在。宏改动会改变时序，必须同步HDMI核心参数与时钟。

### 4.79 [src/user_source/hdl_source/SD/video_delay.v](../projects/hdmi_multimedia/rtl/video/video_delay.v)

**参与状态：** 当前使用。

**模块：** `video_delay`。

**实现方式：** HS/VS/DE经21bit移位流水；read_en取de_d[18]启动FIFO读取，de_d[19]时锁存read_data，hs_r/vs_r/de_r取第20级；空白区RGB清0。把FIFO读取延迟与同步信号对齐。

**连接关系：** timing给同步；frames给read_data[31:8]。结果hs/vs/de/rgb送视频流转换器。不要随意删流水级，否则首列或行位置可能错位。

### 4.80 [src/user_source/hdl_source/SD/video_timing_data.v](../projects/hdmi_multimedia/rtl/video/video_timing_data.v)

**参与状态：** 当前使用。

**模块：** `video_timing_data`。

**实现方式：** 实例化color_bar并将HS/VS/DE打两拍。检测原视频VS下降沿时置read_req，保持到read_req_ack到来才撤销，而不是仅发一个像素周期窄脉冲。

**连接关系：** top的timing生成hs0/vs0/de0送commit和video_delay；read_req经top再延迟3周期后送frames，ACK从内存域同步返回。

### 4.81 [src/user_source/hdl_source/startup_pulse.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/startup_pulse.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `startup_pulse`。

**实现方式：** 复位后计到CNT_MAX-1发一个时钟脉冲，S_done锁住直到下次复位。

**连接关系：** 旧top用于上电启动EDID；虽在脚本输入中，当前top的EDID恒0，未实例化。

### 4.82 [src/user_source/hdl_source/test/design_top_i2s_test_pll.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/test/design_top_i2s_test_pll.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `design_top_i2s_test_single_pll_fix64`。

**实现方式：** 旧实验总装：PLL_HDMI_AUDIO→I2S测试音→接收→ACR→HDMI/PHY，按键去抖触发EDID，另有测试视频源。视频源与HDMI核心参数并不完全一致，不能直接当当前基线运行。

**连接关系：** 不是当前.al顶层，也不在脚本显式输入；M0无DDC连接，不照搬其DDC端口。

### 4.83 [src/user_source/hdl_source/test/i2s_test_tone_gen_pll.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/test/i2s_test_tone_gen_pll.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `i2s_test_tone_gen_single_pll_fix64`。

**实现方式：** mclk分频驱动BCLK，128bit帧分左右各64bit时隙，每帧装±2000000的24bit样本及40bit零；tone_cnt按半周期选择符号，目标1kHz方波。SAMPLE_RATE/TONE_HZ决定相位计数，不自动校准MCLK。

**连接关系：** 旧test/design_top_i2s_test_pll.v调用；当前m0_audio生成正弦且不需音频PLL。

### 4.84 [src/user_source/hdl_source/top_tf_hdmi_audio.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/top_tf_hdmi_audio.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `top`。

**实现方式：** 旧top整合物理扇区BMP扫描、数码管、SDRAM、I2S音阶、接收、ACR、EDID、HDMI。使用旧独立key1/key2及额外音频PLL，控制频率参数保留100MHz背景。

**连接关系：** 与rtl/m0_top.v同名top，未列入当前工程源码输入；若把整个目录所有.v全加入会产生重复top。应只使用正式.al和source_manifest。

### 4.85 [src/user_source/hdl_source/video_rgb_to_axis_640x480.v](../projects/hdmi_multimedia/rtl/video/video_rgb_to_axis_640x480.v)

**参与状态：** 当前使用。

**模块：** `video_rgb_to_axis_640x480`。

**实现方式：** I_de为有效区指示，寄存RGB/valid；行内计数器用于末像素TLAST，帧状态用于第一个有效像素SOF/user，VS变化重新准备帧标志。非阻塞赋值使用上一拍计数，所以判断638对应实际第640个像素，不能机械改为639。没有ready输入和可停顿缓存。

**连接关系：** 输入来自video_delay和display_valid黑屏门控；data/valid/user/last接HDMI核心。IP ready在top未用于暂停本模块。

### 4.86 [src/user_source/hdl_source/video_source_test.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/hdl_source/video_source_test.v)

**参与状态：** 保留旧例程；当前top不使用。

**模块：** `video_source_test`。

**实现方式：** 通过行列计数、触发使能生成测试视频user/valid/last；RGB主要为蓝色递增数据，默认时序1920×1080，非当前640×480。I_video_ready虽然有端口，未用于弹性停顿。

**连接关系：** 旧音频/HDMI实验可连接它；当前top使用SDRAM图片和video_rgb_to_axis。

### 4.87 [src/user_source/ip_source/pll.ipc](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/ip_source/pll.ipc)

**参与状态：** 其他器件平台保留，当前不使用。

**实现方式：** 这是PH1平台的PLL生成配置XML，与当前EG4器件原语不同。

**连接关系：** 不要因同名pll就替换EG4 sys_pll/video_pll；当前显式清单不引用。

### 4.88 [src/user_source/ip_source/pll.v](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/ip_source/pll.v)

**参与状态：** 其他器件平台保留，当前不使用。

**模块：** `pll`。

**实现方式：** 这是PH1平台的PLL原语封装，使用PH1_PHY_PLL和PH1_LOGIC_BUFG，与当前EG4器件原语不同。

**连接关系：** 不要因同名pll就替换EG4 sys_pll/video_pll；当前显式清单不引用。

### 4.89 [src/user_source/ip_source/pll.vhd](../reference/04_示例工程与实验/A/7_lab_ex_2026_nosoft/lab_ex5_i2s/src/user_source/ip_source/pll.vhd)

**参与状态：** 其他器件平台保留，当前不使用。

**实现方式：** 这是PH1平台的PLLVHDL原语封装，与当前EG4器件原语不同。

**连接关系：** 不要因同名pll就替换EG4 sys_pll/video_pll；当前显式清单不引用。

### 4.90 [tb/tb_audio_video.sv](../projects/hdmi_multimedia/tb/tb_audio_video.sv)

**参与状态：** 只用于仿真，不综合。

**模块：** `tb_audio_video`。

**实现方式：** 用25MHz等效时钟运行250000周期（10ms），检查480个采样和10个ACR脉冲，对应平均48kHz；检查采样间隔为520/521周期。构造三条640有效像素行，检查1920个有效像素、3次TLAST和1次SOF；本测试未断言逐像素RGB数值。

**连接关系：** 实例化m0_audio与video_rgb_to_axis；只验证本模块接口，不含HDMI加密发送器。

### 4.91 [tb/tb_commit.sv](../projects/hdmi_multimedia/tb/tb_commit.sv)

**参与状态：** 只用于仿真，不综合。

**模块：** `tb_commit`。

**实现方式：** 在不同VS相位发toggle请求及稳定buffer，检查帧边界以前不变、VS下降沿提交并应答。

**连接关系：** 直接测试m0_frame_commit，不包含真实SDRAM读写。

### 4.92 [tb/tb_control.sv](../projects/hdmi_multimedia/tb/tb_control.sv)

**参与状态：** 只用于仿真，不综合。

**模块：** `tb_control`。

**实现方式：** 用缩短参数/模拟完成事件驱动状态机，检查source与memory完成条件、buffer所有权、ACK、抖动按键、切图、自动轮播和错误复位。

**连接关系：** 实例化m0_player_control及其去抖依赖，代替真实files/frames/commit产生握手。

### 4.93 [tb/tb_fat32.sv](../projects/hdmi_multimedia/tb/tb_fat32.sv)

**参与状态：** 只用于仿真，不综合。

**模块：** `tb_fat32`, `tb_fat32_mbr`, `tb_fat32_bad_bpb`, `tb_fat32_bad_bmp`, `tb_fat32_short_sector`, `tb_fat32_timeout`, `tb_fat32_short_chain`。

**实现方式：** make_block根据LBA构造BPB、MBR、目录、FAT和BMP扇区；用奇数簇3/5/7模拟碎片，像素固定B12/G34/R56，随机式周期背压，ACK撤销后额外保持5拍。合法案例检查全部307200像素及ACK清FIFO期不能送像素；TEST_CASE1～6覆盖MBR、坏BPB、坏BMP、短扇区、无响应超时、短簇链，文件含7个测试顶层。

**连接关系：** 直接连接m0_fat32_bmp扇区口，不用真实SD SPI卡。7项加前4个文件共11项，自检失败用$fatal，成功用PASS。

### 4.94 [tb/tb_spi.sv](../projects/hdmi_multimedia/tb/tb_spi.sv)

**参与状态：** 只用于仿真，不综合。

**模块：** `tb_spi`。

**实现方式：** 模拟SPI从设备按mode3回数据，设置60ns响应延迟，检查MOSI/MISO、字节ACK及实际6.25MHz时钟。

**连接关系：** 直接测试spi_master，没有完整卡初始化/FAT端到端仿真。

## 5. 如何用这份说明定位问题

| 现象 | 先查看的模块/接口 | 定位重点 |
|---|---|---|
| 卡一直没初始化 | sd_card_sec_read_write/cmd/spi_master | CMD响应、mode3、引脚、电平，初始化等待无完整看门狗 |
| 卡就绪但无图片 | m0_fat32_bmp | 分区类型、BPB、根目录BMP及错误码，不是扫描整张128GB卡 |
| 图片上下颠倒 | frame_fifo_write | WRITE_V_FLIP、行末地址减1279、正高度BMP |
| 红蓝交换 | FILE_DATA组件组合、SDRAM格式 | BGR→RGB、read_data[31:8]，不要只改HDMI通道 |
| 缺首列/错行 | WRITE_RELEASE/video_delay/读FIFO | ACK撤销期、出队与同步流水对齐 |
| 切图撕裂/半张 | control/frame_commit | 两种完成均收到、稳定载荷、VS提交与缓冲所有权 |
| 没声音 | m0_audio/display_valid/PWM电路 | 首帧是否提交、采样valid、设备HDMI音频能力、F3线路 |
| 同名模块冲突 | .al/source_manifest | 旧top、两份sdram、其他IP误加入，不要全目录编译 |
| GUI能开但脚本不通过 | prepare_workspace与显式清单 | include根路径、依赖、工具位置、完成标记 |

## 6. 代码解释与验证结论的边界

重新搬运后46项.al文件引用存在、96个来源/资产文件哈希核对，临时原生工程在TD中打开并Ctrl+S保存成功，11项非加密自检重新PASS。这些事实见[初始版本验证说明](../projects/hdmi_multimedia/docs/VALIDATION.md)。本轮文档编写不重新综合/布局布线，也不下载硬件。

当前使用的34个显式Verilog输入与GUI的旧保留条目不同；include头、加密依赖和生成IP要结合工具分析。无实例的模块通常不会进入最终逻辑，但保留源码不保证直接成为可运行独立工程。

加密HDMI/SDRAM端到端仿真、外部IO完整时序闭合、HDMI音频具体设备记录仍有边界；Flash、OSD、淡入淡出和频谱尚未完成。当前固定1kHz测试音没有TF音乐解码。已测试bit与原版一致，不因文档覆盖全部源码就扩大功能声明。

## 7. 阅读路线与维护

初学先读m0_top→m0_player_control→m0_fat32_bmp→frame_read_write及读写调度→video_delay/axis→m0_audio。再读SPI底层和原语FIFO/PLL，最后看旧例程和主机脚本。没有必要先理解所有生成代码再开始看应用状态机。

完整功能、引脚和比赛完成情况见[第08篇](08_m0_player源码实现与项目完成情况.md)，日常操作见[USAGE](../projects/hdmi_multimedia/docs/USAGE.md)，原生目录见[工程README](../projects/hdmi_multimedia/README.md)。源码清单增加、恢复新IP或启用旧模块时，应同时更新本文件的参与状态及连接树。

> 2026-10-09清理说明：本文的候选/备份路径为历史记录，相关临时产物已删除；可复用源码链接优先指向当前正式工程或reference。功能说明不因清理扩大验收结论。
