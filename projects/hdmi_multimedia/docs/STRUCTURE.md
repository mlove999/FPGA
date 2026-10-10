# 当前源码与工程连接

当前为2026-10-09立方体发布版，合成依赖以scripts/source_manifest.json和project/m0_player.al为准。

```text
top (rtl/top/m0_top.v)
 ├─ 输入/控制：m0_keyboard、key_press_debounce、m0_player_control
 ├─ 存储：SPI/SD、m0_fat32_bmp（PHOTO优先）
 ├─ 提交：m0_cube_transition（帧边界角度、缓存所有权、ACK）
 ├─ 帧缓存：frame_read_write
 │   ├─ frame_fifo_write、厂家写FIFO
 │   └─ m0_cube_reader、m0_cube_geometry、4096深度厂家读FIFO
 ├─ 显示：video_timing_data、m0_photo_output、HDMI PHY/加密核
 └─ 音频：m0_audio（48kHz测试音、PWM）
```

m0_photo_output定义在video_delay.v中，控制FIFO有效像素；旧frame_fifo_read已经由m0_cube_reader取代并归档到迁移备份，不参与当前GUI或脚本。top_diag.v和m0_frame_commit.v是保留的独立诊断/旧提交模块，m0_frame_commit不参与当前播放器清单，top_diag不加入GUI层级。

四个include只引用工程内部headers。正式脚本自动创建temp/m0_player_release_work并重定位路径；.al的Source_Files使用相对路径，TOP_MODULE的LABEL/MODULE均为top。不复制候选project/log或旧运行数据库。

IP文件名沿用厂家生成名称，不等同于实际参数；读FIFO实际4096×32。当前使用Verilog文件而非.ipc/VHDL重新生成。32个HDL输入，GUI另含两个header和约束，实际引用总数35。

转场原理见explain第19篇，基础原理见08/09篇（历史V1.0），最新发布与迁移结果见docs/VALIDATION.md。
