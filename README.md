# EG4S20 HDMI 多媒体播放器工作区

板卡参赛口径：用户于2026-10-09确认已向赛事方核实，**大拇指EG4S20核心板＋M0底板可以用于本赛题**。

本项目使用大拇指 EG4S20 核心板＋M0 底板，实现纯 FPGA HDMI 多媒体播放器。当前正式工程为用户确认的**立方体向左旋转发布版（2026-10-09）**，支持PHOTO目录、四拍安全读取和运动速度优化；WAV、菜单、字幕、FFT及Flash仍待开发。原V1.0镜像保留。

**新开发者先读：[开发者快速上手与工作区指南](explain/13_开发者快速上手与工作区指南.md)。** 该文完整覆盖硬件、目录、TD 工程、发布 bit、运行/构建/仿真、源码连接、最终功能、开发分工与验收规则。

| 内容 | 入口 |
|---|---|
| 正式工程和素材 | [projects/README.md](projects/README.md) |
| TD 工程，顶层 top | [m0_player.al](projects/hdmi_multimedia/project/m0_player.al) |
| 当前已确认的立方体镜像 | [m0_player.bit](projects/hdmi_multimedia/release/cube/player/m0_player.bit) |
| 正式迁移验证 | [VALIDATION.md](projects/hdmi_multimedia/docs/VALIDATION.md) |
| 最终需求基线 | [V1.1 功能清单](explain/11_HDMI多媒体播放器最终功能清单.md) |
| 官方赛题原文与逐项解析 | [选题一完整解析](explain/15_安路赛道选题一赛题原文与完整解析.md) |
| 全部讲解文档 | [explain/README.md](explain/README.md) |
| 当前硬件参考 | [reference/README.md](reference/README.md) |
| 开发与操作规则 | [AGENTS.md](AGENTS.md) |
| Git 提交与 GitHub 推送 | [Git 与 GitHub 协作说明](explain/14_Git与GitHub协作说明.md) |

正式目录已由 `codes/` 更名为 `projects/`。新开发及构建在 `temp/`，按批准范围发布到 `projects/`。当前发布版优先使用PHOTO目录、最多4张BMP；MUSIC/TEXT尚未实现。正式脚本构建副本为temp/m0_player_release_work。
