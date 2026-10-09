# 候选验证记录（2026-10-08）

器件EG4S20BG256；top/top_diag；TD6.2.168116；XSim2023.2。source和所有产物均在temp。原始资料及projects未修改。

## 结果

| 阶段 | 结果 |
|---|---|
| M0引脚核查 | 已对照底板原理图、核心板手册与底板例程ADC |
| 非加密RTL行为自检 | 11项PASS，详见sim_run.log |
| player综合/实现/bitgen | 完成；setup +1.808ns、hold +0.003ns，无已报告违例；STA覆盖99.85% |
| diagnostic综合/实现/bitgen | 完成；setup +5.838ns、hold +0.011ns；覆盖99.75% |
| 资源player | LUT12356/19600，寄存器7964/19600，BRAM18/64，DSP0 |
| 资源diagnostic | LUT1684/19600，寄存器1569/19600，BRAM14/64，DSP0 |
| SDRAM PAD映射 | 32个DQ均输入FF，ipclk为mem_clk，见sdram_pad_audit.txt |
| FPGA构建输入一致性 | 最终两镜像输入SHA256一致；见delivery_receipt.json |
| 加密IP端到端仿真 | 未执行，XSim密钥不匹配 |
| 外部IO时序闭合 | 不完整；SPI MISO预算未获STA有效端点证据，异步开关/键盘及模拟接口待实测 |
| 上板、Flash、TF写入 | 未执行 |

测试涵盖合法碎片BMP完整像素/背压、MBR、BPB拒绝、BMP尺寸拒绝、短扇区、超时、提前结束簇链、采样率、行尾、帧边界、播放器所有权和按键/轮播/错误复位、SPI mode3与60ns响应延迟。测试数据是构造扇区，不是128GB实卡。

## 时钟与CDC

输入50MHz，系统PLL提供25MHz控制/40MHzSDRAM和180°移相；视频PLL25MHz像素/125MHz串化，派生时钟参与时序。没有全局false_path或错误exclusive组。写入应答在SD域两级同步，读取应答在像素域两级同步；帧完成与提交使用toggle握手，缓冲载荷在应答前保持稳定；两个FIFO沿用厂商异步FIFO。

SDRAM时钟降频与刷新周期已同步修改；读取延迟仍沿用厂商流程，须用上下角标/色条实测。读请求延迟3个像素周期，使缓冲提交先于内存请求；写入等待ACK撤销，避免在FIFO清零期间丢首像素。

## IO约束限制和工具问题

SPI mode3高速SCK实际6.25MHz，最短半周期80ns。参考SDSDv17.pdf p37最慢识别输出延迟50ns，预留10ns时钟与板线预算，剩20ns输入预算。实际卡型号未知，这只是试验预算。60ns行为自检通过。

TD虚拟时钟输入延迟流程崩溃，失败日志保存在io_constraint_failed；改用max_delay后，最终exception报告未列出该路径，不能认定IO约束生效。io_timing.tcl已改为明确输出未验证标记；这一脚本修订不改变RTL/引脚/SDC或已生成镜像。最终构建日志仍保留当时尝试，避免丢失证据。

综合SYN-5011读数据寄存器clk警告的具体对象已在PAD映射核查，不能把中间警告直接理解为实际没有采样时钟；也没有删除警告或声称全工程零警告。

旧build.tcl是前期project-mode失败尝试，已标为历史，使用run_build.ps1/build_direct.tcl。TD会在Tcl失败时仍退出0，wrapper强制检查完成标记及setup/hold；audit_delivery.py独立检查11项PASS、源hash及镜像hash。

## 下一步

先诊断镜像验证HDMI固定图和PWM声音，再完整候选验证TF初始化、SDRAM、方向/颜色、切图/轮播及HDMI音频。不固化Flash，直到实测与剩余IO问题得到证据。比赛扩展OSD/淡入淡出/频谱未包含在本基础候选。
