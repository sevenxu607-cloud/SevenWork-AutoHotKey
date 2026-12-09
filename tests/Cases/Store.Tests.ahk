#Requires AutoHotkey v2.0
; ═══════════════════════════════════════════════════════════════════════════
;  Store 纯逻辑用例（PromptStoreService / NoteStoreService）
; ═══════════════════════════════════════════════════════════════════════════
;  只测纯字符串与判定函数：不碰磁盘、不读 Config、不建窗口。

Store_Tests() {
    T_Group("PromptStoreService.SanitizeName")
    T_Same(PromptStoreService.SanitizeName("  代码:审查/清单?  "), "代码_审查_清单_"
        , "非法文件名字符替换为空下划线并裁剪两端空白")
    T_Same(PromptStoreService.SanitizeName("多   个`t空白"), "多 个 空白"
        , "连续空白压成单个空格")
    T_Same(PromptStoreService.SanitizeName("   "), "", "纯空白返回空串")
    longName := ""
    loop 90
        longName .= "a"
    T_Eq(StrLen(PromptStoreService.SanitizeName(longName)), 80
        , "超长标题截断到 80 字符")

    T_Group("PromptStoreService.SanitizeCategory")
    T_Same(PromptStoreService.SanitizeCategory("Work/会议/周报"), "Work\会议\周报"
        , "正斜杠统一转为反斜杠")
    T_Same(PromptStoreService.SanitizeCategory("../../etc/./Code//"), "etc\Code"
        , "丢弃 . / .. / 空段，防止跳出根目录")
    T_Same(PromptStoreService.SanitizeCategory("Chat:A*B"), "Chat_A_B"
        , "目录段非法字符替换为下划线")

    T_Group("PromptStoreService.NormalizeNewline / Summary")
    T_Same(PromptStoreService.NormalizeNewline("a`r`nb`rc`n"), "a`nb`nc`n"
        , "CRLF 与 CR 统一归一化为 LF")
    fence := Chr(96) . Chr(96) . Chr(96)
    sample := "# 标题`r`n" . fence . "python`r`nprint(1)`r`n" . fence . "`r`n**正文** 内容"
    T_Same(PromptStoreService.Summary(sample), "标题 正文 内容"
        , "摘要剥离围栏代码块与常见 Markdown 标记")
    T_Same(PromptStoreService.Summary("   `n  "), "(空)"
        , "空白正文摘要返回 (空)")
    T_Same(PromptStoreService.Summary("1234567890", 5), "12345…"
        , "超出 maxLen 截断并追加省略号")

    T_Group("NoteStoreService 纯函数")
    hdr := NoteStoreService.EmptyNoteHeader("2026-10-28")
    T_Ok(NoteStoreService.IsEmptyNote(hdr, "2026-10-28")
        , "仅有日期头视为空笔记")
    T_Ok(NoteStoreService.IsEmptyNote(hdr . "`n" . NoteStoreService.CLOCK . " 09:30`n  ", "2026-10-28")
        , "日期头加手动时间戳与空白仍视为空笔记")
    T_Ok(!NoteStoreService.IsEmptyNote(hdr . "`n今天记录一笔", "2026-10-28")
        , "包含正文内容判定为非空")
    T_Same(NoteStoreService.TagFromFileName("D:\Vault\2026-10-28-机器学习-笔记.md"), "机器学习-笔记"
        , "从带路径文件名完整提取标签（含后续连字符）")
    T_Same(NoteStoreService.TagFromFileName("2026-10-28.md"), ""
        , "无标签文件名返回空串")
    T_Same(NoteStoreService.SanitizeTag("  架构/复盘:v1  "), "架构_复盘_v1"
        , "标签非法字符替换并裁剪")
    T_Same(NoteStoreService.GetWeekday("2026-10-28"), "周三"
        , "2026-10-28 对应周三")
}
