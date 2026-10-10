# 正式工程目录

正式 FPGA 工程为 **m0_player 立方体向左旋转发布版（2026-10-09）**，目标为大拇指EG4S20核心板＋M0底板，EG4S20BG256。原V1.0镜像仍保留。

| 目录 | 职责与入口 |
|---|---|
| [hdmi_multimedia/](hdmi_multimedia/README.md) | FPGA 源码、TD 工程、已确认的发布 bit 与使用说明 |
| [tf_test_media/](tf_test_media/README.md) | 8 个 WAV、8 个 TXT、生成及打包脚本、校验清单；用于扩展功能测试 |

测试素材可直接下载 [TF_TEST_MEDIA.zip](tf_test_media/TF_TEST_MEDIA.zip)。素材包不属于综合输入，当前固件尚不支持 WAV/TXT 播放。完整迁移说明见[发布验证说明](hdmi_multimedia/docs/VALIDATION.md)。

- [工程README](hdmi_multimedia/README.md)：职责目录、构建及验证入口。
- [TD工程](hdmi_multimedia/project/m0_player.al)：顶层top。
- [当前用户确认的立方体比特流](hdmi_multimedia/release/cube/player/m0_player.bit)。
- [使用说明](hdmi_multimedia/docs/USAGE.md)。
- [当前发布验证说明](hdmi_multimedia/docs/VALIDATION.md)。


构建输出使用temp/m0_player_release_work，Flash尚未固化。第11篇V1.1为最终需求版本，不表示当前所有目标均已实现；旧初始版验证见docs/VALIDATION_V1.0.md。
