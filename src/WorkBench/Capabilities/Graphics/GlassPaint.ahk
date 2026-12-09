#Requires AutoHotkey v2.0
; ═══════════════════════════════════════════════════════════════════════════
;  GlassPaint —— 原生窗口的玻璃背衬（Capability）
; ═══════════════════════════════════════════════════════════════════════════
;  纯能力，守 .clinerules/02 的 Capability 契约：
;    · 只收 hwnd / 颜色字符串 / 数字，**不读 Config、不读 State、不发事件**；
;    · 不认识 ThemeService 与 glass.css —— 它只回答「这扇窗能不能玻璃化」。
;
;  ⚠ 先把技术边界说清楚：**AHK 原生窗拿不到 CSS 的 backdrop-filter**。
;    · Win11 的 DWM 背板只作用于窗口**非客户区**（标题栏 / 边框）；
;    · Win10 的 accent policy 要求客户区不被不透明背景覆盖，而 AHK 没法在
;      不破坏控件的前提下做到（Gui.BackColor 恒为不透明刷子）。
;    所以这个能力提供的是**玻璃背衬 + 圆角 + 冰边**，**不承诺客户区模糊**。
;    客户区的“玻璃感”来自深色分层（win / panel / codeBg 三档 + 1px 冰边），
;    那部分由调用方用 UiPaint 上色，不是本能力的职责。
;
;  降级链（逐级 try，任何一级成功即停）：
;    ① Win11 22H2+  DWMWA_SYSTEMBACKDROP_TYPE(38) = DWMSBT_TRANSIENTWINDOW(3)
;    ② Win11 21H2   undocumented DWMWA_MICA_EFFECT(1029) = 1
;    ③ 全失败        solid —— 客户区靠主题纯色，一样读得清
;
;  ⚠ 已移除旧的 SetWindowCompositionAttribute(ACCENT_ENABLE_ACRYLICBLURBEHIND)
;    兜底：实测它会把窗口 layered 化并裁掉 Chromium 子窗口（见 .clinerules/03）。
;  ⚠ 只对**顶层窗口**有效；对 Edit / Button 这类子控件调了没有效果。
class GlassPaint {
    ; ─── 圆角（Win11）：DWMWA_WINDOW_CORNER_PREFERENCE(33) ────────────────
    ; 2 = DWMWCP_ROUND，0 = DWMWCP_DEFAULT（切回 flat 时撤销用）。
    ; Win10 上属性不存在，DllCall 返回非 0、静默失败 —— 不必写版本判断。
    static Rounded(hwnd, enable := true) {
        if !hwnd || !DllCall("user32\IsWindow", "ptr", hwnd, "int")
            return false
        v := Buffer(4, 0)
        NumPut("int", enable ? 2 : 0, v, 0)
        return !DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd
            , "int", 33, "ptr", v, "int", 4, "int")
    }

    ; ─── 玻璃背衬 ─────────────────────────────────────────────────────────
    ; 保留 tintHex / alpha 形参以兼容现有调用签名；Win11 背板由系统按壁纸取色。
    static Apply(hwnd, tintHex := "000000", alpha := 0x50) {
        if !hwnd || !DllCall("user32\IsWindow", "ptr", hwnd, "int")
            return {ok: false, mode: "none", reason: "窗口无效"}

        if this._Backdrop(hwnd, 3)
            return {ok: true, mode: "backdrop"}

        if this._Mica(hwnd)
            return {ok: true, mode: "mica"}

        return {ok: false, mode: "solid", reason: "系统不支持玻璃背衬"}
    }

    ; ─── 撤掉背板（切回 flat / 窗口复用时调）───────────────────────────────
    ; 失败无所谓 —— 调用点通常紧接着改 BackColor 或销毁窗口。
    static Clear(hwnd) {
        if !hwnd || !DllCall("user32\IsWindow", "ptr", hwnd, "int")
            return false
        v := Buffer(4, 0)
        NumPut("int", 1, v, 0)          ; DWMSBT_NONE
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "int", 38
            , "ptr", v, "int", 4, "int")
        v2 := Buffer(4, 0)
        NumPut("int", 0, v2, 0)
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "int", 1029
            , "ptr", v2, "int", 4, "int")
        ; 圆角一起还原：否则从玻璃主题切回米黄，窗口还是圆角（flat 原本是直角）
        this.Rounded(hwnd, false)
        return true
    }

    ; ─── 内部：两级尝试 ───────────────────────────────────────────────────

    static _Backdrop(hwnd, type) {
        v := Buffer(4, 0)
        NumPut("int", type, v, 0)
        return !DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd
            , "int", 38, "ptr", v, "int", 4, "int")
    }

    static _Mica(hwnd) {
        v := Buffer(4, 0)
        NumPut("int", 1, v, 0)
        return !DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd
            , "int", 1029, "ptr", v, "int", 4, "int")
    }
}
