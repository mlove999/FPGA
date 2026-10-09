# EG4S20 HDMI 多媒体播放器工作区

板卡参赛口径：用户于2026-10-09确认已向赛事方核实，**大拇指EG4S20核心板＋M0底板可以用于本赛题**。

本项目使用大拇指 EG4S20 核心板＋M0 底板，实现纯 FPGA HDMI 多媒体播放器。当前工程作为**初始版本 V1.0**，已由用户确认基础功能上板成功；WAV、菜单、字幕、FFT、卡片转场及 Flash 固化仍待开发。

**新开发者先读：[开发者快速上手与工作区指南](explain/13_开发者快速上手与工作区指南.md)。** 该文完整覆盖硬件、目录、TD 工程、发布 bit、运行/构建/仿真、源码连接、最终功能、开发分工与验收规则。

| 内容 | 入口 |
|---|---|
| 正式工程和素材 | [projects/README.md](projects/README.md) |
| TD 工程，顶层 top | [m0_player.al](projects/hdmi_multimedia/project/m0_player.al) |
| 已确认的基础镜像 | [m0_player.bit](projects/hdmi_multimedia/release/fixed/player/m0_player.bit) |
| 最终需求基线 | [V1.1 功能清单](explain/11_HDMI多媒体播放器最终功能清单.md) |
| 官方赛题原文与逐项解析 | [选题一完整解析](explain/15_安路赛道选题一赛题原文与完整解析.md) |
| 全部讲解文档 | [explain/README.md](explain/README.md) |
| 当前硬件参考 | [reference/README.md](reference/README.md) |
| 开发与操作规则 | [AGENTS.md](AGENTS.md) |
| Git 提交与 GitHub 推送 | [Git 与 GitHub 协作说明](explain/14_Git与GitHub协作说明.md) |

正式目录已由 `codes/` 更名为 `projects/`。新开发及构建在 `temp/`，按批准范围发布到 `projects/`。当前基础固件用 TF 根目录最多四张 BMP；最终目标使用 PHOTO/MUSIC/TEXT 分类目录，不要混淆两版布局。
