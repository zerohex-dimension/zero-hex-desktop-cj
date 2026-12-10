package zhex

import std.collection.*
import std.convert.*

class DeskTabHit {
  var rect: Rect = Rect(0, 0, 0, 0)
  var group: String = ""
}

class DeskWindow <: AppWindow {
  var st: Storage
  var desk: DeskService
  var opener: SettingsOpener = NoopOpener()

  var alpha: Float64 = 0.78
  var locked: Bool = true
  var singleClick: Bool = true
  var visible: Bool = false

  var groups: ArrayList<DeskGroup> = ArrayList<DeskGroup>()
  var selected: String = ""
  var scrollY: Int32 = 0
  var status: String = ""

  var search: Field = Field("")
  var searchFocused: Bool = false
  var searchRect: Rect = Rect(0, 0, 0, 0)
  var searchClearRect: Rect = Rect(0, 0, 0, 0)
  var hoverClear: Bool = false
  var lastImeTick: UInt32 = 0

  var tabHits: ArrayList<DeskTabHit> = ArrayList<DeskTabHit>()
  var tileHits: ArrayList<Rect> = ArrayList<Rect>()
  var tileEntries: ArrayList<DeskEntry> = ArrayList<DeskEntry>()
  var hoverTab: Int32 = -1
  var hoverTile: Int32 = -1
  var hoverBtn: Int32 = 0

  var refreshRect: Rect = Rect(0, 0, 0, 0)
  var undoRect: Rect = Rect(0, 0, 0, 0)
  var sweepRect: Rect = Rect(0, 0, 0, 0)
  var lockRect: Rect = Rect(0, 0, 0, 0)
  var gearRect: Rect = Rect(0, 0, 0, 0)

  var pressTile: Int32 = -1
  var dragging: Bool = false
  var dragFrom: Int32 = -1
  var dragTo: Int32 = -1
  var dragCX: Int32 = 0
  var dragCY: Int32 = 0
  var lastDragTick: UInt32 = 0
  var pressSX: Int32 = 0
  var pressSY: Int32 = 0

  var pressTab: Int32 = -1
  var tabDragging: Bool = false
  var tabDragFrom: Int32 = -1
  var tabDragTo: Int32 = -1
  var tabDragCX: Int32 = 0
  var tabDragCY: Int32 = 0
  var lastTabTick: UInt32 = 0

  var movingWin: Bool = false
  var movedWin: Bool = false
  var dragOffX: Int32 = 0
  var dragOffY: Int32 = 0

  var resizing: Bool = false
  var resizeEdge: Int32 = 0
  var resizeBaseX: Int32 = 0
  var resizeBaseY: Int32 = 0
  var resizeBaseW: Int32 = 0
  var resizeBaseH: Int32 = 0

  init(st: Storage, desk: DeskService) {
    super()
    this.st = st
    this.desk = desk
    loadSettings()
    selected = st.setting("ui.desk.tab.selected", "")
  }

  func loadSettings(): Unit {
    alpha = clampF(st.doubleSetting("ui.desk.alpha", 0.78), 0.1, 1.0)
    locked = st.setting("ui.desk.locked", "true") != "false"
    singleClick = st.setting("ui.desk.click", "single") != "double"
  }

  func enabled(): Bool {
    return desk.enabled()
  }

  func modeOf(group: String): Int32 {
    let v = st.setting("ui.desk.view." + group, "LARGE")
    if (v == "LIST") {
      return 0
    }
    if (v == "SMALL") {
      return 1
    }
    return 2
  }

  func modeLabel(m: Int32): String {
    if (m == 0) { return "列表" }
    if (m == 1) { return "小图标" }
    return "大图标"
  }

  func iconSizeOf(mode: Int32): Int32 {
    if (mode == 0) { return 18 }
    if (mode == 1) { return 28 }
    return 52
  }

  func cellWOf(mode: Int32): Int32 {
    if (mode == 0) { return 0 }
    if (mode == 1) { return 84 }
    return 112
  }

  func cellHOf(mode: Int32): Int32 {
    if (mode == 0) { return 30 }
    if (mode == 1) { return 74 }
    return 98
  }

  /* ---------- 显示 / 刷新 ---------- */

  func showPanel(): Unit {
    var nw = Int32(st.intSetting("ui.desk.w", 420))
    var nh = Int32(st.intSetting("ui.desk.h", 420))
    if (nw < 280) { nw = 280 }
    if (nh < 220) { nh = 220 }
    let wa = workArea()
    let wx = Int32(Float64(wa.left) / Float64(UI_SCALE))
    let wy = Int32(Float64(wa.top) / Float64(UI_SCALE))
    let ww = Int32(Float64(wa.right - wa.left) / Float64(UI_SCALE))
    let wh = Int32(Float64(wa.bottom - wa.top) / Float64(UI_SCALE))
    var nx = wx + ww - nw - 24
    var ny = wy + 24
    let sx = st.setting("ui.desk.x", "-1")
    let sy = st.setting("ui.desk.y", "-1")
    let px = parseI(sx, -1)
    let py = parseI(sy, -1)
    if (px >= 0 && py >= 0) {
      nx = Int32(px)
      ny = Int32(py)
    }
    if (nx > wx + ww - nw) { nx = wx + ww - nw }
    if (ny > wy + wh - nh) { ny = wy + wh - nh }
    if (nx < wx) { nx = wx }
    if (ny < wy) { ny = wy }
    x = nx
    y = ny
    w = nw
    h = nh
    if (destroyed || hwnd.isNull()) {
      if (!create("ZHexDesk", "零进制 桌面助手", EX_LAYERED | EX_TOOLWINDOW, nx, ny, nw, nh)) {
        return
      }
    } else {
      unsafe {
        SetWindowPos(hwnd, HWND_TOP, Int32(Float32(x) * scale), Int32(Float32(y) * scale),
          Int32(Float32(w) * scale), Int32(Float32(h) * scale), SWP_NOZORDER | SWP_NOACTIVATE)
      }
    }
    search = Field("")
    searchFocused = false
    hoverClear = false
    refresh()
    show(false)
    visible = true
    toBottom()
    repaint()
  }

  func previewAlpha(a: Float64): Unit {
    alpha = clampF(a, 0.1, 1.0)
    if (visible) {
      repaint()
    }
  }

  func setSingleClick(v: Bool): Unit {
    singleClick = v
  }

  func hidePanel(): Unit {
    persistGeometry()
    hide()
    visible = false
    searchFocused = false
    search.composing = ""
  }

  func refresh(): Unit {
    let old = selected
    groups = desk.grouped()
    tabHits.clear()
    var found = false
    for (g in groups) {
      if (g.name == old) {
        found = true
      }
    }
    if (!found) {
      selected = if (groups.isEmpty()) { "" } else { groups[0].name }
      scrollY = 0
    }
    let viewH = contentBottom() - contentTop()
    let total = contentHeight(Int64(visibleEntries().size))
    let maxScroll: Int32 = if (total > viewH) { total - viewH } else { 0 }
    if (scrollY > maxScroll) { scrollY = maxScroll }
    if (scrollY < 0) { scrollY = 0 }
    if (visible) {
      repaint()
    }
  }

  func persistGeometry(): Unit {
    st.putSetting("ui.desk.x", x.toString())
    st.putSetting("ui.desk.y", y.toString())
    st.putSetting("ui.desk.w", w.toString())
    st.putSetting("ui.desk.h", h.toString())
  }

  func currentEntries(): ArrayList<DeskEntry> {
    for (g in groups) {
      if (g.name == selected) {
        return g.entries
      }
    }
    return ArrayList<DeskEntry>()
  }

  func searching(): Bool {
    return !search.text.trimAscii().isEmpty()
  }

  /** 跨分类过滤：按分组顺序平铺 */
  func searchEntries(): ArrayList<DeskEntry> {
    let out = ArrayList<DeskEntry>()
    let q = search.text.trimAscii()
    if (q.isEmpty()) {
      return out
    }
    for (g in groups) {
      for (e in g.entries) {
        if (queryHit(e.name, q)) {
          out.add(e)
        }
      }
    }
    return out
  }

  func visibleEntries(): ArrayList<DeskEntry> {
    if (searching()) {
      return searchEntries()
    }
    return currentEntries()
  }

  /** 拖拽中的预览顺序：被拖项实时插到 dragTo 槽位 */
  func previewEntries(): ArrayList<DeskEntry> {
    if (searching()) {
      return searchEntries()
    }
    let base = currentEntries()
    let n = Int64(base.size)
    if (!dragging || dragFrom < 0 || dragTo < 0) {
      return base
    }
    if (Int64(dragFrom) >= n || Int64(dragTo) >= n) {
      return base
    }
    let seq = ArrayList<DeskEntry>()
    var i: Int64 = 0
    while (i < n) {
      if (i != Int64(dragFrom)) {
        seq.add(base[i])
      }
      i++
    }
    let fin = ArrayList<DeskEntry>()
    let dest = Int64(dragTo)
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == dest) {
        fin.add(base[Int64(dragFrom)])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    return fin
  }

  /** tab 拖拽中的预览顺序：被拖 tab 实时插到 tabDragTo 槽位 */
  func previewGroups(): ArrayList<DeskGroup> {
    let n = Int64(groups.size)
    if (!tabDragging || tabDragFrom < 0 || tabDragTo < 0) {
      return groups
    }
    if (Int64(tabDragFrom) >= n || Int64(tabDragTo) >= n) {
      return groups
    }
    let seq = ArrayList<DeskGroup>()
    var i: Int64 = 0
    while (i < n) {
      if (i != Int64(tabDragFrom)) {
        seq.add(groups[i])
      }
      i++
    }
    let fin = ArrayList<DeskGroup>()
    let dest = Int64(tabDragTo)
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == dest) {
        fin.add(groups[Int64(tabDragFrom)])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    return fin
  }

  func showStatus(t: String): Unit {
    status = t
    repaint()
  }

  /* ---------- 绘制 ---------- */

  func pad(): Int32 {
    return 12
  }

  func headerTop(): Int32 {
    return 12
  }

  func headerH(): Int32 {
    return 30
  }

  func tabsTop(): Int32 {
    return searchTop() + searchH() + 8
  }

  func searchTop(): Int32 {
    return headerTop() + headerH() + 8
  }

  func searchH(): Int32 {
    return 30
  }

  func tabChipH(): Int32 {
    return 26
  }

  func contentTop(): Int32 {
    return tabHitsBottom() + 8
  }

  func tabHitsBottom(): Int32 {
    var y = tabsTop() + tabChipH()
    for (t in tabHits) {
      if (t.rect.y + t.rect.h > y) {
        y = t.rect.y + t.rect.h
      }
    }
    return y
  }

  func statusHeight(): Int32 {
    if (status.isEmpty()) {
      return 0
    }
    let p = Painter(1, 1, scale)
    let lines = wrapLines(p, status, w - pad() * 2, 11, 3)
    p.dispose()
    return Int32(lines.size) * 15 + 4
  }

  func contentBottom(): Int32 {
    return h - pad() - statusHeight()
  }

  public override func onPaint(p: Painter): Unit {
    let a = Int32(alpha * 255.0 + 0.5)
    // 标题栏保持不透明，与设置窗一致；只有窗体内容区随不透明度变化
    paintChrome(p, w, h, 10, headerTop() + headerH() + 4, argb(a, THEME_BG_RGB), C_TITLE_BG)
    p.strokeRound(1, 1, w - 2, h - 2, 9, if (locked) { C_STROKE } else { C_ACCENT }, 1)

    p.fillRound(pad(), headerTop(), w - pad() * 2, headerH(), 6, C_TITLE_BG)
    let bs: Int32 = 26
    let gap: Int32 = 4
    gearRect = Rect(w - pad() - 6 - bs, headerTop() + 2, bs, bs)
    lockRect = Rect(gearRect.x - gap - bs, gearRect.y, bs, bs)
    sweepRect = Rect(lockRect.x - gap - bs, lockRect.y, bs, bs)
    undoRect = Rect(sweepRect.x - gap - bs, sweepRect.y, bs, bs)
    refreshRect = Rect(undoRect.x - gap - bs, undoRect.y, bs, bs)
    p.text("桌面助手", pad() + 8, headerTop(), refreshRect.x - pad() - 12, headerH(), 13, C_TITLE_TEXT, true, 0, true)
    if (hoverBtn == 1) { p.fillRound(refreshRect.x, refreshRect.y, bs, bs, 4, C_TITLE_HOVER) }
    drawRefresh(p, refreshRect.x + bs / 2, refreshRect.y + bs / 2, 14, if (hoverBtn == 1) { C_TITLE_TEXT } else { C_TITLE_ICON })
    if (hoverBtn == 5) { p.fillRound(undoRect.x, undoRect.y, bs, bs, 4, C_TITLE_HOVER) }
    drawUndo(p, undoRect.x + bs / 2, undoRect.y + bs / 2, 14, if (hoverBtn == 5) { C_TITLE_TEXT } else { C_TITLE_ICON })
    if (hoverBtn == 2) { p.fillRound(sweepRect.x, sweepRect.y, bs, bs, 4, C_TITLE_HOVER) }
    drawSweep(p, sweepRect.x + bs / 2, sweepRect.y + bs / 2, 14, if (hoverBtn == 2) { C_TITLE_TEXT } else { C_TITLE_ICON })
    if (hoverBtn == 3) { p.fillRound(lockRect.x, lockRect.y, bs, bs, 4, C_TITLE_HOVER) }
    drawLock(p, lockRect.x + bs / 2, lockRect.y + bs / 2, 14, locked, if (hoverBtn == 3) { C_TITLE_TEXT } else { C_TITLE_ICON })
    if (hoverBtn == 4) { p.fillRound(gearRect.x, gearRect.y, bs, bs, 4, C_TITLE_HOVER) }
    drawSliders(p, gearRect.x + bs / 2, gearRect.y + bs / 2, 14, if (hoverBtn == 4) { C_TITLE_TEXT } else { C_TITLE_ICON })

    paintSearch(p)
    paintTabs(p)
    paintContent(p)
    paintStatus(p)
    paintTabGhost(p)

    let tipY = tabsTop() - 2
    if (hoverBtn == 1) {
      drawTip(p, refreshRect.x + bs / 2, tipY, "刷新", w)
    } else if (hoverBtn == 5) {
      drawTip(p, undoRect.x + bs / 2, tipY, "撤销上次收纳", w)
    } else if (hoverBtn == 2) {
      drawTip(p, sweepRect.x + bs / 2, tipY, "收纳桌面文件", w)
    } else if (hoverBtn == 3) {
      drawTip(p, lockRect.x + bs / 2, tipY, if (locked) { "解锁" } else { "锁定" }, w)
    } else if (hoverBtn == 4) {
      drawTip(p, gearRect.x + bs / 2, tipY, "设置", w)
    }
  }

  func paintSearch(p: Painter): Unit {
    let x = pad()
    let y = searchTop()
    let fw = w - pad() * 2
    searchRect = Rect(x, y, fw, searchH())
    drawField(p, search, x, y, fw, searchH(), searchFocused, true)
    if (search.text.isEmpty() && search.composing.isEmpty()) {
      p.text("搜索名称…", x + 10, y, fw - 40, searchH(), 12, C_TEXT3, false, 0, true)
      searchClearRect = Rect(0, 0, 0, 0)
    } else {
      searchClearRect = Rect(x + fw - 26, y + 5, 20, 20)
      if (hoverClear) {
        p.fillRound(searchClearRect.x, searchClearRect.y, searchClearRect.w, searchClearRect.h, 4, C_CARD_HOVER)
      }
      drawClose(p, searchClearRect.x + 10, searchClearRect.y + 10, 7, C_TEXT2)
    }
  }

  func paintTabs(p: Painter): Unit {
    tabHits.clear()
    if (searching()) {
      let n = Int64(searchEntries().size)
      p.text("找到 ${n} 项 · Esc 清除", pad() + 2, tabsTop(), w - pad() * 2, tabChipH(), 12, C_TEXT2, false, 0, true)
      return
    }
    let vis = previewGroups()
    if (vis.isEmpty()) {
      return
    }
    var tx = pad()
    var ty = tabsTop()
    var i: Int64 = 0
    while (i < Int64(vis.size)) {
      let g = vis[i]
      let label = "${g.name} ${g.entries.size}"
      let tw = 24 + p.measure(label, 12, g.name == selected)
      if (tx + tw > w - pad() && tx > pad()) {
        tx = pad()
        ty += tabChipH() + 4
      }
      let r = Rect(tx, ty, tw, tabChipH())
      let hit = DeskTabHit()
      hit.rect = r
      hit.group = g.name
      tabHits.add(hit)
      if (tabDragging && i == Int64(tabDragTo)) {
        p.fillRound(r.x, r.y, r.w, r.h, 4, C_ACCENT_SOFT)
        p.strokeRound(r.x, r.y, r.w, r.h, 4, C_ACCENT, 1)
        tx += tw + 6
        i++
        continue
      }
      let active = g.name == selected
      if (dragging && !tabDragging && hoverTab == Int32(i)) {
        p.fillRound(r.x, r.y, r.w, r.h, 4, C_ACCENT_SOFT)
        p.strokeRound(r.x, r.y, r.w, r.h, 4, C_ACCENT, 1)
        p.text(label, r.x, r.y, r.w, r.h, 12, C_ACCENT_TEXT, true, 1, true)
        tx += tw + 6
        i++
        continue
      }
      if (active) {
        p.fillRound(r.x, r.y, r.w, r.h, 4, C_ACCENT_SOFT)
      } else if (!tabDragging && hoverTab == Int32(i)) {
        p.fillRound(r.x, r.y, r.w, r.h, 4, C_CARD_HOVER)
      }
      p.text(label, r.x, r.y, r.w, r.h, 12, if (active) { C_ACCENT_TEXT } else { C_TEXT2 }, active, 1, true)
      tx += tw + 6
      i++
    }
  }

  func paintContent(p: Painter): Unit {
    tileHits.clear()
    tileEntries.clear()
    let top = contentTop()
    let bottom = contentBottom()
    if (groups.isEmpty()) {
      let msg = if (desk.baseDir().isEmpty()) {
        "尚未指定托管目录\n请在 设置 → 桌面助手 里选择目录并开启"
      } else {
        "托管目录为空：把文件从资源管理器拖进来，或点右上角收纳按钮从桌面搬入"
      }
      drawWrapped(p, msg, pad() + 8, top + 8, w - pad() * 2 - 16, 12, C_TEXT2, 0, 4, 20)
      return
    }
    let entries = previewEntries()
    if (entries.isEmpty()) {
      let msg = if (searching()) { "没有匹配项" } else { "（空）" }
      p.text(msg, pad() + 8, top + 8, w - pad() * 2, 20, 12, C_TEXT2, false, 0, true)
      return
    }
    let mode = modeOf(selected)
    p.clip(pad(), top, w - pad() * 2, bottom - top)
    if (mode == 0) {
      var y = top + 8 - scrollY
      var i: Int64 = 0
      while (i < Int64(entries.size)) {
        let r = Rect(pad() + 2, y, w - pad() * 2 - 4, 28)
        tileHits.add(r)
        tileEntries.add(entries[i])
        if (y + 28 > top && y < bottom) {
          paintRow(p, r, entries[i], Int32(i))
        }
        y += 30
        i++
      }
    } else {
      let cw = cellWOf(mode)
      let ch = cellHOf(mode)
      // 列数随窗口宽度自适应
      let avail = w - pad() * 2 - 4
      var cols: Int64 = Int64(avail / cw)
      if (cols < 1) { cols = 1 }
      let gridW = Int32(cols) * cw
      let left = pad() + 2 + (avail - gridW) / 2
      var i: Int64 = 0
      while (i < Int64(entries.size)) {
        let col = Int32(i % cols)
        let row = Int32(i / cols)
        let rx = left + col * cw
        let ry = top + 8 - scrollY + row * (ch + 8)
        let r = Rect(rx + 4, ry, cw - 8, ch)
        tileHits.add(r)
        tileEntries.add(entries[i])
        if (ry + ch > top && ry < bottom) {
          paintCell(p, r, entries[i], Int32(i), mode)
        }
        i++
      }
    }
    p.unclip()
    paintScrollbar(p, top, bottom)
    paintGhost(p)
  }

  func paintRow(p: Painter, r: Rect, e: DeskEntry, idx: Int32): Unit {
    if (dragging && idx == dragTo) {
      p.fillRound(r.x, r.y, r.w, r.h, 6, C_ACCENT_SOFT)
      p.strokeRound(r.x, r.y, r.w, r.h, 6, C_ACCENT, 1)
      return
    }
    if (!dragging && hoverTile == idx) {
      p.fillRound(r.x, r.y, r.w, r.h, 6, C_CARD_HOVER)
    }
    drawEntryIcon(p, e, r.x + 8, r.y + 5, 18, false)
    p.text(e.name, r.x + 8 + 18 + 8, r.y, r.w - 42, r.h, 12, C_TEXT, false, 0, true)
  }

  func paintCell(p: Painter, r: Rect, e: DeskEntry, idx: Int32, mode: Int32): Unit {
    if (dragging && idx == dragTo) {
      p.fillRound(r.x, r.y, r.w, r.h, 8, C_ACCENT_SOFT)
      p.strokeRound(r.x, r.y, r.w, r.h, 8, C_ACCENT, 1)
      return
    }
    let hover = !dragging && hoverTile == idx
    p.fillRound(r.x, r.y, r.w, r.h, 8, if (hover) { C_CARD_HOVER } else { C_CARD })
    let isz = iconSizeOf(mode)
    let ix = r.x + (r.w - isz) / 2
    let iy = r.y + 8
    drawEntryIcon(p, e, ix, iy, isz, mode == 2)
    drawWrapped(p, e.name, r.x + 4, iy + isz + 4, r.w - 8, 11, C_TEXT, 1, 2, 13)
  }

  func drawEntryIcon(p: Painter, e: DeskEntry, x: Int32, y: Int32, sz: Int32, large: Bool): Unit {
    if (e.directory) {
      p.fillRound(x + sz / 10, y + sz / 5, sz - sz / 5, sz - sz * 3 / 10, 3, C_ACCENT_SOFT)
      p.strokeRound(x + sz / 10, y + sz / 5, sz - sz / 5, sz - sz * 3 / 10, 3, C_ACCENT, 1)
      p.fillRect(x + sz / 10, y + sz / 5 - 2, (sz - sz / 5) / 2, 3, C_ACCENT_SOFT)
      return
    }
    if (e.group == "图片") {
      let img = loadImage(e.path)
      if (!img.isNull()) {
        let iw = imageWidth(img)
        let ih = imageHeight(img)
        if (iw > 0 && ih > 0) {
          let tw = if (large) { sz } else { sz }
          let th = if (large) { sz } else { sz }
          var dw = tw
          var dh = Int32(Float64(ih) * Float64(tw) / Float64(iw))
          if (dh > th) {
            dh = th
            dw = Int32(Float64(iw) * Float64(th) / Float64(ih))
          }
          p.thumb(e.path, x + (tw - dw) / 2, y + (th - dh) / 2, dw, dh)
          return
        }
      }
    }
    let hic = fileIcon(e.path)
    if (!hic.isNull()) {
      p.icon(hic, x, y, sz)
      return
    }
    p.fillRound(x, y, sz, sz, sz * 22 / 100, C_ACCENT)
    var initial = "?"
    let rs = e.name.toRuneArray()
    if (rs.size > 0) {
      initial = rs[0].toString().toAsciiUpper()
    }
    p.text(initial, x, y, sz, sz, sz * 4 / 10, C_ACCENT_INK, true, 1, true)
  }

  func paintScrollbar(p: Painter, top: Int32, bottom: Int32): Unit {
    let entries = visibleEntries()
    if (entries.isEmpty()) {
      return
    }
    let total = contentHeight(entries.size)
    let view = bottom - top
    if (total <= view) {
      return
    }
    let barX = w - pad() - 4
    let trackTop = top + 2
    let trackH = view - 4
    p.fillRound(barX, trackTop, 3, trackH, 2, C_HAIRLINE)
    let thumbH = Int32(Float64(trackH) * Float64(view) / Float64(total))
    var thumbY = trackTop
    if (total > view) {
      thumbY = trackTop + Int32(Float64(trackH - thumbH) * Float64(scrollY) / Float64(total - view))
    }
    p.fillRound(barX, thumbY, 3, thumbH, 2, C_SCROLL_THUMB)
  }

  func contentHeight(count: Int64): Int32 {
    let mode = modeOf(selected)
    if (mode == 0) {
      return Int32(count) * 30 + 8
    }
    let cw = cellWOf(mode)
    let ch = cellHOf(mode)
    let avail = w - pad() * 2 - 4
    var cols: Int64 = Int64(avail / cw)
    if (cols < 1) { cols = 1 }
    let rows = (count + cols - 1) / cols
    return Int32(rows) * (ch + 8) + 8
  }

  func paintStatus(p: Painter): Unit {
    if (status.isEmpty()) {
      return
    }
    drawWrapped(p, status, pad() + 4, h - pad() - statusHeight() + 2, w - pad() * 2 - 8,
      11, C_TEXT2, 0, 3, 15)
  }

  /* ---------- 交互 ---------- */

  func edgeAt(cx: Int32, cy: Int32): Int32 {
    var e: Int32 = 0
    if (cx <= 8) { e |= 1 }
    if (cx >= w - 8) { e |= 2 }
    if (cy <= 8) { e |= 4 }
    if (cy >= h - 8) { e |= 8 }
    return e
  }

  func tabHit(cx: Int32, cy: Int32): Int32 {
    var i: Int64 = 0
    while (i < Int64(tabHits.size)) {
      if (tabHits[i].rect.contains(cx, cy)) {
        return Int32(i)
      }
      i++
    }
    return -1
  }

  func tileHit(cx: Int32, cy: Int32): Int32 {
    if (cy < contentTop() || cy > contentBottom()) {
      return -1
    }
    var i: Int64 = 0
    while (i < Int64(tileHits.size)) {
      if (tileHits[i].contains(cx, cy)) {
        return Int32(i)
      }
      i++
    }
    return -1
  }

  /** 拖拽落点：取最近槽位，网格间隙、行尾、末尾空白都能吸附 */
  func nearestTile(cx: Int32, cy: Int32): Int32 {
    if (cx < 0 || cy < 0 || cx >= w || cy >= h) {
      return -1
    }
    var best: Int32 = -1
    var bestD: Int64 = -1
    var i: Int64 = 0
    while (i < Int64(tileHits.size)) {
      let r = tileHits[i]
      var dx: Int64 = 0
      if (cx < r.x) {
        dx = Int64(r.x - cx)
      } else if (cx >= r.x + r.w) {
        dx = Int64(cx - (r.x + r.w - 1))
      }
      var dy: Int64 = 0
      if (cy < r.y) {
        dy = Int64(r.y - cy)
      } else if (cy >= r.y + r.h) {
        dy = Int64(cy - (r.y + r.h - 1))
      }
      let d = dx * dx + dy * dy
      if (bestD < 0 || d < bestD) {
        bestD = d
        best = Int32(i)
      }
      i++
    }
    return best
  }

  /** tab 拖拽落点：取最近 tab 中心，支持换行 */
  func nearestTab(cx: Int32, cy: Int32): Int32 {
    if (tabHits.isEmpty()) {
      return -1
    }
    var best: Int32 = -1
    var bestD: Int64 = -1
    var i: Int64 = 0
    while (i < Int64(tabHits.size)) {
      let r = tabHits[i].rect
      let dx = Int64(cx - (r.x + r.w / 2))
      let dy = Int64(cy - (r.y + r.h / 2))
      let d = dx * dx + dy * dy
      if (bestD < 0 || d < bestD) {
        bestD = d
        best = Int32(i)
      }
      i++
    }
    return best
  }

  func cancelDrag(): Unit {
    dragging = false
    dragFrom = -1
    dragTo = -1
    hoverTab = -1
    pressTile = -1
    repaint()
  }

  func commitDrag(): Unit {
    if (!dragging || dragFrom < 0 || dragTo < 0) {
      return
    }
    let from = Int64(dragFrom)
    let to = Int64(dragTo)
    dragging = false
    dragFrom = -1
    dragTo = -1
    let base = currentEntries()
    let n = Int64(base.size)
    if (from >= n || to >= n || from == to) {
      repaint()
      return
    }
    let seq = ArrayList<DeskEntry>()
    var i: Int64 = 0
    while (i < n) {
      if (i != from) {
        seq.add(base[i])
      }
      i++
    }
    let fin = ArrayList<DeskEntry>()
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == to) {
        fin.add(base[from])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    let names = ArrayList<String>()
    for (e in fin) {
      names.add(e.name)
    }
    desk.saveOrder(selected, names)
    refresh()
  }

  func cancelTabDrag(): Unit {
    tabDragging = false
    tabDragFrom = -1
    tabDragTo = -1
    pressTab = -1
    repaint()
  }

  func commitTabDrag(from0: Int32, to0: Int32): Unit {
    tabDragging = false
    tabDragFrom = -1
    tabDragTo = -1
    let from = Int64(from0)
    let to = Int64(to0)
    let n = Int64(groups.size)
    if (from < 0 || to < 0 || from >= n || to >= n || from == to) {
      repaint()
      return
    }
    let seq = ArrayList<DeskGroup>()
    var i: Int64 = 0
    while (i < n) {
      if (i != from) {
        seq.add(groups[i])
      }
      i++
    }
    let fin = ArrayList<DeskGroup>()
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == to) {
        fin.add(groups[from])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    groups = fin
    let names = ArrayList<String>()
    for (g in fin) {
      names.add(g.name)
    }
    desk.saveTabOrder(names)
    repaint()
  }

  func paintTabGhost(p: Painter): Unit {
    if (!tabDragging || tabDragFrom < 0) {
      return
    }
    if (Int64(tabDragFrom) >= Int64(groups.size)) {
      return
    }
    let g = groups[Int64(tabDragFrom)]
    let label = "${g.name} ${g.entries.size}"
    let gw = 24 + p.measure(label, 12, true)
    let gh = tabChipH()
    let gx = tabDragCX - gw / 2
    let gy = tabDragCY - gh / 2
    p.fillRound(gx + 3, gy + 5, gw, gh, 6, 0x40000000)
    p.fillRound(gx, gy, gw, gh, 6, argb(0xF0, THEME_BG_RGB))
    p.strokeRound(gx, gy, gw, gh, 6, C_ACCENT, 1)
    p.text(label, gx, gy, gw, gh, 12, C_ACCENT_TEXT, true, 1, true)
  }

  func paintGhost(p: Painter): Unit {
    if (!dragging || dragFrom < 0) {
      return
    }
    let base = currentEntries()
    if (Int64(dragFrom) >= Int64(base.size)) {
      return
    }
    let mode = modeOf(selected)
    let gw = if (mode == 0) { w - pad() * 2 - 4 } else { cellWOf(mode) - 8 }
    let gh = if (mode == 0) { Int32(28) } else { cellHOf(mode) }
    let gx = dragCX - gw / 2
    let gy = dragCY - gh / 2
    p.fillRound(gx + 3, gy + 6, gw, gh, 8, 0x40000000)
    p.fillRound(gx, gy, gw, gh, 8, argb(0xF0, THEME_BG_RGB))
    let r = Rect(gx, gy, gw, gh)
    if (mode == 0) {
      paintRow(p, r, base[Int64(dragFrom)], -1)
    } else {
      paintCell(p, r, base[Int64(dragFrom)], -1, mode)
    }
    p.strokeRound(gx, gy, gw, gh, 8, C_ACCENT, 1)
  }

  func curScreen(): (Int32, Int32) {
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    return (Int32(Float64(sp.x) / Float64(UI_SCALE)), Int32(Float64(sp.y) / Float64(UI_SCALE)))
  }

  public override func onMove(cx: Int32, cy: Int32): Unit {
    if (resizing) {
      let (sx, sy) = curScreen()
      applyResize(sx, sy)
      return
    }
    if (pressed && pressTab >= 0) {
      let (sx, sy) = curScreen()
      if (!tabDragging) {
        let dx = sx - pressSX
        let dy = sy - pressSY
        if (dx * dx + dy * dy > 36) {
          tabDragging = true
          tabDragFrom = pressTab
          tabDragTo = pressTab
        }
      }
      if (tabDragging) {
        tabDragCX = cx
        tabDragCY = cy
        let t = nearestTab(cx, cy)
        let changed = t >= 0 && t != tabDragTo
        if (changed) {
          tabDragTo = t
        }
        let now = unsafe { GetTickCount() }
        if (changed || now - lastTabTick >= 16) {
          lastTabTick = now
          repaint()
        }
        cursor(IDC_SIZEALL)
      }
      return
    }
    if (pressed && pressTile >= 0 && !searching()) {
      let (sx, sy) = curScreen()
      if (!dragging) {
        let dx = sx - pressSX
        let dy = sy - pressSY
        if (dx * dx + dy * dy > 36) {
          dragging = true
          dragFrom = pressTile
          dragTo = pressTile
        }
      }
      if (dragging) {
        dragCX = cx
        dragCY = cy
        // 悬停在页签上 = 归类目标，此时不做格内重排
        let tg = tabHit(cx, cy)
        let t = if (tg >= 0) { Int32(-1) } else { nearestTile(cx, cy) }
        let changed = t != dragTo || tg != hoverTab
        dragTo = t
        hoverTab = tg
        let now = unsafe { GetTickCount() }
        if (changed || now - lastDragTick >= 16) {
          lastDragTick = now
          repaint()
        }
        cursor(IDC_SIZEALL)
      }
      return
    }
    if (pressed && movingWin) {
      let (sx, sy) = curScreen()
      let nx = sx - dragOffX
      let ny = sy - dragOffY
      if (nx != x || ny != y) {
        moveTo(nx, ny)
        movedWin = true
      }
      return
    }
    let hc = !search.text.isEmpty() && searchClearRect.contains(cx, cy)
    let overSearch = searchRect.contains(cx, cy) && !hc
    if (hc != hoverClear) {
      hoverClear = hc
      repaint()
    }
    var hb: Int32 = 0
    if (refreshRect.contains(cx, cy)) { hb = 1 }
    else if (undoRect.contains(cx, cy)) { hb = 5 }
    else if (sweepRect.contains(cx, cy)) { hb = 2 }
    else if (lockRect.contains(cx, cy)) { hb = 3 }
    else if (gearRect.contains(cx, cy)) { hb = 4 }
    let ht = tabHit(cx, cy)
    let he = tileHit(cx, cy)
    if (hb != hoverBtn || ht != hoverTab || he != hoverTile) {
      hoverBtn = hb
      hoverTab = ht
      hoverTile = he
      repaint()
    }
    if (!locked) {
      let e = edgeAt(cx, cy)
      let l = (e & 1) != 0
      let r = (e & 2) != 0
      let t = (e & 4) != 0
      let b = (e & 8) != 0
      if ((l && t) || (r && b)) {
        cursor(IDC_SIZENWSE)
      } else if ((r && t) || (l && b)) {
        cursor(IDC_SIZENESW)
      } else if (l || r) {
        cursor(IDC_SIZEWE)
      } else if (t || b) {
        cursor(IDC_SIZENS)
      } else if (hb != 0 || ht >= 0 || he >= 0) {
        cursor(IDC_HAND)
      } else {
        cursor(IDC_ARROW)
      }
    } else if (hb != 0 || ht >= 0 || he >= 0) {
      cursor(IDC_HAND)
    } else {
      cursor(IDC_ARROW)
    }
    if (overSearch) {
      cursor(IDC_IBEAM)
    } else if (hc) {
      cursor(IDC_HAND)
    }
  }

  public override func onDown(cx: Int32, cy: Int32): Unit {
    if (searchRect.contains(cx, cy)) {
      searchFocused = true
      unsafe { SetFocus(hwnd) }
      if (!search.text.isEmpty() && searchClearRect.contains(cx, cy)) {
        search = Field("")
        scrollY = 0
      } else {
        search.placeCaretAt(cx, searchRect.x + 10, search.scroll)
      }
      repaint()
      return
    }
    if (searchFocused) {
      searchFocused = false
      search.composing = ""
      repaint()
    }
    if (!locked) {
      let e = edgeAt(cx, cy)
      if (e != 0) {
        resizing = true
        resizeEdge = e
        resizeBaseX = x
        resizeBaseY = y
        resizeBaseW = w
        resizeBaseH = h
        let (sx, sy) = curScreen()
        pressSX = sx
        pressSY = sy
        return
      }
    }
    if (gearRect.contains(cx, cy)) {
      opener.openSettings()
      return
    }
    if (lockRect.contains(cx, cy)) {
      setLocked(!locked)
      return
    }
    if (sweepRect.contains(cx, cy)) {
      confirmSweep()
      return
    }
    if (undoRect.contains(cx, cy)) {
      undoLastCollection()
      return
    }
    if (refreshRect.contains(cx, cy)) {
      refresh()
      return
    }
    let ht = tabHit(cx, cy)
    if (ht >= 0) {
      selected = tabHits[Int64(ht)].group
      scrollY = 0
      st.putSetting("ui.desk.tab.selected", selected)
      pressTab = ht
      tabDragging = false
      tabDragFrom = -1
      tabDragTo = -1
      let (sx, sy) = curScreen()
      pressSX = sx
      pressSY = sy
      repaint()
      return
    }
    let he = tileHit(cx, cy)
    if (he >= 0) {
      pressTile = he
      dragging = false
      dragFrom = -1
      dragTo = -1
      let (sx, sy) = curScreen()
      pressSX = sx
      pressSY = sy
      return
    }
    if (!locked && cy <= headerTop() + headerH()) {
      movingWin = true
      movedWin = false
      let (sx, sy) = curScreen()
      dragOffX = sx - x
      dragOffY = sy - y
      return
    }
    pressTile = -1
  }

  public override func onUp(cx: Int32, cy: Int32): Unit {
    if (resizing) {
      resizing = false
      persistGeometry()
      return
    }
    if (pressTab >= 0) {
      let from = tabDragFrom
      let to = tabDragTo
      let wasDragging = tabDragging
      pressTab = -1
      tabDragging = false
      if (wasDragging) {
        if (cx < 0 || cy < 0 || cx >= w || cy >= h) {
          tabDragFrom = -1
          tabDragTo = -1
          repaint()
        } else {
          commitTabDrag(from, to)
        }
      }
      return
    }
    if (pressTile >= 0) {
      let idx = pressTile
      pressTile = -1
      if (dragging) {
        // 落在页签上 = 归入该分类
        let tg = tabHit(cx, cy)
        if (tg >= 0 && idx >= 0 && idx < Int32(tileEntries.size)) {
          let target = tabHits[Int64(tg)].group
          let name = tileEntries[Int64(idx)].name
          dragging = false
          dragFrom = -1
          dragTo = -1
          hoverTab = -1
          if (target != selected) {
            let err = desk.assignEntry(name, target)
            if (!err.isEmpty()) {
              showInfo("归类失败", err)
            } else {
              showStatus("已将“${name}”归入“${target}”")
            }
          }
          refresh()
          repaint()
          return
        }
        // 拖到窗口外松手 = 取消
        if (cx < 0 || cy < 0 || cx >= w || cy >= h) {
          cancelDrag()
        } else {
          commitDrag()
        }
        repaint()
        return
      }
      if (singleClick && idx < Int32(tileEntries.size)) {
        openEntry(tileEntries[Int64(idx)])
      }
      repaint()
      return
    }
    if (movingWin) {
      movingWin = false
      if (movedWin) {
        persistGeometry()
      }
    }
  }

  public override func onDoubleClick(cx: Int32, cy: Int32): Unit {
    if (singleClick) {
      return
    }
    let he = tileHit(cx, cy)
    if (he >= 0 && he < Int32(tileEntries.size)) {
      openEntry(tileEntries[Int64(he)])
    }
  }

  public override func onRightUp(cx: Int32, cy: Int32): Unit {
    let ht = tabHit(cx, cy)
    if (ht >= 0) {
      tabMenu(tabHits[Int64(ht)].group)
      return
    }
    let he = tileHit(cx, cy)
    if (he >= 0 && he < Int32(tileEntries.size)) {
      entryMenu(tileEntries[Int64(he)])
    }
  }

  public override func onWheel(delta: Int32): Unit {
    let entries = visibleEntries()
    let viewH = contentBottom() - contentTop()
    let total = contentHeight(Int64(entries.size))
    let maxScroll: Int32 = if (total > viewH) { total - viewH } else { 0 }
    if (delta < 0) {
      scrollY += 48
    } else {
      scrollY -= 48
    }
    if (scrollY < 0) { scrollY = 0 }
    if (scrollY > maxScroll) { scrollY = maxScroll }
    repaint()
  }

  func applyResize(sx: Int32, sy: Int32): Unit {
    // 同快捷栏：以按下时的几何为基准，避免拖动中累积位移
    let dx = sx - pressSX
    let dy = sy - pressSY
    var nx = resizeBaseX
    var ny = resizeBaseY
    var nw = resizeBaseW
    var nh = resizeBaseH
    if ((resizeEdge & 2) != 0) {
      nw = resizeBaseW + dx
    }
    if ((resizeEdge & 1) != 0) {
      nw = resizeBaseW - dx
      nx = resizeBaseX + dx
    }
    if ((resizeEdge & 8) != 0) {
      nh = resizeBaseH + dy
    }
    if ((resizeEdge & 4) != 0) {
      nh = resizeBaseH - dy
      ny = resizeBaseY + dy
    }
    if (nw < 280) {
      if ((resizeEdge & 1) != 0) {
        nx -= 280 - nw
      }
      nw = 280
    }
    if (nh < 220) {
      if ((resizeEdge & 4) != 0) {
        ny -= 220 - nh
      }
      nh = 220
    }
    if (nw != w || nh != h || nx != x || ny != y) {
      x = nx
      y = ny
      setBounds(x, y, nw, nh)
    }
  }

  /* ---------- 行为 ---------- */

  func setLocked(v: Bool): Unit {
    locked = v
    st.putSetting("ui.desk.locked", if (v) { "true" } else { "false" })
    resizing = false
    repaint()
  }

  func openEntry(e: DeskEntry): Unit {
    let err = openTarget(e.path)
    if (!err.isEmpty()) {
      showInfo("打开失败", err)
    }
  }

  func confirmSweep(): Unit {
    let base = desk.baseDir()
    if (base.isEmpty()) {
      showStatus("尚未指定托管目录，请先在 设置 → 桌面助手 里选择目录")
      return
    }
    if (!askConfirm("收纳桌面文件",
      "把 Windows 桌面上当前的文件与文件夹一次性移入托管目录：\n" + base
      + "\n（不删除任何文件，桌面图标将归入此面板）", "开始收纳")) {
      return
    }
    showStatus("正在收纳桌面文件…")
    let r = desk.sweep()
    var msg = "已收纳 ${r.moved} 项"
    if (!r.failed.isEmpty()) {
      var head = r.failed
      if (Int64(r.failed.size) > 3) {
        head = ArrayList<String>()
        var i: Int64 = 0
        while (i < 3) {
          head.add(r.failed[i])
          i++
        }
      }
      var joined = ""
      for (f in head) {
        if (!joined.isEmpty()) {
          joined += "；"
        }
        joined += f
      }
      msg += "，失败 ${r.failed.size} 项：${joined}"
    }
    showStatus(msg)
    refresh()
  }

  func undoLastCollection(): Unit {
    let info = desk.lastBatch()
    if (info.id == 0 || info.count <= 0) {
      showStatus("没有可撤销的收纳记录")
      return
    }
    if (!askConfirm("撤销上次收纳",
      "将把最近一次收纳的 ${info.count} 项移回原位置：\n${info.timeText}"
      + "\n原位置已有同名项或文件已被移动/删除的会跳过。", "撤销")) {
      return
    }
    let r = desk.undoLast()
    var msg = "已移回 ${r.restored} 项"
    if (!r.failed.isEmpty()) {
      msg += "，跳过 ${r.failed.size} 项"
    }
    showStatus(msg)
    refresh()
  }

  public override func onKey(vk: Int32): Unit {
    if (vk == 0x1B && dragging) {
      cancelDrag()
      return
    }
    if (vk == 0x1B && tabDragging) {
      cancelTabDrag()
      return
    }
    if (!searchFocused || !search.composing.isEmpty()) {
      return
    }
    if (vk == 0x1B) {
      if (!search.text.isEmpty()) {
        search = Field("")
        scrollY = 0
        repaint()
      }
      return
    }
    if (vk == 0x08) {
      if (!search.text.isEmpty()) {
        search.backspace()
        scrollY = 0
        repaint()
      }
      return
    }
    if (vk == 0x2E) {
      search.delAt()
      scrollY = 0
      repaint()
      return
    }
    if (vk == 0x25) {
      search.caretLeft()
      repaint()
      return
    }
    if (vk == 0x27) {
      search.caretRight()
      repaint()
      return
    }
    if (vk == 0x24) {
      search.caret = 0
      repaint()
      return
    }
    if (vk == 0x23) {
      search.caret = Int64(search.text.toRuneArray().size)
      repaint()
      return
    }
    if (vk == 0x0D) {
      let es = searchEntries()
      if (!es.isEmpty()) {
        openEntry(es[0])
      }
      return
    }
  }

  public override func onChar(ch: UInt32): Unit {
    if (!searchFocused || ch < 32 || ch == 127) {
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
    scrollY = 0
    repaint()
  }

  public override func onImeStart(): Unit {
    if (searchFocused) {
      imePlace(hwnd, search.caretX, search.caretY, scale)
    }
  }

  public override func onImeComposition(flags: Int32): Unit {
    if (!searchFocused) {
      return
    }
    if ((flags & GCS_RESULTSTR) != 0) {
      let s = imeString(hwnd, GCS_RESULTSTR)
      if (!s.isEmpty()) {
        search.insert(s)
        lastImeTick = unsafe { GetTickCount() }
        scrollY = 0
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
    if (searchFocused) {
      searchFocused = false
      search.composing = ""
      repaint()
    }
  }

  /* ---------- 菜单 ---------- */

  func menuPos(): (Int32, Int32) {
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    return (sp.x, sp.y)
  }

  func tabMenu(group: String): Unit {
    let cur = modeOf(group)
    let items = ArrayList<MenuItemSpec>()
    let listSpec = menuSpec(1, "列表")
    listSpec.checked = cur == 0
    let smallSpec = menuSpec(2, "小图标")
    smallSpec.checked = cur == 1
    let largeSpec = menuSpec(3, "大图标")
    largeSpec.checked = cur == 2
    items.add(listSpec)
    items.add(smallSpec)
    items.add(largeSpec)
    items.add(menuSep())
    items.add(menuSpec(7, "新建分类…"))
    if (desk.isCustomGroup(group)) {
      items.add(menuSpec(8, "重命名分类…"))
      items.add(menuSpec(9, "删除分类"))
    }
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd >= 1 && cmd <= 3) {
      let mode = if (cmd == 1) { "LIST" } else if (cmd == 2) { "SMALL" } else { "LARGE" }
      st.putSetting("ui.desk.view." + group, mode)
      refresh()
    } else if (cmd == 7) {
      newGroupFromTab()
    } else if (cmd == 8) {
      renameGroupFromTab(group)
    } else if (cmd == 9) {
      removeGroupFromTab(group)
    }
  }

  func newGroupFromTab(): Unit {
    let v = askText("新建分类", "分类名称:", "", false)
    if (v.isEmpty()) {
      return
    }
    let err = desk.addGroup(v)
    if (!err.isEmpty()) {
      showInfo("新建分类失败", err)
      return
    }
    selected = v.trimAscii()
    scrollY = 0
    refresh()
  }

  func renameGroupFromTab(group: String): Unit {
    let v = askText("重命名分类", "新名称:", group, false)
    if (v.isEmpty() || v == group) {
      return
    }
    let err = desk.renameGroup(group, v)
    if (!err.isEmpty()) {
      showInfo("重命名失败", err)
      return
    }
    if (selected == group) {
      selected = v.trimAscii()
    }
    refresh()
  }

  func removeGroupFromTab(group: String): Unit {
    if (!askConfirm("删除分类",
      "删除分类“${group}”？\n不会删除任何文件，其中的条目将按扩展名归回默认分类。", "删除")) {
      return
    }
    let err = desk.removeGroup(group)
    if (!err.isEmpty()) {
      showInfo("删除失败", err)
      return
    }
    if (selected == group) {
      selected = ""
    }
    refresh()
  }

  func entryMenu(e: DeskEntry): Unit {
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "打开"))
    items.add(menuSpec(2, "重命名"))
    items.add(menuSpec(3, "打开文件所在位置"))
    items.add(menuSpec(4, "属性"))
    items.add(menuSep())
    let targets = ArrayList<String>()
    for (g in desk.allGroups()) {
      if (g != e.group) {
        targets.add(g)
      }
    }
    let move = menuSpec(20, "移到分类")
    var mid: Int32 = 100
    for (g in targets) {
      move.children.add(menuSpec(mid, g))
      mid++
    }
    move.children.add(menuSep())
    move.children.add(menuSpec(99, "新建分类…"))
    items.add(move)
    items.add(menuSep())
    items.add(menuSpec(5, "删除（移入回收站）"))
    items.add(menuSpec(6, "强制删除（不进回收站）"))
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd == 1) {
      openEntry(e)
    } else if (cmd == 2) {
      renameEntry(e)
    } else if (cmd == 3) {
      let err = openLocation(e.path)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
    } else if (cmd == 4) {
      let err = showProperties(e.path)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
    } else if (cmd == 5) {
      confirmDelete(e, false)
    } else if (cmd == 6) {
      confirmDelete(e, true)
    } else if (cmd == 99) {
      moveToNewGroup(e)
    } else if (cmd >= 100) {
      let ti = Int64(cmd - 100)
      if (ti >= 0 && ti < Int64(targets.size)) {
        moveToGroup(e, targets[ti])
      }
    }
  }

  func moveToGroup(e: DeskEntry, target: String): Unit {
    let err = desk.assignEntry(e.name, target)
    if (!err.isEmpty()) {
      showInfo("归类失败", err)
      return
    }
    showStatus("已将“${e.name}”归入“${target}”")
    refresh()
  }

  func moveToNewGroup(e: DeskEntry): Unit {
    let v = askText("新建分类", "分类名称:", "", false)
    if (v.isEmpty()) {
      return
    }
    let err = desk.addGroup(v)
    if (!err.isEmpty()) {
      showInfo("新建分类失败", err)
      return
    }
    let target = v.trimAscii()
    let err2 = desk.assignEntry(e.name, target)
    if (!err2.isEmpty()) {
      showInfo("归类失败", err2)
      return
    }
    showStatus("已新建分类“${target}”，并将“${e.name}”归入")
    refresh()
  }

  func renameEntry(e: DeskEntry): Unit {
    let v = askText("重命名", "新名称（真实改名）:", e.name, true)
    if (v.isEmpty() || v == e.name) {
      return
    }
    let err = desk.rename(e, v)
    if (!err.isEmpty()) {
      showInfo("重命名失败", err)
    } else {
      desk.migrateAssign(e.name, v.trimAscii(), e.group)
      refresh()
    }
  }

  func confirmDelete(e: DeskEntry, forever: Bool): Unit {
    let what = if (e.directory) { if (forever) { "目录及其全部内容" } else { "目录" } } else { "文件" }
    let msg = if (forever) {
      "永久删除该${what}，不进回收站、无法恢复：\n" + e.path
    } else {
      "将${what}移入回收站：\n" + e.path
    }
    if (!askConfirm(if (forever) { "永久删除" } else { "移入回收站" }, msg,
      if (forever) { "永久删除" } else { "移入回收站" })) {
      return
    }
    let err = if (forever) { deleteForever(e.path) } else { recyclePath(e.path) }
    if (!err.isEmpty()) {
      showInfo(if (forever) { "删除失败" } else { "移入回收站失败" }, err)
    }
    refresh()
  }

  public override func onDropFiles(paths: ArrayList<String>): Unit {
    if (desk.baseDir().isEmpty()) {
      showStatus("尚未指定托管目录，请先在 设置 → 桌面助手 里选择目录")
      return
    }
    showStatus("正在收纳 ${paths.size} 项…")
    let moved = desk.moveToBase(paths)
    if (moved > 0) {
      showStatus("已收纳 ${moved} 项")
    } else {
      showStatus("没有文件被收纳（可能已存在或不可访问）")
    }
    refresh()
  }

  public override func onActivate(): Unit {
    if (visible) {
      toBottom()
    }
  }
}