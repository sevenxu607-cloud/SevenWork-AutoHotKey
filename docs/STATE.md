# 状态卡

> **覆盖式更新**：每次会话结束改这一份，不追加流水、不留历史版本（历史在 Git）。
> 新会话先读这里，再核对代码与 `git log` —— 这张卡是**起点，不是真理**。
>
> 更新于 `2026-12-10`　当前版本 `2.19`（瘦身优化、前端升级与三主题体系已合并至 `main`）

---

## 当前焦点

- **2026-12-09~10 瘦身优化 + 前端升级 + 三主题体系（哑光灰 / 霜青琉璃 / 晴雾宣瓷）**：
  - 已完成全仓库瘦身与 4 处源码隐患修复、三大 WebView2 窗口设计升级，以及三足鼎立的主题体系：**#1 哑光灰**（中性深）、**#2 霜青琉璃**（冷青深）、**#3 晴雾宣瓷**（极简亮色瓷釉磨砂，`data-mode="light"` + `light.css`），均支持 `Alt+T` 一键切换与 `Alt+S` 面板下拉选择。
  - 全部纯逻辑测试、前端构建、语法预检、三主题序列化探针与文档体检均已通过；待在日常桌面重启 `SevenWork.ahk` 目视验收「晴雾宣瓷」与三主题切换。

## 已完成（括号内是验证范围）

- **2026-12-10 第三套主题「晴雾宣瓷」与通用亮色磨砂层**：
  - `ThemeService.Themes` 末尾追加第 3 项「晴雾宣瓷」（晴雾石膏底 `#E6E4DE` + 宣白瓷底 `#F7F6F2` + 松烟深墨正文 `#1F201E` + 石青墨强调 `#3B5B6B` + 14 项亮色材质参数，`dark=false` 自动联动 Win32 浅色标题栏与滚动条）。
  - `ahk.ts` 在 `applyTheme()` 同步写入 `root.dataset.mode` 与 `colorScheme`；新增独立样式层 `web/src/theme/light.css`（并在 `style.css` 引入），零 `!important`、零污染现有两套深色主题。
  - 验证范围：`npm run build` 0；AHK 127 + web 17 全绿；语法预检正向 0 / 反向 2；只读三主题探针 + `node JSON.parse` 确认 `COUNT=3`、`dark=false`、14 个 `material` 键合法；`check-docs.ps1` 退出码 0（真机目视待桌面重启复验）。

- **2026-12-10 第二套主题「霜青琉璃」**：
  - `ThemeService.Themes` 末尾追加「霜青琉璃」（深玄青实底 `#1E2731` + 冷雪白正文 `#EEF4F9` + 冰青强调 `#7DD3EC` + 12 项 `Map` 氛围光/冰棱材质参数），新增 `Names()` / `IndexOfName()`；`ThemeModule.GetSettingsSpec()` 开放主题 `select` 与 `apply`。
  - 前端 `ahk.ts` 扩展 8 个光场/冰棱白名单变量；`tokens.css` / `glass.css` 将环境光场、光团、冰棱环边与列表选中微晕变量化（缺省保持「哑光灰」原貌）；`PanelView.vue` 监听 `sw-theme` 同步 `Alt+T` 切换后的当前主题值。
  - 验证范围：`npm run build` 通过；AHK 127 + web 17 全绿；`src\SevenWork.ahk` 语法预检通过（正向 0 / 反向 2）；只读主题探针 + `node JSON.parse` 确认 12 个 `material` 键完整合法；`check-docs.ps1` 退出码 0（真机目视待用户桌面重启复验）。
- **2026-12-10 前端设计第一轮升级**：
  - 补齐 `color-scheme: dark` 与深色 `<select>`、四级表面 token、通用分段切换器（`.sw-seg`）与分类胶囊（`.sw-pill`）；修复任务列表白底白勾与表格表头 `font-weight: 600` 合成加粗；笔记顶底栏收轻并加标签/保存状态点；面板新增「全部热键」即时筛选、左侧未保存圆点与下沉设置卡片；文本库重塑为分段双库切换 + 分类胶囊 + 双行列表 + 底部轻预览卡。
  - 验证范围：`npm run build` 0、AHK 127 + web 17 全绿、`check-docs.ps1` 0。
- **2026-12-09 项目瘦身与隐患修复**：
  - 删除 0 引用参考图 `assets\icon\reference\`（~515 KB）与过时规格 `specs\current\spec.md`；移除 `WindowProbe` / `GlassPaint` 死代码与 `glass.css` 预埋死样式（-133 行）；修复 `PromptEditFeature` 居中返回值判断与双库 `_lastCatByLib` 隔离、`PromptStoreService.Save` 改用 `.swtmp` 原子写盘、`ZoneService` 补 `_watch.Has(hwnd)` 守卫与 `ApplyLayout` 失效句柄清理、`tools\run-tests.ps1` 支持 `SEVENWORK_AHK` 与 PATH 探测；新增 `tests\Cases\Store.Tests.ahk`（18 条）并完成反向验证。
- **此前版本（细节见 `git log`）**：
  - v2.15–v2.19：七核心应用 + 三区域、应用图标、提示词/Skill 双库、portable 编译分发、演示录屏与 Low IL 定位修复。

## 未完成 / 已知风险

| 项 | 状态 |
| --- | --- |
| **新前端与「晴雾宣瓷」目视验收** | 待在日常桌面重启 `SevenWork.ahk` 实看三主题切换（`Alt+T`）与「晴雾宣瓷」三窗/原生窗亮色反色效果 |
| **一键启动 / 自定义布局** | **暂缓**（用户 2026-10-24 定）。视界页只有说明与 `Alt+Shift+V` 恢复布局 |
| **同区多窗口重叠** | 区域只保证「落到哪块」；终端与浏览器同落辅助区，恢复布局会叠在一起 |
| **日期选择 / 面板保存未手验** | `Ctrl+G` 打开日期框已验；选中日期跳转、管理页保存结果仍需真机手验 |
| **OBS 录制依赖集显** | 双显卡机器独显 `monitor_capture` 黑屏；OBS 需在 Windows 图形设置指定省电 / 集显 |
| **辅助区高度 / 最大化落区** | Windows Terminal 会不会按 profile 弹回未验；`PlacementExecutor` 的 `IsZoomed → SW_RESTORE` **未真机验** |
| **热键冲突待手验** | `Alt+Shift+1/2/3` 与 `Alt+Shift+V` 未手按验证是否被输入法 / 驱动拦截 |
| **应用槽位认窗边界** | 按 exe 名取面积最大主窗，支持最小化 / 收起唤回；多实例仅取一扇，不支持 UWP / `cmd /c start` / 提权窗 |
| **主脚本 include 完整性** | 单测 include ≠ 生产 include；新增能力后需核对 `src\SevenWork.ahk` |
| **分发与签名** | 跨机器 / 干净机器（无 AHK / Node / Pandoc）首次运行未验收；未做代码签名（SmartScreen 首次必拦） |
| **目录完整性标签** | 若仓库或 exe 落入 Low IL 目录，编译版会重演无日志 + 无 WebView2；构建前用 `icacls` 查 `Mandatory Label` |

## 试过但没通（别重试，除非有新证据）

| 日期 | 试过什么 | 为什么停 |
| --- | --- | --- |
| 2026-10-23 | DWM `SYSTEMBACKDROP` + 拦 `WM_ERASEBKGND` | 同一组合时好时坏，不稳定 |
| 2026-10-23 | `SetWindowCompositionAttribute`（Acrylic） | 窗口整个消失（layered 父窗口裁掉 Chromium 子窗口） |
| 2026-10-24 | 图主题（背景图 + `bgAlpha` 贴图） | 被 WebView2 合成表面整片盖住 |
| 2026-10-24 | 伙伴窗口适配（让位 / 堆叠 / 冻结） | 已由三区域取代，代码删除；不再引入「谁动谁适配」 |

## 下一步（按顺序，一次做一件事）

1. 在本地桌面重启 `SevenWork.ahk`（先 `Alt+Shift+S` 退出旧实例），目视验收 `Alt+T` 三主题切换（「哑光灰 / 霜青琉璃 / 晴雾宣瓷」）与 `Alt+P` / `Alt+S` / `Alt+Z` 观感，按反馈微调。
2. 决定是否将 `PromptEditFeature`（原生提示词/Skill 编辑窗）迁入 `PromptView.vue` 实现全网页统一。
3. 核对 `git diff` 并提交当前瘦身、前端与主题改动，推送到远端。
4. 补齐剩余手验项（`Ctrl+G` 跳转、`Alt+Shift+1` 最小化唤回、小屏与最大化落区）及干净机器 portable 验收。
