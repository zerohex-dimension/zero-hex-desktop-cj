package zhex

import std.collection.*

/* ==================== 剪贴板历史面板 ==================== */

const CLIP_PANEL_W: Int32 = 380
const CLIP_PANEL_H: Int32 = 440
const CLIP_ROW_H: Int32 = 46
const CLIP_SEARCH_Y: Int32 = 49
const CLIP_SEARCH_H: Int32 = 30
const CLIP_LIST_TOP: Int32 = 87
const CLIP_FOOTER_H: Int32 = 42

func clipDimsText(content: String): String {
  let lines = splitText(content, r'\n')
  if (lines.size > 1) {
    return lines[1].trimAscii()
  }
  return ""
}

func clipPreview(e: ClipEntry): String {
  if (e.kind == "image") {
    let d = clipDimsText(e.content)
    if (!d.isEmpty()) {
      return d
    }
    return "图片"
  }
  if (e.kind == "files") {
    let lines = splitText(e.content, r'\n')
    let n = Int64(lines.size)
    if (n <= 0) {
      return ""
    }
    let first = fileNameOf(lines[0])
    if (n <= 1) {
      return "文件：" + first
    }
    return "文件：" + first + " 等 " + n.toString() + " 个"
  }
  var out = ""
  var count: Int64 = 0
  for (r in e.content.toRuneArray()) {
    if (count >= 160) {
      out += "…"
      break
    }
    if (r == r'\n' || r == r'\r' || r == r'\t') {
      out += " "
    } else {
      out += r.toString()
    }
    count++
  }
  return out
}

func clipKindText(e: ClipEntry): String {
  if (e.kind == "files") {
    return "文件"
  }
  if (e.kind == "image") {
    return "图片"
  }
  if (e.kind == "snippet") {
    return "片段"
  }
  return "文本"
}

func clipKindLabel(k: String): String {
  if (k == "text") {
    return "文本"
  }
  if (k == "image") {
    return "图片"
  }
  if (k == "files") {
    return "文件"
  }
  if (k == "snippet") {
    return "片段"
  }
  return "全部"
}

/** 向当前前台窗口注入 Ctrl+V */
func sendCtrlV(): Unit {
  unsafe {
    keybd_event(0x11, 0, 0, 0)
    keybd_event(0x56, 0, 0, 0)
    keybd_event(0x56, 0, 2, 0)
    keybd_event(0x11, 0, 2, 0)
  }
}

func clipTextHas(hay: String, needle: String): Bool {
  let h = hay.toRuneArray()
  let n = needle.toRuneArray()
  let hn = h.size
  let nn = n.size
  if (nn == 0) {
    return true
  }
  if (nn > hn) {
    return false
  }
  var i: Int64 = 0
  while (i + nn <= hn) {
    var j: Int64 = 0
    var hit = true
    while (j < nn) {
      if (h[i + j] != n[j]) {
        hit = false
        break
      }
      j++
    }
    if (hit) {
      return true
    }
    i++
  }
  return false
}

class ClipPanel <: AppWindow {
  var st: Storage
  var svc: ClipService
  var all: ArrayList<ClipEntry> = ArrayList<ClipEntry>()
  var entries: ArrayList<ClipEntry> = ArrayList<ClipEntry>()
  var search: Field = Field("")
  var sel: Int64 = 0
  var visible: Bool = false
  var closing: Bool = false
  var scrollY: Int32 = 0
  var count: Int64 = 0
  var hoverRow: Int64 = -1
  var hoverDel: Int64 = -1
  var hoverPin: Int64 = -1
  var hoverSnip: Int64 = -1
  var keepOpenOnBlur: Bool = false
  var snippets: ArrayList<ClipEntry> = ArrayList<ClipEntry>()
  var snipCount: Int64 = 0
  var hoverClose: Bool = false
  var hoverClear: Bool = false
  var hoverSearchClear: Bool = false
  var rowRects: ArrayList<Rect> = ArrayList<Rect>()
  var delRects: ArrayList<Rect> = ArrayList<Rect>()
  var pinRects: ArrayList<Rect> = ArrayList<Rect>()
  var snipRects: ArrayList<Rect> = ArrayList<Rect>()
  var searchRect: Rect = Rect(0, 0, 0, 0)
  var searchClearRect: Rect = Rect(0, 0, 0, 0)
  var filterRect: Rect = Rect(0, 0, 0, 0)
  var kindFilter: String = ""
  var hoverFilter: Bool = false
  var closeRect: Rect = Rect(0, 0, 0, 0)
  var clearRect: Rect = Rect(0, 0, 0, 0)
  var prevFg: CPointer<Unit> = CPointer<Unit>()
  var lastImeTick: UInt32 = 0

  init(st: Storage, svc: ClipService) {
    super()
    this.st = st
    this.svc = svc
  }

  func applyFilter(resetView: Bool): Unit {
    let q = lowerAscii(search.text.trimAscii())
    let out = ArrayList<ClipEntry>()
    if (kindFilter == "snippet") {
      for (e in snippets) {
        if (q.isEmpty()) {
          out.add(e)
        } else {
          let hay = lowerAscii(e.name + "\n" + e.content)
          if (clipTextHas(hay, q)) {
            out.add(e)
          }
        }
      }
    } else {
      for (e in all) {
        if (!kindFilter.isEmpty() && e.kind != kindFilter) {
          continue
        }
        if (q.isEmpty()) {
          out.add(e)
        } else {
          let hay = lowerAscii(clipPreview(e) + "\n" + clipKindText(e) + "\n" + e.content)
          if (clipTextHas(hay, q)) {
            out.add(e)
          }
        }
      }
    }
    entries = out
    if (resetView) {
      sel = 0
      scrollY = 0
    }
    fixSel()
  }

  func fixSel(): Unit {
    let n = Int64(entries.size)
    if (n <= 0) {
      sel = 0
      return
    }
    if (sel >= n) {
      sel = n - 1
    }
    if (sel < 0) {
      sel = 0
    }
  }

  func refreshData(keepView: Bool): Unit {
    all = st.clipEntries(200)
    snippets = st.snippets()
    count = st.clipCount()
    snipCount = st.snippetCount()
    let ks = sel
    let ksc = scrollY
    applyFilter(!keepView)
    if (keepView) {
      sel = ks
      scrollY = ksc
      fixSel()
      ensureSelVisible()
    }
    hoverRow = -1
    hoverDel = -1
    hoverPin = -1
    hoverSnip = -1
  }

  func ensureSelVisible(): Unit {
    let listH = h - CLIP_LIST_TOP - CLIP_FOOTER_H
    let top = Int32(sel) * CLIP_ROW_H
    if (top < scrollY) {
      scrollY = top
    }
    if (top + CLIP_ROW_H > scrollY + listH) {
      scrollY = top + CLIP_ROW_H - listH
    }
    if (scrollY < 0) {
      scrollY = 0
    }
    if (scrollY > maxScroll()) {
      scrollY = maxScroll()
    }
  }

  func toggleAtCursor(): Unit {
    if (visible) {
      closePanel(false)
    } else {
      openAtCursor()
    }
  }

  func openAtCursor(): Unit {
    search = Field("")
    kindFilter = ""
    refreshData(false)
    placeAtCursor()
    prevFg = unsafe { GetForegroundWindow() }
    show(true)
    visible = true
    setTopmost(true)
  }

  func placeAtCursor(): Unit {
    var pt = POINT2()
    unsafe { GetCursorPos(inout pt) }
    let cx = Int32(Float64(pt.x) / Float64(UI_SCALE))
    let cy = Int32(Float64(pt.y) / Float64(UI_SCALE))
    let wa = workArea()
    let wx = Int32(Float64(wa.left) / Float64(UI_SCALE))
    let wy = Int32(Float64(wa.top) / Float64(UI_SCALE))
    let ww = Int32(Float64(wa.right - wa.left) / Float64(UI_SCALE))
    let wh = Int32(Float64(wa.bottom - wa.top) / Float64(UI_SCALE))
    var nx = cx - 40
    var ny = cy + 14
    if (ny + CLIP_PANEL_H > wy + wh) {
      ny = cy - CLIP_PANEL_H - 14
    }
    if (nx + CLIP_PANEL_W > wx + ww - 8) {
      nx = wx + ww - CLIP_PANEL_W - 8
    }
    if (nx < wx + 8) {
      nx = wx + 8
    }
    if (ny < wy + 8) {
      ny = wy + 8
    }
    if (ny > wy + wh - CLIP_PANEL_H - 8) {
      ny = wy + wh - CLIP_PANEL_H - 8
    }
    x = nx
    y = ny
    w = CLIP_PANEL_W
    h = CLIP_PANEL_H
    if (destroyed || hwnd.isNull()) {
      create("ZHexClipPanel", "零进制 剪贴板历史", EX_LAYERED | EX_TOOLWINDOW | EX_TOPMOST, nx, ny, CLIP_PANEL_W, CLIP_PANEL_H)
    } else {
      unsafe {
        SetWindowPos(hwnd, HWND_TOPMOST, Int32(Float32(x) * scale), Int32(Float32(y) * scale),
          Int32(Float32(w) * scale), Int32(Float32(h) * scale), SWP_NOACTIVATE)
      }
    }
  }

  func closePanel(restoreFocus: Bool): Unit {
    if (closing) {
      return
    }
    closing = true
    hide()
    visible = false
    hoverRow = -1
    hoverDel = -1
    if (restoreFocus && !prevFg.isNull()) {
      unsafe { SetForegroundWindow(prevFg) }
    }
    prevFg = CPointer<Unit>()
    closing = false
  }

  func pick(idx: Int64): Bool {
    if (idx < 0 || idx >= Int64(entries.size)) {
      return false
    }
    let e = entries[idx]
    let ok = svc.copyEntryToClipboard(e)
    logLine("clip pick id=${e.id} ok=${ok}")
    if (!ok && e.kind == "image") {
      showInfo("复制失败", "图片文件不存在或已损坏")
      return false
    }
    closePanel(true)
    return true
  }

  /** 复制并直接粘贴回原窗口（Ctrl+数字） */
  func pickPaste(idx: Int64): Unit {
    if (idx < 0 || idx >= Int64(entries.size)) {
      return
    }
    let target = prevFg
    if (!pick(idx)) {
      return
    }
    pasteTo(target)
  }

  /** 以纯文本复制并粘贴（Ctrl+Shift+V） */
  func pickPlain(idx: Int64): Unit {
    if (idx < 0 || idx >= Int64(entries.size)) {
      return
    }
    let e = entries[idx]
    if (e.kind == "image") {
      showInfo("无法以纯文本复制", "图片条目只能以图片格式复制")
      return
    }
    let target = prevFg
    let ok = svc.copyEntryAsText(e)
    logLine("clip plain id=${e.id} ok=${ok}")
    if (!ok) {
      showInfo("复制失败", "无法以纯文本写入剪贴板")
      return
    }
    closePanel(true)
    pasteTo(target)
  }

  func pasteTo(target: CPointer<Unit>): Unit {
    if (target.isNull()) {
      return
    }
    // 等待焦点真正回到原窗口（切换有时滞），期间补发 SetForegroundWindow
    var i = 0
    var ready = false
    while (i < 20) {
      unsafe { Sleep(20) }
      let fg = unsafe { GetForegroundWindow() }
      if (!fg.isNull() && fg.toUIntNative() == target.toUIntNative()) {
        ready = true
        break
      }
      unsafe { SetForegroundWindow(target) }
      i++
    }
    if (!ready) {
      logLine("clip paste skipped: focus not restored")
      return
    }
    unsafe { Sleep(40) }
    // 触发快捷键的修饰键可能仍被物理按住，先置起再注入 Ctrl+V，
    // 否则目标窗口会收到 Ctrl+Shift+V 之类的组合而无响应
    unsafe {
      keybd_event(0x10, 0, 2, 0)
      keybd_event(0x11, 0, 2, 0)
    }
    unsafe { Sleep(30) }
    sendCtrlV()
    logLine("clip paste sent")
  }

  func cycleKindFilter(): Unit {
    if (kindFilter.isEmpty()) {
      kindFilter = "text"
    } else if (kindFilter == "text") {
      kindFilter = "image"
    } else if (kindFilter == "image") {
      kindFilter = "files"
    } else if (kindFilter == "files") {
      kindFilter = "snippet"
    } else {
      kindFilter = ""
    }
    applyFilter(true)
    repaint()
  }

  func deleteRow(idx: Int64): Unit {
    if (idx < 0 || idx >= Int64(entries.size)) {
      return
    }
    if (entries[idx].kind == "snippet") {
      st.snippetDelete(entries[idx].id)
    } else {
      st.clipDelete(entries[idx].id)
    }
    refreshData(true)
    repaint()
  }

  func clearAll(): Unit {
    if (count <= 0) {
      return
    }
    if (!askConfirm("清空剪贴板历史", "确定清空全部 ${count} 条记录吗？此操作不可撤销。", "清空")) {
      return
    }
    st.clipClear()
    refreshData(false)
    repaint()
  }

  /** 把一条文本记录收藏为命名片段，并切到片段分类展示 */
  func collectSnippet(idx: Int64): Unit {
    if (idx < 0 || idx >= Int64(entries.size)) {
      return
    }
    let e = entries[idx]
    if (e.kind != "text") {
      return
    }
    var defName = ""
    var n: Int64 = 0
    for (r in e.content.toRuneArray()) {
      if (n >= 16) {
        break
      }
      if (r == r'\n' || r == r'\r' || r == r'\t') {
        defName += " "
      } else {
        defName += r.toString()
      }
      n++
    }
    keepOpenOnBlur = true
    let name = askText("收藏为片段", "片段名称（按 Ctrl+数字 时显示）:", defName.trimAscii(), true)
    keepOpenOnBlur = false
    if (name.isEmpty()) {
      repaint()
      return
    }
    st.snippetAdd(name, e.content)
    kindFilter = "snippet"
    refreshData(false)
    repaint()
  }

  func hitRow(cx: Int32, cy: Int32): Int64 {
    let listH = h - CLIP_LIST_TOP - CLIP_FOOTER_H
    if (cy < CLIP_LIST_TOP || cy >= CLIP_LIST_TOP + listH) {
      return -1
    }
    var i: Int64 = 0
    while (i < Int64(rowRects.size)) {
      if (rowRects[i].contains(cx, cy)) {
        return i
      }
      i++
    }
    return -1
  }

  func maxScroll(): Int32 {
    let listH = h - CLIP_LIST_TOP - CLIP_FOOTER_H
    let contentH = Int32(Int64(entries.size) * Int64(CLIP_ROW_H))
    let m = contentH - listH
    return if (m > 0) { m } else { 0 }
  }

  func updateHover(cx: Int32, cy: Int32): Bool {
    let oldRow = hoverRow
    let oldDel = hoverDel
    let oldPin = hoverPin
    let oldSnip = hoverSnip
    let oldClose = hoverClose
    let oldClear = hoverClear
    let oldSC = hoverSearchClear
    let oldFilter = hoverFilter
    hoverRow = hitRow(cx, cy)
    hoverDel = -1
    hoverPin = -1
    hoverSnip = -1
    if (hoverRow >= 0 && delRects[hoverRow].contains(cx, cy)) {
      hoverDel = hoverRow
    }
    if (hoverRow >= 0 && pinRects[hoverRow].contains(cx, cy)) {
      hoverPin = hoverRow
    }
    if (hoverRow >= 0 && hoverRow < Int64(snipRects.size) && snipRects[hoverRow].contains(cx, cy)) {
      hoverSnip = hoverRow
    }
    hoverClose = closeRect.contains(cx, cy)
    hoverClear = !snippetMode() && count > 0 && clearRect.contains(cx, cy)
    hoverSearchClear = !search.text.isEmpty() && searchClearRect.contains(cx, cy)
    hoverFilter = search.text.isEmpty() && search.composing.isEmpty() && filterRect.contains(cx, cy)
    if (hoverSearchClear) {
      cursor(IDC_HAND)
    } else if (hoverFilter) {
      cursor(IDC_HAND)
    } else if (searchRect.contains(cx, cy)) {
      cursor(IDC_IBEAM)
    } else {
      cursor(if (hoverRow >= 0 || hoverClose || hoverClear) { IDC_HAND } else { IDC_ARROW })
    }
    return oldRow != hoverRow || oldDel != hoverDel || oldPin != hoverPin || oldSnip != hoverSnip || oldClose != hoverClose || oldClear != hoverClear || oldSC != hoverSearchClear || oldFilter != hoverFilter
  }

  func snippetMode(): Bool {
    return kindFilter == "snippet"
  }

  public override func onPaint(p: Painter): Unit {
    paintChrome(p, w, h, 10, 44, C_WIN_BG, C_TITLE_BG)
    p.strokeRound(0, 0, w, h, 10, C_WIN_STROKE, 1)

    p.text("剪贴板历史", 16, 10, 200, 24, 13, C_TITLE_TEXT, true, 0, true)
    closeRect = Rect(w - 38, 9, 26, 26)
    if (hoverClose) {
      p.fillRound(closeRect.x, closeRect.y, closeRect.w, closeRect.h, 4, C_TITLE_HOVER)
    }
    drawClose(p, w - 25, 22, 10, if (hoverClose) { C_TITLE_TEXT } else { C_TITLE_ICON })
    p.fillRect(16, 44, w - 32, 1, C_HAIRLINE)

    searchRect = Rect(16, CLIP_SEARCH_Y, w - 32, CLIP_SEARCH_H)
    drawField(p, search, searchRect.x, searchRect.y, searchRect.w, searchRect.h, true, true)
    if (search.text.isEmpty() && search.composing.isEmpty()) {
      p.text("搜索历史记录…", searchRect.x + 10, searchRect.y, searchRect.w - 58, CLIP_SEARCH_H, 11, C_TEXT3, false, 0, true)
    }
    if (!search.text.isEmpty() || !search.composing.isEmpty()) {
      searchClearRect = Rect(searchRect.x + searchRect.w - 26, searchRect.y + 5, 20, 20)
      if (hoverSearchClear) {
        p.fillRound(searchClearRect.x, searchClearRect.y, searchClearRect.w, searchClearRect.h, 4, C_CARD_HOVER)
      }
      drawClose(p, searchClearRect.x + 10, searchClearRect.y + 10, 7, C_TEXT2)
    } else {
      searchClearRect = Rect(0, 0, 0, 0)
    }

    if (search.text.isEmpty() && search.composing.isEmpty()) {
      filterRect = Rect(searchRect.x + searchRect.w - 8 - 44, searchRect.y + 5, 44, 20)
      let active = !kindFilter.isEmpty()
      // 搜索框底色偏灰且半透明，未激活用实心白+描边；激活改用实心品牌色+白字，任何壁纸下都醒目
      let bg: UInt32 = if (active) {
        if (hoverFilter) { C_ACCENT_FILL_HOVER } else { C_ACCENT_FILL }
      } else if (hoverFilter) {
        C_INPUT_HOVER
      } else {
        C_CARD
      }
      p.fillRound(filterRect.x, filterRect.y, filterRect.w, filterRect.h, 10, bg)
      if (!active) {
        p.strokeRoundF(filterRect.x, filterRect.y, filterRect.w, filterRect.h, 10, C_CHIP_OUTLINE, 1.0)
      }
      p.text(clipKindLabel(kindFilter), filterRect.x, filterRect.y, filterRect.w, filterRect.h, 10,
        if (active) { C_ACCENT_INK } else { C_TEXT }, true, 1, true)
    } else {
      filterRect = Rect(0, 0, 0, 0)
    }

    let listH = h - CLIP_LIST_TOP - CLIP_FOOTER_H
    if (scrollY > maxScroll()) {
      scrollY = maxScroll()
    }
    rowRects.clear()
    delRects.clear()
    pinRects.clear()
    snipRects.clear()
    p.clip(0, CLIP_LIST_TOP, w, listH)
    var i: Int64 = 0
    for (e in entries) {
      let ry = CLIP_LIST_TOP + Int32(i) * CLIP_ROW_H - scrollY
      let rect = Rect(8, ry, w - 16, CLIP_ROW_H)
      rowRects.add(rect)
      let isSnip = e.kind == "snippet"
      let canSnip = !isSnip && e.kind == "text"
      var dh = Rect(0, 0, 0, 0)
      var pr = Rect(0, 0, 0, 0)
      var sr = Rect(0, 0, 0, 0)
      if (i == hoverRow) {
        p.fillRound(rect.x, rect.y + 2, rect.w, rect.h - 4, 6, C_CARD_HOVER)
      }
      if (i == sel) {
        p.fillRound(rect.x, rect.y + 2, rect.w, rect.h - 4, 6, C_ACCENT_SOFT)
        p.fillRound(rect.x + 7, ry + 12, 3, CLIP_ROW_H - 24, 1, C_ACCENT)
      }
      var tx: Int32 = 50
      if (e.kind == "image") {
        p.thumb(clipContentPath(e.content), 10, ry + 6, 34, 34)
        tx = 56
      } else {
        p.fillRound(14, ry + 10, 26, 26, 6, C_ACCENT_SOFT)
        let glyph = if (e.kind == "files") { "夹" } else if (isSnip) { "段" } else { "文" }
        p.text(glyph, 14, ry + 10, 26, 26, 12, C_ACCENT_TEXT, true, 1, true)
      }
      let rightPad: Int32 = if (canSnip) { 84 } else { 60 }
      let title = if (isSnip) { e.name } else { clipPreview(e) }
      p.text(title, tx, ry + 6, w - tx - 16 - rightPad, 18, 12, C_TEXT, false, 0, false)
      if (isSnip) {
        p.text(clipPreview(e), tx, ry + 25, w - tx - 16 - 60, 14, 10, C_TEXT3, false, 0, false)
      } else {
        let sub = if (e.pinned) { "${clipKindText(e)} · 已置顶" } else { clipKindText(e) }
        p.text(sub, tx, ry + 25, 140, 14, 10, C_TEXT3, false, 0, false)
      }
      if (i == hoverRow) {
        if (!isSnip) {
          pr = Rect(w - 64, ry + 12, 24, 24)
          if (i == hoverPin) {
            p.fillRound(pr.x, pr.y, pr.w, pr.h, 4, if (e.pinned) { C_ACCENT_SOFT } else { C_HOVER_SOFT })
          }
          drawPin(p, pr.x + 12, pr.y + 12, 14, if (e.pinned) { C_ACCENT } else if (i == hoverPin) { C_TEXT } else { C_TEXT2 })
        }
        if (canSnip) {
          sr = Rect(w - 92, ry + 12, 24, 24)
          if (i == hoverSnip) {
            p.fillRound(sr.x, sr.y, sr.w, sr.h, 4, C_HOVER_SOFT)
          }
          drawBookmark(p, sr.x + 12, sr.y + 12, 14, if (i == hoverSnip) { C_TEXT } else { C_TEXT2 })
        }
        dh = Rect(w - 36, ry + 12, 24, 24)
        if (i == hoverDel) {
          p.fillRound(dh.x, dh.y, dh.w, dh.h, 4, C_HOVER_SOFT)
        }
        drawClose(p, dh.x + 12, dh.y + 12, 9, if (i == hoverDel) { C_TEXT } else { C_TEXT2 })
      } else {
        p.text(e.timeText, w - 16 - 54, ry + 25, 54, 14, 10, C_TEXT3, false, 2, false)
      }
      pinRects.add(pr)
      snipRects.add(sr)
      delRects.add(dh)
      i++
    }
    p.unclip()

    if (entries.isEmpty()) {
      if (!search.text.isEmpty()) {
        p.text("无匹配记录", 0, CLIP_LIST_TOP + listH / 2 - 34, w, 22, 13, C_TEXT2, false, 1, false)
        p.text("换个关键字试试", 0, CLIP_LIST_TOP + listH / 2 - 8, w, 18, 11, C_TEXT3, false, 1, false)
      } else if (snippetMode()) {
        p.text("暂无片段", 0, CLIP_LIST_TOP + listH / 2 - 34, w, 22, 13, C_TEXT2, false, 1, false)
        p.text("在文本记录上点书签图标即可收藏", 0, CLIP_LIST_TOP + listH / 2 - 8, w, 18, 11, C_TEXT3, false, 1, false)
      } else if (!kindFilter.isEmpty()) {
        p.text("该分类暂无记录", 0, CLIP_LIST_TOP + listH / 2 - 34, w, 22, 13, C_TEXT2, false, 1, false)
        p.text("按 Tab 或点击筛选切换分类", 0, CLIP_LIST_TOP + listH / 2 - 8, w, 18, 11, C_TEXT3, false, 1, false)
      } else {
        p.text("暂无记录", 0, CLIP_LIST_TOP + listH / 2 - 34, w, 22, 13, C_TEXT2, false, 1, false)
        p.text("复制文本或文件后会自动记录", 0, CLIP_LIST_TOP + listH / 2 - 8, w, 18, 11, C_TEXT3, false, 1, false)
      }
    }

    let fy = h - CLIP_FOOTER_H
    p.fillRect(16, fy, w - 32, 1, C_HAIRLINE)
    var footText = ""
    if (snippetMode()) {
      footText = "片段 · 共 ${entries.size} 个 · Ctrl+数字 速贴"
    } else if (!kindFilter.isEmpty()) {
      footText = clipKindLabel(kindFilter) + " · "
      if (search.text.isEmpty()) {
        footText += "共 ${entries.size} 条"
      } else {
        footText += "匹配 ${entries.size} 条"
      }
    } else if (search.text.isEmpty()) {
      footText = "共 ${count} 条 · Tab 筛选"
    } else {
      footText = "匹配 ${entries.size} 条 / 共 ${count} 条"
    }
    p.text(footText, 16, fy, w - 32 - (if (snippetMode()) { 8 } else { 72 }), CLIP_FOOTER_H, 11, C_TEXT3, false, 0, true)
    if (snippetMode()) {
      clearRect = Rect(0, 0, 0, 0)
    } else {
      clearRect = Rect(w - 16 - 64, fy + 8, 64, 26)
      drawButton(p, clearRect.x, clearRect.y, clearRect.w, clearRect.h, "清空", BTN_CARD, hoverClear, count > 0)
    }

    if (hoverClose) {
      drawTip(p, closeRect.x + closeRect.w / 2, closeRect.y + closeRect.h + 2, "关闭", w)
    }
    if (hoverPin >= 0 && hoverPin < Int64(pinRects.size)) {
      let e = entries[hoverPin]
      let r = pinRects[hoverPin]
      drawTip(p, r.x + r.w / 2, r.y + r.h + 2, if (e.pinned) { "取消置顶" } else { "置顶" }, w)
    }
    if (hoverSnip >= 0 && hoverSnip < Int64(snipRects.size) && snipRects[hoverSnip].w > 0) {
      let r = snipRects[hoverSnip]
      drawTip(p, r.x + r.w / 2, r.y + r.h + 2, "收藏为片段", w)
    }
    if (hoverDel >= 0 && hoverDel < Int64(delRects.size)) {
      let r = delRects[hoverDel]
      drawTip(p, r.x + r.w / 2, r.y + r.h + 2, "删除", w)
    }
    if (hoverFilter) {
      drawTip(p, filterRect.x + filterRect.w / 2, filterRect.y + filterRect.h + 2, "筛选（Tab）", w)
    }
  }

  public override func onDown(cx: Int32, cy: Int32): Unit {
    if (searchRect.contains(cx, cy) && !searchClearRect.contains(cx, cy) && !filterRect.contains(cx, cy)) {
      search.placeCaretAt(cx, searchRect.x + 10, search.scroll)
      repaint()
    }
  }

  public override func onUp(cx: Int32, cy: Int32): Unit {
    if (searchRect.contains(cx, cy)) {
      if (!search.text.isEmpty() && searchClearRect.contains(cx, cy)) {
        search = Field("")
        applyFilter(true)
        repaint()
        return
      }
      if (filterRect.contains(cx, cy)) {
        cycleKindFilter()
      }
      return
    }
    if (closeRect.contains(cx, cy)) {
      closePanel(false)
      return
    }
    if (count > 0 && clearRect.contains(cx, cy)) {
      clearAll()
      return
    }
    let row = hitRow(cx, cy)
    if (row < 0) {
      return
    }
    if (row < Int64(snipRects.size) && snipRects[row].contains(cx, cy)) {
      collectSnippet(row)
      return
    }
    if (pinRects[row].contains(cx, cy)) {
      st.clipSetPinned(entries[row].id, !entries[row].pinned)
      refreshData(true)
      repaint()
      return
    }
    if (delRects[row].contains(cx, cy)) {
      deleteRow(row)
      return
    }
    pick(row)
  }

  public override func onMove(cx: Int32, cy: Int32): Unit {
    if (updateHover(cx, cy)) {
      repaint()
    }
  }

  public override func onWheel(delta: Int32): Unit {
    var step: Int32 = (delta / 120) * CLIP_ROW_H
    if (step == 0) {
      step = if (delta > 0) { CLIP_ROW_H } else { -CLIP_ROW_H }
    }
    scrollY -= step
    if (scrollY < 0) {
      scrollY = 0
    }
    if (scrollY > maxScroll()) {
      scrollY = maxScroll()
    }
    repaint()
  }

  public override func onKey(vk: Int32): Unit {
    if (vk == 27) {
      closePanel(false)
      return
    }
    if (!search.composing.isEmpty()) {
      return
    }
    let ctrl = unsafe { Int32(GetKeyState(0x11)) } < 0
    if (ctrl) {
      if (vk >= 0x31 && vk <= 0x39) {
        pickPaste(Int64(vk - 0x31))
        return
      }
      if (vk == 0x56) {
        if (unsafe { Int32(GetKeyState(0x10)) } < 0) {
          pickPlain(sel)
        }
        return
      }
    }
    if (vk == 9) {
      cycleKindFilter()
      return
    }
    let n = Int64(entries.size)
    if (vk == 40) {
      if (n > 0 && sel < n - 1) {
        sel += 1
        ensureSelVisible()
        repaint()
      }
      return
    }
    if (vk == 38) {
      if (sel > 0) {
        sel -= 1
        ensureSelVisible()
        repaint()
      }
      return
    }
    if (vk == 13) {
      pickPaste(sel)
      return
    }
    if (vk == 8) {
      if (!search.text.isEmpty()) {
        search.backspace()
        applyFilter(true)
        repaint()
      }
      return
    }
    if (vk == 46) {
      deleteRow(sel)
      return
    }
    if (vk == 33 || vk == 34) {
      let listH = h - CLIP_LIST_TOP - CLIP_FOOTER_H
      let per = Int64(listH / CLIP_ROW_H)
      if (per > 0 && n > 0) {
        var target = if (vk == 34) { sel + per } else { sel - per }
        if (target >= n) {
          target = n - 1
        }
        if (target < 0) {
          target = 0
        }
        sel = target
        ensureSelVisible()
        repaint()
      }
      return
    }
    if (vk == 36) {
      if (n > 0) {
        sel = 0
        ensureSelVisible()
        repaint()
      }
      return
    }
    if (vk == 35) {
      if (n > 0) {
        sel = n - 1
        ensureSelVisible()
        repaint()
      }
      return
    }
  }

  public override func onChar(ch: UInt32): Unit {
    if (ch < 32 || ch == 127) {
      return
    }
    if (unsafe { GetTickCount() } - lastImeTick < 80) {
      return
    }
    if (ch > 0x10FFFF) {
      return
    }
    try {
      search.insert(Rune(ch).toString())
      search.composing = ""
    } catch (e: Exception) {
      return
    }
    applyFilter(true)
    repaint()
  }

  public override func onImeStart(): Unit {
    imePlace(hwnd, search.caretX, search.caretY, scale)
  }

  public override func onImeComposition(flags: Int32): Unit {
    if ((flags & GCS_RESULTSTR) != 0) {
      let s = imeString(hwnd, GCS_RESULTSTR)
      if (!s.isEmpty()) {
        search.insert(s)
        lastImeTick = unsafe { GetTickCount() }
        applyFilter(true)
      }
      search.composing = ""
      repaint()
    } else if ((flags & GCS_COMPSTR) != 0) {
      search.composing = imeString(hwnd, GCS_COMPSTR)
      repaint()
    }
    imePlace(hwnd, search.caretX, search.caretY, scale)
  }

  public override func onImeEnd(): Unit {
    if (!search.composing.isEmpty()) {
      search.composing = ""
      repaint()
    }
  }

  public override func onDeactivate(): Unit {
    // 弹出命名对话框时焦点会先离开面板，此时不要自动关闭
    if (visible && !closing && !keepOpenOnBlur) {
      closePanel(false)
    }
  }
}
