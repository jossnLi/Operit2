# Operit2（个人再开发版）

> ⚠️ **非官方仓库声明**
> 本仓库是 [AAswordman/Operit2](https://github.com/AAswordman/Operit2) 的个人再开发副本，**不是官方仓库**，不代表官方项目及其维护者的立场。
> 官方源码、发布与支持请走 [AAswordman/Operit2](https://github.com/AAswordman/Operit2)；本仓库只承接本分支自身的改动与构建问题。
> 当前版本 `2.0.0+51`，处于 **Preview Release** 阶段。

---

## 这是什么

Operit2 是一个面向个人用户的开源跨设备 Agent：手机、桌面、云主机各自发挥所长，让对话、任务与上下文在一个「设备空间」里续接。

本仓库在这套架构之上做的是**产品化打磨**，不是重写内核：

- 保留 `CoreNode` / `Host` / `Space` / `Binding` 的原有模型，跨设备接力的边界没有改动；
- 改的是它「每天被使用的表面」——视觉系统、设置结构、聊天输入与消息定位、供应商账号与用量、打包发布；
- 目标是让 Preview 版本在日常使用里顺手：不靠主色区分状态、设置页不再一页一个样式、登录供应商不再只能贴 API Key。

## 与上游的关系（重要）

本仓库的代码来自上游源码快照，但**与上游 `main` 目前没有共同提交（`git merge-base` 为空）**，因此：

- 不能 `git merge` / `git rebase` 同步上游，也没有「领先几个提交」这种可直接换算的关系；
- 同步只能按文件人工比对，或把上游某个改动摘成独立补丁应用；
- 本仓库不合并上游 PR，也不在官方仓库开 issue 讨论本分支的行为；如某个改动值得上游吸收，会以独立补丁向上游提交，接受与否由上游决定。

## 这个分支改了什么

时间跨度 2026-11 至 2026-12，本分支作者提交 284 个；改动集中在 Flutter 客户端与 Rust Core 的接口层。

### 1. 视觉系统：去主色，改灰阶

- 用户气泡与输入栏去掉主题主色，消息配色改灰阶；错误与通知从填色块改为描边卡。
- 设备球、配对码单色化；评论行与头像单色化。
- 页面切换改为淡入过渡，主题在每个页面都生效，不再出现某页仍用旧皮肤的情况。
- 「玻璃表面」成为显式契约：壁纸下的磨砂与转场模糊保留在分组块上，设置页、关于页、包管理页统一遵守。

### 2. 设置页：整块分组布局

- 全局行为、数据与备份、工具与权限、角色与记忆、关于等页面改为整块分组（section card），不再一页几种排法。
- 内衬统一（例如工具与权限页左右内衬 28 → 16，内容与相邻设置页同宽）、卡片圆角统一、行节奏统一。
- 修掉一批具体缺陷：Toast 卡的 `IntrinsicHeight` 与 `LayoutBuilder` 冲突、图标与按钮贴卡片边缘、分组块误改白底、返回图标与全站尖括号不一致等。

### 3. 聊天界面

- Composer 输入框左轴对齐，思考等级选择迁到输入卡内；听写在草稿为空时占用发送位，听写图标与发送图标同尺寸。
- 待发队列并入 composer 卡片，不再单独占一层。
- 消息定位弹窗布局重写，上下表面色统一，顶部留白收紧。
- 思考能力不可用的模型不再显示思考档位（thinking chip 留在栏上但置灰）。
- 顶部通知卡去掉左侧装饰条，工具耗时显示在行尾，用量报告上移。

### 4. 供应商与账号体系（改动最集中的部分）

- 账号并入供应商：每家供应商实例一个账号，凭据二选一（API Key 或账号登录），API Key 池改为列表分组。
- 账号登录：Anthropic 账号登录、xAI loopback OAuth（修掉卡在 consent 页与 loopback 挂起，支持粘贴回调链接）、Gemini 用 Google 账号登录、Codex 授权并支持从供应商编辑页绑定回调端口。
- Codex 登录按供应商实例隔离，回调端口常驻；token 到期前自动续期，凭据读写统一走同一套存储。
- 账号行按真实状态路由（已登录/未登录/失效），登录入口从行内跳转改为弹出 sheet；首页如实显示账号状态。

### 5. 用量与余额

- 每个供应商详情页显示余额与用量数字，供应商详情统一「用量」区。
- 使用时间线补齐卡片边框与底色；工具耗时与用量报告对齐同一行节奏。

### 6. 会话与侧栏

- 未分组会话按标题模型命名与归档，侧栏不再是一堆「新对话」。

### 7. 构建与发布

- `.github/workflows/android-flutter-build.yml` 承担 Android Flutter 构建；配套 `tools/build_scripts/`、`tools/release/`、`tools/android-runtime/fetch_sources.ps1` 与图标替换工具（`tools/apply_icon_replacements.py`、manifest 清单）。
- 设计资产与交接文档：`design/model-ai-refresh/`（含 16 屏设计稿与预览页）、`docs/ui-redesign-handoff.md`、`docs/incremental-updates.md`。

### 改动分布（按文件数）

| 目录 | 触及文件数 | 说明 |
|---|---|---|
| `apps/flutter/app` | 1335 | 主要工作量：页面、组件、主题、i18n |
| `apps/flutter/packages` | 72 | 客户端内部包 |
| `core/crates/runtime` | 28 | 运行时接口配合 |
| `core/crates/provider` | 26 | 供应商与账号能力 |
| `plugins/packages/buildin` | 18 | 内置插件适配 |
| `.github/workflows` | 29 | Android 构建流水线 |
| `design/`、`docs/`、`tools/` | 40+ | 设计稿、交接文档、打包与图标工具 |

## 目录速览

```
apps/flutter/       Flutter 客户端（手机 / 桌面 / Web）
core/crates/        Rust Core：runtime、provider、plugin、foundation
hosts/              各平台 Host（文件、终端、浏览器、系统权限）
edge/               边缘侧运行入口
plugins/            Write Package / ToolPkg 与插件 SDK
tools/              构建、打包、图标替换脚本
design/             本轮 UI 重构的设计稿与交接材料
docs/               技术白皮书、UI 改造交接说明
```

## 环境与运行

构建前置、工具链版本、各平台（Windows / Android / 桌面 / Web）的编译步骤以仓库内的 [`BUILDING.md`](BUILDING.md) 为准，本分支未修改工具链要求。

多设备联调只在受控局域网内进行，CLI 入口如下（参数以 `operit2 --help`、`operit2 cli` 的实际输出为准）：

```powershell
operit2 cli link serve --bind <address:port> --token <strong-token>
operit2 cli link discover
operit2 cli link connect <url> --token <token> --save <session-name>
operit2 cli link space join <session-name>
operit2 cli link space show
```

> 不要用默认开发 token 监听公网，也不要把 token、私钥或真实业务数据写进公开日志与截图。

Android 安装包由 CI 构建，见 `.github/workflows/android-flutter-build.yml`。

## 已知限制

- Preview 阶段：底层结构、数据格式、插件契约与跨设备工作流仍可能有破坏性变更，升级前请先备份。
- 跨设备接力的体验仍在开发中：接力发生在「工具结果已落盘、下一次模型请求尚未开始」之间，不会搬移进行中的模型请求、终端进程或浏览器会话。
- 供应商账号登录依赖上游接口与回调端口，本地防火墙、公司网络可能拦截；失败时优先用 API Key。
- 构建与安装同样受签名影响：本仓库构建的安装包无法覆盖安装官方版本，切换前请先导出数据。

## 许可证与致谢

本仓库沿用 **AGPL-3.0**（见 `LICENSE`），保留上游全部版权声明与作者署名；本分支的修改部分同样以 AGPL-3.0 发布。二次分发请保留官方仓库地址与本声明。

内核、跨设备架构与插件体系来自 [AAswordman/Operit2](https://github.com/AAswordman/Operit2) 及其贡献者；本仓库只负责使用表面的重构与打包。
