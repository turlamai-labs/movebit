# MoveBit

> **0.1.0 —— 平台收窄后的版本线重启（2026-11-19）。** MoveBit 只提供 macOS + Windows（[issue #169](https://github.com/turlamai-labs/movebit/issues/169)）；版本线从 0.1.0 重新起算，重置前的全部发布退役为历史，不提供迁移路径。最新已发布版本请以 Releases 为准。

一款桌面健康提醒应用：喝水、起身、护眼三类提醒，由原创小角色**沐比（Mubi）**交付——到点时在角色停留位置旁显示邀请，平时安静陪伴。提醒以不抢键盘焦点、不阻断工作为目标，角色及其交互控件以外的透明区域保持鼠标穿透。一份 Racket 领域核心（唯一的提醒状态机）通过 [Rivet](https://github.com/turlamai-labs/rivet) 的类型化 RPC 驱动 Windows、macOS 上的第一方原生宿主。

[![release](https://img.shields.io/github/v/release/turlamai-labs/movebit)](https://github.com/turlamai-labs/movebit/releases/latest) ![platform](https://img.shields.io/badge/platform-macOS%20%7C%20Windows-lightgrey) ![built with](https://img.shields.io/badge/built%20with-Rivet-c15f3c) [![CI](https://github.com/turlamai-labs/movebit/actions/workflows/ci.yml/badge.svg)](https://github.com/turlamai-labs/movebit/actions/workflows/ci.yml) [![License](https://img.shields.io/badge/license-BUSL--1.1-blue)](LICENSE)

[English](README.md) · **中文**

## 开始使用

当前预览版免费，源码以 BUSL-1.1 提供（每个版本在其变更日转为 MIT）。当前聚焦沐比提醒的可靠性、可访问性、本地数据及原生更新质量，开发阶段不规划 Pro 收费功能或付费门禁。 提供 macOS、Windows 桌面预览；Linux 桌面支持已在 0.1.0 重启中退役（issue #169）。空闲检测依赖桌面会话；没有可靠空闲接口时，MoveBit 会回退为经过时间计时。

[安装、首次使用、隐私与备份恢复](docs/USER-GUIDE.zh-CN.md) · [English](docs/USER-GUIDE.md)

## 为什么做

很多提醒工具的问题不是"不会提醒"，而是提醒太容易被随手关掉。MoveBit 把下面几件事当成产品契约：

- **尽量统计活跃工作时长，而不是盲目累计墙上时间。** Windows、macOS 都有会话级空闲检测。桌面环境没有提供可靠接口时，MoveBit 会明确退化为自然时间，而不是猜一个假的空闲时间。
- **让提醒持续可见，但不接管屏幕。** 到点时沐比在身旁展示邀请，明确提供做到、部分完成、稍后与隐藏动作；摸摸只是陪伴，不记录健康完成。
- **对「点一下」的含义保持诚实。** 「做到了」是自我报告而非实测；沉默同样不会被记成完成——无人回应的邀请会一直留在屏幕上，新一轮提醒触发时会合并进同一份邀请（始终只有一只沐比，每种含义都保留），绝不替你悄悄结账。专注模式静默排队，结束后只送回一条有界汇总。
- **真的休息过，就不要马上再催。** 离开电脑达到阈值后回来，三个提醒周期都会从零开始，休息本身也不会被算进工作时长。
- **不只看今天，还要看到工作模式。** 主界面支持最近 7 天 / 30 天切换，并统计当前连续工作、今日/近 30 天最长连续工作、活跃日平均时长、最活跃的一天等指标。
- **每个桌面平台都同时提供原生安装器和便携压缩包。** Windows 有 MSI + 便携 ZIP，macOS 在 Apple silicon 和 Intel 上都有 DMG + 便携 ZIP。

## 架构

MoveBit 以 [Rivet](https://github.com/turlamai-labs/rivet) 重建：所有策略都在一份 Racket 领域核心里（`app/backend.rkt` + `racket/`），每个平台宿主只是一层薄薄的原生壳，负责渲染状态、转发用户操作，通过类型化 RPC（RVT1）与核心通信：

| 宿主 | 技术栈 | 目录 |
| --- | --- | --- |
| Windows | WinUI 3（C++/WinRT），内嵌 Racket CS | `windows/` |
| macOS | SwiftUI | `macos-host/` |

Racket 运行时静态链接进宿主——不依赖外部解释器、没有 .NET、没有 Electron。配置与历史文件的路径和格式在各宿主间完全一致（Windows 为 `%APPDATA%\movebit`，其余平台为系统应用数据目录），安装可以直接原地升级。

## 功能

- ⏱️ **活跃工作监测**：Windows `GetLastInputInfo`、macOS CoreGraphics
- 🐹 **提醒角色沐比**：角色身旁的邀请提供明确建议和操作按钮，支持读屏标签与减少动态效果；平时偶尔眨眼或做轻微动作，摸摸不算完成。
- 💧 **三条独立周期**：喝水、久坐、护眼各有间隔；多条同时到期合并为一条提醒，含义全部保留
- ✅ **诚实的提醒生命周期**：到期 → 待回应/已展示 → 明确完成或稍后；未回应的事项合并而不堆叠，沉默和隐藏不算完成。
- 🎯 **专注模式**：演示静默排队，结束后合并为一条有界汇总；托盘的做到 / 稍后 / 隐藏随时可触达
- 📊 **7 / 30 天历史**：可切换的活跃柱状图，最多保留 370 天历史
- 🧠 **工作模式洞察**：当前连续工作、今日/近期最长连续、活跃日平均、最活跃日
- 🌓 **中文 / English**：应用内切换，或跟随系统 UI 语言
- 🔁 **开机自启**：Windows 注册表 / macOS LaunchAgent，由后端统一管理
- ⏸️ **一键暂停一小时**：精确计算暂停到期
- 🔒 **单实例**：重复启动唤起已有实例，不会创建重复的调度器
- 📦 **原生 + 便携分发**：Windows MSI、macOS DMG、便携 ZIP

## 安装

从[产品页](https://movebit.jrtx.site/)下载——安装包经 `dl.jrtx.site` 中转，无法访问时回退到 [GitHub Releases](https://github.com/turlamai-labs/movebit/releases/latest)，发布说明也在那里：

| 平台 | 便携压缩包 | 安装器 |
| --- | --- | --- |
| macOS Apple silicon | `movebit-<version>-macos-arm64.zip` | `movebit-<version>-macos-arm64.dmg` |
| macOS Intel | `movebit-<version>-macos-x64.zip` | `movebit-<version>-macos-x64.dmg` |
| Windows x64 | `movebit-<version>-windows-x64.zip` | `movebit-<version>-windows-x64.msi` |
| Windows ARM64 | 经 Windows on ARM 的 x64 模拟运行 x64 构建 | — |

资产遵循统一的小写命名 `movebit-<version>-<os>-<arch>.<ext>`（例如 `movebit-0.1.0-macos-arm64.dmg`）。每个发布提供统一的 `SHA256SUMS` 与 Ed25519 签名的 `update-manifest.json`，不额外发布单文件校验侧车。

平台说明：

- **Windows** —— 日常使用运行 MSI 安装；便携 ZIP 解压到任意目录即可运行。ARM64 Windows 请使用 x64 资产（经模拟运行），暂无原生 ARM64 构建。
- **macOS** —— 打开 DMG 把应用拖进「应用程序」；便携 ZIP 包含同一应用。稳定版发布流水线要求 Developer ID 签名与公证，开发验收包仅采用 ad-hoc 签名、未经公证。

> Windows 构建可能缺少发布者代码签名并显示 SmartScreen 提示。核对发布来源与校验值，不要关闭系统级安全保护。

## 工作方式

三个独立周期在 30 秒的调度 tick 上推进：

- **久坐周期**只累计活跃工作时长。满 50 活跃分钟成为一条提醒——沐比起身邀请你拉伸。
- **喝水周期**独立运行——每 60 活跃分钟沐比举起小蓝杯。
- **护眼周期**独立运行——每 20 活跃分钟沐比闭上眼睛，建议你看向远处。

空闲达到离席阈值（默认 5 分钟）即冻结累计；回来后所有周期从零开始。系统睡眠这类超大的时钟跳变会被截断，避免唤醒后倾倒过期提醒。

每个到期 tick 合并为一条提醒，走过显式生命周期：`due → pending/displayed → acknowledged | snoozed`。「做到了」是自我报告（绝非实测）——必须通过明确的完成按钮或逐项确认提交；「稍后」把合并的全部种类按 10 个活跃分钟延后；「隐藏」不作任何声明。未回应的邀请持续等待，新一轮提醒会合并进未回应的邀请；专注、暂停或隐藏可以收起邀请。专注模式静默排队，结束后只送回一条有界汇总。

每日统计每隔几分钟写入历史存储，跨天归档，最多保留 370 天。

## 配置

设置与历史保存在本机 `movebit.sqlite3` 数据库中（Windows 为 `%APPDATA%\movebit`，macOS 为系统应用数据目录）。可选的跨设备共享通过独立目录交换带版本的设备/日期记录，不同步正在使用的数据库。参见[存储与同步契约](docs/STORAGE.md)和[备份指南](docs/USER-GUIDE.zh-CN.md#数据备份与恢复)。默认值就是产品本身：没有节奏要研究、没有分种类开关、也没有外观选项——均衡节奏（50/60/20）、一套角色形象加自由拖拽（和托盘「复位沐比」）已经覆盖一切。设置窗口只剩四项，后端会钳制数值并通过 config-changed 事件向各宿主重新广播：

| 设置 | 默认 |
| --- | --- |
| 提示音（每次提醒一声轻响） | 开 |
| 免打扰时段 | 关，22:00–07:00 |
| 开机自启 | 由系统登录项控制 |
| 语言 | auto（跟随系统）、zh / en |

自动检查更新位于「关于」页，默认开启。「现在不想被打扰」在托盘里，不在设置里：专注模式整体延后、暂停一小时静默、稍后延后单条提醒。磁盘配置带 `SchemaVersion` 标记（v5）；旧的磁盘格式会迁移，保留你的语言、免打扰、提示音与沐比位置；没有已知标记的外来文件一律回落默认值。

### 给 agent 用的命令行

`racket app/cli.rkt` 把同样的记录和设置开放给脚本与 AI agent：读 `history`、`config`、`paths`、`autostart`；写 `set-sound`、`set-language`、`set-quiet-hours`、`set-auto-update`、`set-data-dir`、`set-sync-dir`、`set-autostart`。结果为 JSON，`--help` 列出全部命令。通过命令行改的设置在 MoveBit 下次启动时生效。「做到了」「稍后」这类确认提醒的动作故意不做成命令：休息只有本人说了才算。

## 从源码构建

前置：[Racket CS](https://racket-lang.org)（9.x）、以 link 方式安装的 [rivet](https://github.com/turlamai-labs/rivet) CLI，以及对应宿主的工具链（Windows 需带 WinUI 的 Visual Studio，macOS 需 Xcode）。

```bash
git clone https://github.com/turlamai-labs/rivet.git ../rivet
raco pkg install --auto --no-docs --link ../rivet/rivet ../rivet/rivet-cli
raco pkg install --auto --no-docs db-lib

raco rivet doctor        # 工具链自检
raco test racket/        # 领域核心测试
raco rivet build         # 生成客户端、编译后端、构建本平台宿主
```

## 发布流程

1. 更新单一来源的 `VERSION` 文件；`scripts/check-release-version.sh` 校验 `VERSION == rivet.rktd`，发布 tag 也必须一致（如 `0.3.1` ↔ `v0.3.1`）。
2. 在 `CHANGELOG.md` 里加上对应版本的章节——发布流水线的 validate 任务会检查它。
3. 创建同仓库的 `release/vX.Y.Z` PR，同步生成的版本信息；CI、打包验收、实机验收与明确发布批准均满足后才可合入。
4. 版本流水线验证已合并 PR、批准、签名配置及精确 main 提交的 CI/验收，再创建 tag 并触发发布。发布自动化会构建 macOS DMG + 便携 ZIP（arm64/x64）与 Windows MSI + 便携 ZIP，共六个资产，生成 `SHA256SUMS` 与签名的 `update-manifest.json`；全部必需包成功后才创建唯一的 GitHub Release，发布说明取自 CHANGELOG 对应章节。

## 路线图

- [x] Windows 托盘图标与快捷操作（打开 / 暂停 / 退出）
- [x] 原生宿主的应用内签名清单更新：下载可取消、Windows MSI 经被动 msiexec 交接自更新、zip 换装带备份与回滚。
- [x] 取消、拒绝错误签名与回滚的测试级证据（`racket/tests/update-test.rkt`，CI 上运行）。
- [x] 全新起点基线已发布，签名更新 feed 已上线（每个发布附带 `update-manifest.json`）。
- [ ] 每种安装形态的实测 N→N+1 更新证据（更新器测试已证明机制本身；逐形态的真实更新记录仍未做）。
- [ ] Windows 发布者代码签名；macOS 稳定版继续要求签名与公证。
- [ ] Windows 手势动效的打包桌面实测调优（#56 D4）
- **不做移动端（iOS / iPadOS / Android）与 watchOS.** MoveBit 解决的是桌面办公时的长时间久坐；手机和平板的使用姿态是站着、走动、躺着，久坐问题不成立。产品定位就是桌面跨平台：macOS、Windows。

## 许可

[BUSL-1.1](LICENSE)
