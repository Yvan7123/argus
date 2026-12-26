# Argus 交付进度

> 绝对路径：`/Users/mac/Documents/ChatGPT/app-manager/PROGRESS.md`  
> 核对：2026-12-26 23:08 — 已发布第一个版本 **v1.5.0**

说明：每项开工或完工后更新本文件。

## 已完成

- [x] 原生三栏、更新角标、搜索（仅应用区）、桌面图标、显示名 **Argus**
- [x] 内存 RSS（列表 + 检查器懒加载）
- [x] 右侧详情：未选中时整栏收起；点选应用 / 推荐 / 工具 / 记录后才展开（build 12）
  - 切换分区会清掉上一栏的选中
  - 详情栏右上角 `xmark` 关闭详情
  - 概览点最近操作会进入记录并展开该条详情
- [x] 推荐 + `latestRelease` + 下载 / cask 确认
- [x] 选择与启动分离：单击行仅 `inspector` 选中
- [x] **列表运行态控件（build 11）**
  - 未运行：`arrow.up.forward.app` 图标按钮，`accessibilityLabel`「打开」
  - 已运行：文案「已打开」+ `xmark.circle` 退出（`terminate()`，仅用户点图标）
  - 态来源：`RunningAppsObserver`（`NSWorkspace` 启动/退出通知 + bundle 路径匹配）
- [x] 侧栏左下 `gearshape` 与状态同一行 → `SettingsView`（自动扫描间隔）
- [x] 卡顿优化：`AppIconCache`、后台全量 `refreshMemory`、`refreshMemory(forAppPath:)` 单应用
- [x] 测试 **33/33**；构建安装 **dist/Argus.app** → `~/Applications/Argus.app`（build 12）

## 性能实测（build 11，2026-12-26）

环境：本机 `swift test` + release 安装包；**未保留可运行的旧版二进制**，下列「优化前」为根据历史实现推断，非同机 A/B。

| 指标 | 当前 build 11 | 优化前（推断） |
|------|----------------|----------------|
| 进程出现（`open` → `AppShelf` PID） | **~0.15 s** | 未复测旧包 |
| 启动后 RSS（bootstrap 约 10s 后） | **~151 MB** | 未复测；推断曾随主线程全量 RSS 尖刺 |
| 空闲 30s（6×/5s 采样）RSS | **145–151 MB 平稳**，无持续上涨 | — |
| 空闲 CPU | **~0%** 各采样 | 推断曾在扫描时主线程占用更高 |
| 点击→详情延迟 | **未仪器化**；点击路径仅 `List` 选中 + `AppInspector` 展示，`refreshMemory(forAppPath:)` 在 `.task` 异步，**无**同步 `icon(forFile:)` / 全量 RSS | 推断：每行同步图标 + 选中触发整表重算 + 主线程全量 `proc_pidinfo` 更严重 |

结论：当前空闲内存/CPU 正常，30s 内未见泄漏迹象；**未再改代码**（已满足合理范围）。

验证说明：性能采样期间 **未点击** 列表「退出」，未退出用户其他应用。

## 发布

- [x] GitHub 第一个版本 **v1.5.0**：https://github.com/Yvan7123/argus/releases/tag/v1.5.0
  - 安装包 `Argus-1.5.0.zip`
  - 记录：`CHANGELOG.md`

## 进行中

- [ ] 本机目视：运行态图标切换、打开/退出（建议只用自备测试 app）
- [ ] 推荐 GitHub 限流时的「最新版本」展示
- [ ] 更新分区当前 0 条，未能点选一条更新项验收详情（与应用列表共用同一套选中逻辑）

## 搁置

- [ ] 认证密码（Keychain）
- [ ] 默认允许设置 — 已取消

## 将要做

- [ ] 目视验收后勾选上节剩余项

## build 12 目视（2026-12-26）

已安装并打开 `~/Applications/Argus.app`。未点击任何应用的打开 / 退出，未下载推荐，未改 nvm / Java。

- 应用 / 推荐 / 开发环境 / 记录 / 概览 / 更新：未选中时右侧无详情栏
- 点选「迷你空管 Mini Airways」、推荐 Ice、工具 Git、一条扫描记录：右侧出现对应详情
- 详情栏 `xmark` 关闭后回到两栏
- 从推荐切到更新：Ice 详情收起
- 概览点最近一条「扫描应用」：进入记录并展开该条详情