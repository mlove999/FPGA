# m0_player项目结构优化方案

日期：2026-10-08。结构重构fixed版本已获用户批准并迁移到projects/hdmi_multimedia；旧正式工程已移出projects并备份到temp。

最新修复入口：[temp/m0_player_fixed/README.md](../projects/hdmi_multimedia/README.md)。TD入口：[project/m0_player.al](../projects/hdmi_multimedia/project/m0_player.al)。此前m0_player_structured在GUI中发生诊断父模块和自动排除问题，最新修复独立建立工程，避免旧窗口保存覆盖修复；见[初始版本验证说明](../projects/hdmi_multimedia/docs/VALIDATION.md)。

## 结构与边界

应用源码按责任进入`rtl/top、control、input、storage、framebuffer、video、audio、common`；厂家IP进入`ip`，引脚与时序进入`constraints`，TD工程配置进入`project`。自检、脚本、图片和发布镜像各有独立目录。

本轮从旧`sd_card_bmp.v`中独立提取`key_press_debounce`，从`m0_top.v`独立提取`top_diag`，不改模块内容。当前清单不再编译旧BMP播放器、数码管和无用startup_pulse。其余旧实验源码移出候选，但仍保留在正式原工程和原始候选中。

当前播放器显式编译31个Verilog文件；GUI另列2个include头。部分旧IP配置与实际Verilog参数不一致，因此工程直接使用实用Verilog，保留伴生配置供核查，不重新生成IP。

这轮改善目录和依赖职责，不将所有大状态机强拆。FAT32/BMP仍在一个文件中，PCM/PWM仍同源，顶层仍承担板级集成；后续扩展需要独立复用时再拆分并验证。

## 阅读与验证

- [设计说明、连接图与同步范围](../projects/hdmi_multimedia/docs/STRUCTURE.md)
- [初始版本验证说明](../projects/hdmi_multimedia/docs/VALIDATION.md)
- [初始版本验证说明](../projects/hdmi_multimedia/docs/VALIDATION.md)
- [本轮验证记录](../projects/hdmi_multimedia/docs/VALIDATION.md)

第08/09篇继续解释尚未替换的正式工程；批准同步时才更新它们的源码链接。构建输出在temp，原发布镜像保持不变；本轮不执行上板、Flash或TF写入。

> 2026-10-09清理说明：本文的候选/备份路径为历史记录，相关临时产物已删除；可复用源码链接优先指向当前正式工程或reference。功能说明不因清理扩大验收结论。
