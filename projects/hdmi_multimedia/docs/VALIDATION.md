# 初始版本 V1.0 验证说明

工程入口project/m0_player.al，顶层top，EG4S20BG256。用户已确认基础功能上板成功。当前版本为后续扩展开发基线。

| 项目 | 结果与范围 |
|---|---|
| 非加密RTL行为自检 | 历史11项PASS，保留tb和[原始日志](validation/sim_run.log) |
| 发布综合/实现 | 完成，LUT12414/19600、REG7967/19600、BRAM18/64、DSP0 |
| 发布时序 | Setup WNS1.808ns、Hold WNS0.003ns，见[发布报告](../release/fixed/player/m0_player_phy.ts) |
| 发布bit | 用户确认成功；SHA256为94f2cc7c2be8f6d0e0874de82174b30f176c1a39d09146f557c0ac6c01428cb9 |
| 当前基础功能 | 根目录最多4张BMP、切图、轮播、HDMI/PWM测试音 |
| 加密IP端到端仿真 | 未完成，历史XSim密钥不匹配 |
| 外部IO完整时序 | 尚未完整闭合，不以内部WNS代替外部IO验收 |
| HDMI音频 | 专门实测设备条件尚未记录，模拟输出不代替HDMI验收 |
| 扩展/Flash | WAV、菜单、字幕、FFT、卡片转场和Flash固化未完成 |

本次仅整理初始版本文档，不重新综合或上板。保留[综合日志](validation/fixed/gui_synthesis.log)、[实现日志](validation/fixed/gui_implementation.log)和[SDRAM PAD核查](validation/sdram_pad_audit.txt)。原日志是生成时的证据，可能保留旧路径。工程版本V1.0与最终需求清单V1.1是两个独立编号。
