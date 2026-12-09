#Requires AutoHotkey v2.0
; ═══════════════════════════════════════════════════════════════════════════
;  ThemeModule —— 外观（当前主题的展示入口）
; ═══════════════════════════════════════════════════════════════════════════
; 职责边界（v2.15 收敛）：
;   · **用户在这里看 / 选主题**，不逐项调材质浓度、圆角、动效、界面密度 ——
;     那四档的实际观感差几乎看不出来，开放滑杆反而更容易拼出一套不协调的界面；
;   · 每套主题自己负责**完整配方**（色板 / 材质 / 圆角 / 动效）。要改观感就改
;     ThemeService 的主题表，改一次所有窗口一致，不必让用户凑参数；
;   · 参数试验留在开发工具（`?view=lab`），不进正式设置页。
;
; 它**不持有主题**：运行期的事实源仍是 WorkBench\Services\ThemeService，
; 所有窗口也都从那里取色板。
;
; 为什么这么拆（.clinerules/02 的依赖方向）：
;   · 主题是平台能力，不是某个业务模块的私产 —— **删掉本模块，所有窗口照样
;     上色**，只是少了一个「看当前主题」的入口；
;   · 反过来，如果让 ThemeService 去调本模块，就是 Service → Module 的反向依赖。
;
; 没有热键：外观是从 Alt+S 面板里看的，不值得占一个全局键。
; ═══════════════════════════════════════════════════════════════════════════

class ThemeModule {
    static Id := "Theme"
    static Name := "主题"

    ; 不建窗口、不订阅事件 —— 参数怎么生效由 ThemeService 负责。
    static Init() {
    }

    static GetHotkeys() {
        return []
    }

    static GetMetadata() {
        ; order = 70：七个核心应用里排最后 —— 它是横切设置，不是日常入口。
        return {name: this.Name, desc: "当前主题 · 整套观感由主题自己定义", order: 70, hotkeys: []}
    }

    ; ─── 设置页 ────────────────────────────────────────────────────────
    ; 平台只认 {title, hint, fields, apply}：当主题表 >= 2 套时提供下拉选择，
    ; 选中保存即广播 Theme.Changed（也可随时按 Alt+T 一键循环切换）；仍不提供参数滑杆。
    ; ⚠ 主题列表从 ThemeService 取，不在这里另存一份：加主题只改主题表。
    static GetSettingsSpec() {
        names := ThemeService.Names()
        if (names.Length <= 1) {
            return {
                title: "外观",
                hint: "当前主题：" . ThemeService.GetName()
                    . "`n整套观感（配色、材质、圆角、动效）由主题自己定义，不在这里逐项调。"
                    . "`n笔记正文的字体 / 字号归笔记模块，不在这里。",
                fields: []
            }
        }
        return {
            title: "主题选择",
            hint: "整套观感（配色、环境光场与材质）由主题自己定义，不提供逐项参数滑杆；"
                . "平时也可直接按 Alt+T 一键循环切换，笔记正文字体 / 字号归笔记模块。",
            fields: [
                {
                    key: "Theme",
                    label: "当前主题",
                    kind: "select",
                    value: ThemeService.GetName(),
                    options: names
                }
            ],
            apply: (values) => ThemeModule._Apply(values)
        }
    }

    static _Apply(values) {
        if !IsObject(values) || !values.HasProp("Theme")
            return {ok: false, reason: "未指定主题"}
        idx := ThemeService.IndexOfName(Trim("" . values.Theme))
        if !idx
            return {ok: false, reason: "未知主题：" . values.Theme}
        ThemeService.Apply(idx)
        return {ok: true}
    }
}
