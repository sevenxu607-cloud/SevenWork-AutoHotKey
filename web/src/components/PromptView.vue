<script setup lang="ts">
import { computed, nextTick, onMounted, ref } from 'vue'
import { ahkCall, applyTheme, isHosted, markReady, type Theme } from '../ahk'
import {
  closePrompt,
  copyPrompt,
  editPrompt,
  fetchPrompts,
  getLib,
  switchLib,
  logPrompt,
  type PromptData,
  type PromptItem,
} from '../prompt'

/* ═══════════════════════════════════════════════════════════════════════
   文本库（Alt+P）—— 提示词 / Skill 双库统一前端（WebView2）

   · 数据一次取完（root / categories / items / focus），筛选是纯前端；
     只有「切库 / 复制 / 编辑 / 关窗」会回 AHK 一趟。
   · AHK 热键（Enter / Ctrl+N / F5）通过 Eval 调 window.__swprompt；
     「当前选中哪条」留在前端，避免鼠标点击产生跨进程调用。
   · 适配辅助区竖向空间（典型 ~512×649 CSS px）：
     顶部（分段切换 + 搜索 + 新建）→ 分类胶囊 → 双行列表 → 轻预览 → 状态行。
   ═══════════════════════════════════════════════════════════════════════ */

const hosted = isHosted()

const data = ref<PromptData | null>(null)
const kw = ref('')
/** 分类过滤：'__all' = 全部；'__none' = 未分类；其余 = 具体 category */
const activeCat = ref('__all')
/** 选中项的 path；用它而不是下标 —— 重新扫描后顺序可能变，下标会指错条 */
const sel = ref('')
const status = ref('')
const loading = ref(false)
/** 真机上拉取失败 —— 与「目录里本来就没有条目」分开提示 */
const loadFailed = ref(false)
const lib = ref('prompts')

const libLabel = computed(() => (lib.value === 'skills' ? 'Skill' : '提示词'))

async function doSwitch(id: string) {
  if (id === lib.value) return
  if (hosted) {
    const r = await switchLib(id)
    if (r !== 'ok') {
      setStatus('切换失败：' + r.replace(/^err:/, ''))
      return
    }
  }
  lib.value = id
  sel.value = ''
  kw.value = ''
  activeCat.value = '__all'
  await load()
}

const searchRef = ref<HTMLInputElement | null>(null)
let statusTimer = 0

/* ── 浏览器预览的样本数据 ─────────────────────────────────────────────
   `npm run dev` 里没有 hostObjects，给一份最小的样子调样式。 */
const MOCK: PromptData = {
  root: 'D:\\Notes\\_prompts',
  categories: ['', 'Chat', 'Code', 'Code\\代码审查', 'Work'],
  items: [
    {
      title: '角色设定',
      category: 'Chat',
      path: 'D:\\Notes\\_prompts\\Chat\\角色设定.md',
      summary: '你是一名资深的中文技术编辑。改写时保持原意，只压缩冗余、不添加事实……',
      mtime: '20261020103000',
    },
    {
      title: '代码审查清单',
      category: 'Code\\代码审查',
      path: 'D:\\Notes\\_prompts\\Code\\代码审查\\清单.md',
      summary: '先看边界条件与错误路径，再看命名；不要提格式问题，格式化交给工具。',
      mtime: '20261021141500',
    },
    {
      title: '周报骨架',
      category: 'Work',
      path: 'D:\\Notes\\_prompts\\Work\\周报骨架.md',
      summary: '本周完成 / 下周计划 / 风险与求助。每项不超过三行。',
      mtime: '20261019090200',
    },
    {
      title: '随手记',
      category: '',
      path: 'D:\\Notes\\_prompts\\随手记.md',
      summary: '未分类的条目落在根目录，分类一栏显示为「未分类」。',
      mtime: '20261022081500',
    },
  ],
  focus: '',
}

/* ── 派生 ───────────────────────────────────────────────────────────── */

const items = computed<PromptItem[]>(() => data.value?.items ?? [])

/** 分类快捷胶囊（仅汇总当前有条目的分类，避免空目录拉长一行） */
const catPills = computed(() => {
  const counts = new Map<string, number>()
  let noneCount = 0
  for (const it of items.value) {
    if (!it.category) noneCount++
    else counts.set(it.category, (counts.get(it.category) ?? 0) + 1)
  }
  const pills: Array<{ id: string; label: string; count: number }> = [
    { id: '__all', label: '全部', count: items.value.length },
  ]
  for (const [cat, count] of counts) {
    pills.push({ id: cat, label: cat.replace(/\\/g, ' / '), count })
  }
  if (noneCount > 0) {
    pills.push({ id: '__none', label: '未分类', count: noneCount })
  }
  return pills
})

/** 按分类 + 关键词过滤（大小写不敏感，覆盖标题 / 分类 / 摘要） */
const shown = computed<PromptItem[]>(() => {
  const k = kw.value.trim().toLowerCase()
  const cat = activeCat.value
  return items.value.filter((it) => {
    if (cat === '__none' && it.category !== '') return false
    if (cat !== '__all' && cat !== '__none' && it.category !== cat) return false
    if (!k) return true
    return (
      it.title.toLowerCase().includes(k) ||
      it.category.toLowerCase().includes(k) ||
      it.summary.toLowerCase().includes(k)
    )
  })
})

/** 当前选中的那一条；选中的被过滤掉时退回第一行 */
const cur = computed<PromptItem | null>(() => {
  const hit = shown.value.find((it) => it.path === sel.value)
  return hit ?? shown.value[0] ?? null
})

const footText = computed(() => {
  const tail = `${shown.value.length} 条 · Enter 编辑 · 双击复制 · Esc 关闭`
  return status.value ? `${status.value} · ${tail}` : tail
})

/* ── 状态行 ─────────────────────────────────────────────────────────── */

function setStatus(text: string) {
  status.value = text
  window.clearTimeout(statusTimer)
  if (text) statusTimer = window.setTimeout(() => (status.value = ''), 4000)
}

/* ── 数据 ───────────────────────────────────────────────────────────── */

async function load(first = false) {
  loading.value = true
  let d: PromptData | null = null
  if (hosted) {
    try {
      d = await fetchPrompts(true)
    } catch (e) {
      await logPrompt(`拉取${libLabel.value}失败：` + String(e))
      setStatus(`读取${libLabel.value}目录失败`)
    }
  }
  loadFailed.value = hosted && !d
  data.value = d ?? (hosted ? { root: '', categories: [], items: [], focus: '' } : MOCK)

  // 若先前选中的分类已不存在，退回全部
  if (activeCat.value !== '__all' && !catPills.value.some((p) => p.id === activeCat.value)) {
    activeCat.value = '__all'
  }

  const focus = d?.focus ?? ''
  const list = shown.value
  if (focus && list.some((it) => it.path === focus)) sel.value = focus
  else if (!list.some((it) => it.path === sel.value)) sel.value = list[0]?.path ?? ''

  loading.value = false
  if (first) nextTick(() => searchRef.value?.focus())
  markReady()
}

/* ── 键盘移动（↑↓）─────────────────────────────────────────────────── */

function move(delta: number) {
  const list = shown.value
  if (!list.length) return
  const i = list.findIndex((it) => it.path === cur.value?.path)
  const base = i < 0 ? 0 : i
  const j = Math.min(list.length - 1, Math.max(0, base + delta))
  sel.value = list[j].path
  nextTick(() => {
    document
      .querySelector<HTMLElement>('.sw-list__item.is-active')
      ?.scrollIntoView({ block: 'nearest' })
  })
}

/* ── 三个动作 ───────────────────────────────────────────────────────── */

async function doCopy(it: PromptItem | null) {
  if (!it) return
  if (!hosted) {
    setStatus(`（预览）已复制「${it.title}」`)
    return
  }
  try {
    const r = await copyPrompt(it.path)
    if (r === 'ok') await closePrompt()
    else setStatus(r.replace(/^err:/, ''))
  } catch (e) {
    await logPrompt('复制失败：' + String(e))
    setStatus('复制失败（详见 _error.log）')
  }
}

async function doEdit(it: PromptItem | null) {
  if (!hosted) {
    setStatus('（预览）编辑窗只在真机里开')
    return
  }
  try {
    const r = await editPrompt(it?.path ?? '')
    if (r !== 'ok') setStatus(r.replace(/^err:/, ''))
  } catch (e) {
    await logPrompt('打开编辑窗失败：' + String(e))
    setStatus('打开编辑窗失败（详见 _error.log）')
  }
}

/* ── 给 AHK 的入口 ────────────────────────────────────────────────────── */
;(window as unknown as Record<string, unknown>).__swprompt = {
  reload: () => load(),
  status: (m: unknown) => setStatus(String(m ?? '')),
  editSelected: () => doEdit(cur.value),
}

onMounted(async () => {
  lib.value = await getLib()
  await load(true)
  if (!hosted) return
  try {
    const raw = await ahkCall<string>('getTheme')
    if (raw) applyTheme(JSON.parse(raw) as Theme)
  } catch {
    /* 用 CSS 默认色板，不影响功能 */
  }
})
</script>

<template>
  <!-- ↑↓ 绑在根上：焦点在搜索框时也能移动列表选中 -->
  <div class="pv" @keydown.down.prevent="move(1)" @keydown.up.prevent="move(-1)">
    <!-- 顶部工具栏：分段双库切换 + 搜索 + 新建 -->
    <div class="pv-tool">
      <div class="sw-seg pv-seg" role="tablist" aria-label="文本库切换">
        <button
          class="sw-seg__btn"
          :class="{ on: lib === 'prompts' }"
          type="button"
          role="tab"
          :aria-selected="lib === 'prompts'"
          @click="doSwitch('prompts')"
        >
          提示词
        </button>
        <button
          class="sw-seg__btn"
          :class="{ on: lib === 'skills' }"
          type="button"
          role="tab"
          :aria-selected="lib === 'skills'"
          @click="doSwitch('skills')"
        >
          Skill
        </button>
      </div>

      <div class="pv-search-wrap">
        <input
          ref="searchRef"
          v-model="kw"
          class="sw-input pv-search"
          type="text"
          :placeholder="`搜${libLabel}标题、分类或摘要…`"
          spellcheck="false"
        />
        <button
          v-if="kw"
          class="pv-clear"
          type="button"
          title="清空搜索"
          @click="kw = ''"
        >
          ×
        </button>
      </div>

      <button class="sw-btn sw-btn--primary pv-new" type="button" @click="doEdit(null)">
        + 新建
      </button>
    </div>

    <!-- 分类快捷胶囊：至少有 2 个分组时展示 -->
    <div v-if="catPills.length > 2" class="pv-cats">
      <button
        v-for="p in catPills"
        :key="p.id"
        type="button"
        class="sw-pill"
        :class="{ on: activeCat === p.id }"
        @click="activeCat = p.id"
      >
        {{ p.label }} <span class="pv-pill-num">{{ p.count }}</span>
      </button>
    </div>

    <!-- 双行列表：第一行「标题 + 分类徽标」，第二行「摘要」；双击直接复制收窗 -->
    <div class="pv-list sw-list">
      <button
        v-for="it in shown"
        :key="it.path"
        type="button"
        class="pv-item sw-list__item"
        :class="{ on: it.path === cur?.path, 'is-active': it.path === cur?.path }"
        @click="sel = it.path"
        @dblclick="doCopy(it)"
      >
        <div class="pv-item-top">
          <span class="pv-title">{{ it.title }}</span>
          <span class="pv-cat" :class="{ none: !it.category }">
            {{ it.category ? it.category.replace(/\\/g, ' / ') : '未分类' }}
          </span>
        </div>
        <div class="pv-sum">{{ it.summary }}</div>
      </button>

      <div v-if="loading && !shown.length" class="pv-empty">读取中…</div>
      <div v-else-if="loadFailed && !shown.length" class="pv-empty">
        读取{{ libLabel }}目录失败 —— 详见 _error.log，按 F5 重试
      </div>
      <div v-else-if="!shown.length" class="pv-empty">
        {{
          items.length
            ? `没有匹配的${libLabel}条目`
            : `还没有${libLabel} —— 点右上角「+ 新建」写第一条`
        }}
      </div>
    </div>

    <!-- 底部轻预览卡：选中条目即时看摘要与快捷动作，无需盲猜内容 -->
    <section v-if="cur" class="pv-preview">
      <div class="pv-pre-head">
        <div class="pv-pre-meta">
          <span class="pv-pre-title">{{ cur.title }}</span>
          <span class="pv-pre-cat">{{ cur.category ? cur.category.replace(/\\/g, ' / ') : '未分类' }}</span>
        </div>
        <div class="pv-pre-acts">
          <button class="sw-btn sw-btn--ghost pv-act" type="button" @click="doEdit(cur)">
            编辑
          </button>
          <button class="sw-btn pv-act" type="button" @click="doCopy(cur)">
            复制
          </button>
        </div>
      </div>
      <p class="pv-pre-sum" :title="cur.path">{{ cur.summary }}</p>
    </section>

    <div class="pv-foot">{{ footText }}</div>
  </div>
</template>

<style scoped>
/* 整页五段：工具栏 / 分类胶囊（按需）/ 列表（唯一可滚）/ 轻预览 / 状态行。 */
.pv {
  --pv-pad: 18px;
  position: relative;
  display: flex;
  flex-direction: column;
  box-sizing: border-box;
  height: calc(100vh - var(--pv-pad) * 2);
  margin: var(--pv-pad);
  padding: 14px 16px 10px;
  gap: 10px;
  overflow: hidden;
  color: var(--sw-fg);
  font-size: 13px;
}

.pv-tool {
  flex: none;
  display: flex;
  align-items: center;
  gap: 8px;
}

.pv-seg {
  flex: none;
}

.pv-search-wrap {
  position: relative;
  flex: 1 1 auto;
  min-width: 0;
  display: flex;
  align-items: center;
}

.pv-search {
  width: 100%;
  height: 34px;
  padding: 0 26px 0 11px;
  box-sizing: border-box;
  font-size: 12px;
}

.pv-clear {
  position: absolute;
  right: 6px;
  width: 18px;
  height: 18px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.08);
  color: var(--sw-dim);
  font-size: 13px;
  line-height: 18px;
  cursor: pointer;
}

.pv-clear:hover {
  background: rgba(255, 255, 255, 0.16);
  color: #ffffff;
}

.pv-new {
  flex: none;
  height: 34px;
  padding: 0 13px;
  font-size: 12px;
  white-space: nowrap;
}

/* 分类胶囊条：单行横向轻滑，不折行挤占列表高度 */
.pv-cats {
  flex: none;
  display: flex;
  align-items: center;
  gap: 6px;
  overflow-x: auto;
  padding-bottom: 2px;
  scrollbar-width: none;
}

.pv-cats::-webkit-scrollbar {
  display: none;
}

.pv-pill-num {
  opacity: 0.65;
  margin-left: 2px;
  font-variant-numeric: tabular-nums;
}

/* 列表撑满剩余高度，只有它滚动 */
.pv-list {
  flex: 1 1 auto;
  min-height: 0;
  overflow-y: auto;
  padding-right: 2px;
}

.pv-item {
  display: flex;
  flex-direction: column;
  gap: 3px;
  width: 100%;
  padding: 9px 11px;
  border: 1px solid transparent;
  background: transparent;
  color: var(--sw-fg);
  font: inherit;
  text-align: left;
  cursor: pointer;
}

.pv-item:hover:not(.on) {
  background: rgba(255, 255, 255, 0.045);
}

.pv-item.on {
  border-color: rgba(255, 255, 255, 0.1);
}

.pv-item-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  min-width: 0;
}

.pv-title {
  flex: 1 1 auto;
  min-width: 0;
  font-size: 13px;
  font-weight: 600;
  color: var(--sw-fg);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.pv-cat {
  flex: none;
  max-width: 44%;
  padding: 1px 7px;
  border: 1px solid rgba(255, 255, 255, 0.1);
  border-radius: var(--sw-radius-pill);
  background: rgba(255, 255, 255, 0.045);
  font-size: 10.5px;
  line-height: 1.5;
  color: var(--sw-accent-2, var(--sw-dim));
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.pv-cat.none {
  opacity: 0.6;
}

.pv-sum {
  font-size: 12px;
  color: var(--sw-dim);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  opacity: 0.85;
}

.pv-empty {
  padding: 34px 12px;
  text-align: center;
  font-size: 12px;
  color: var(--sw-dim);
}

/* 底部轻预览卡：下沉表面，与列表形成一浮一沉的层次 */
.pv-preview {
  flex: none;
  padding: 10px 12px;
  border: 1px solid rgba(255, 255, 255, 0.085);
  border-radius: 10px;
  background: rgba(0, 0, 0, 0.22);
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.05);
}

.pv-pre-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-bottom: 5px;
}

.pv-pre-meta {
  display: flex;
  align-items: baseline;
  gap: 8px;
  min-width: 0;
}

.pv-pre-title {
  font-size: 12.5px;
  font-weight: 600;
  color: #ffffff;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.pv-pre-cat {
  flex: none;
  font-size: 11px;
  color: var(--sw-dim);
  opacity: 0.78;
}

.pv-pre-acts {
  flex: none;
  display: flex;
  align-items: center;
  gap: 6px;
}

.pv-act {
  height: 24px;
  padding: 0 10px;
  font-size: 11.5px;
  border-radius: 6px;
}

.pv-pre-sum {
  margin: 0;
  font-size: 12px;
  line-height: 1.55;
  color: var(--sw-dim);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.pv-foot {
  flex: none;
  padding: 7px 2px 0;
  border-top: 1px solid rgba(255, 255, 255, 0.075);
  font-size: 11.5px;
  color: var(--sw-dim);
  font-variant-numeric: tabular-nums;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
