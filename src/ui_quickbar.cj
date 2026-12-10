package zhex

import std.collection.*
import std.convert.*

interface SettingsOpener {
  func openSettings(): Unit
}

class NoopOpener <: SettingsOpener {
  public func openSettings(): Unit {}
}

class LinkedEntry {
  var path: String = ""
  var name: String = ""
  var isDir: Bool = false
}

// 分类胶囊的哨兵 id：-1=全部，-2=新建按钮；其余均为真实 app_category.id
var CHIP_PLUS: Int64 = -2

func quickContains(hay0: String, needle0: String): Bool {
  if (needle0.isEmpty()) {
    return true
  }
  let hay = hay0.toRuneArray()
  let nd = needle0.toRuneArray()
  if (nd.size > hay.size) {
    return false
  }
  var i: Int64 = 0
  while (i <= hay.size - nd.size) {
    var j: Int64 = 0
    var ok = true
    while (j < nd.size) {
      if (hay[i + j] != nd[j]) {
        ok = false
        break
      }
      j++
    }
    if (ok) {
      return true
    }
    i++
  }
  return false
}

/** 仅含小写字母与数字（拼音首字母查询的形态） */
func isAsciiAlnum(s: String): Bool {
  if (s.isEmpty()) {
    return false
  }
  for (b in s.toArray()) {
    if (!((b >= 0x30 && b <= 0x39) || (b >= 0x61 && b <= 0x7A))) {
      return false
    }
  }
  return true
}

/** 逐词匹配：子串优先，纯字母/数字查询回退到拼音首字母 */
func queryHit(text: String, q0: String): Bool {
  let q = q0.trimAscii()
  if (q.isEmpty()) {
    return true
  }
  let hay = lowerAscii(text)
  var py = ""
  var pyDone = false
  for (w in splitText(q, r' ')) {
    let lw = lowerAscii(w.trimAscii())
    if (lw.isEmpty()) {
      continue
    }
    if (quickContains(hay, lw)) {
      continue
    }
    if (!isAsciiAlnum(lw)) {
      return false
    }
    if (!pyDone) {
      py = pinyinInitials(text)
      pyDone = true
    }
    if (!quickContains(py, lw)) {
      return false
    }
  }
  return true
}

class QuickBar <: AppWindow {
  var st: Storage
  var opener: SettingsOpener = NoopOpener()

  var zoom: Float64 = 1.0
  var alpha: Float64 = 0.94
  var activeCat: Int64 = -1
  var visible: Bool = false

  var cats: ArrayList<AppCategory> = ArrayList<AppCategory>()
  var items: ArrayList<AppShortcut> = ArrayList<AppShortcut>()
  var linked: ArrayList<LinkedEntry> = ArrayList<LinkedEntry>()
  var linkedError: String = ""

  var chipRects: ArrayList<Rect> = ArrayList<Rect>()
  var chipCats: ArrayList<Int64> = ArrayList<Int64>()
  var tileRects: ArrayList<Rect> = ArrayList<Rect>()
  var gearRect: Rect = Rect(0, 0, 0, 0)
  var closeRect: Rect = Rect(0, 0, 0, 0)

  var hoverChip: Int32 = -1
  var hoverTile: Int32 = -1
  var hoverBtn: Int32 = 0 // 1=齿轮 2=关闭

  var search: Field = Field("")
  var searchRect: Rect = Rect(0, 0, 0, 0)
  var searchClearRect: Rect = Rect(0, 0, 0, 0)
  var selIdx: Int32 = -1
  var lastImeTick: UInt32 = 0

  var pressTile: Int32 = -1
  var pressMoved: Bool = false
  var draggingTile: Bool = false
  var dragFrom: Int32 = -1
  var dragTo: Int32 = -1
  var dragCX: Int32 = 0
  var dragCY: Int32 = 0
  var lastDragTick: UInt32 = 0
  var pressSX: Int32 = 0
  var pressSY: Int32 = 0
  var dragOffX: Int32 = 0
  var dragOffY: Int32 = 0
  var movingWin: Bool = false
  var movedWin: Bool = false

  var resizing: Bool = false
  var resizeEdge: Int32 = 0
  var resizeBaseX: Int32 = 0
  var resizeBaseY: Int32 = 0
  var resizeBaseW: Int32 = 0
  var resizeBaseH: Int32 = 0

  init(st: Storage) {
    super()
    this.st = st
    loadSettings()
  }

  func loadSettings(): Unit {
    zoom = clampF(st.doubleSetting("ui.bar.scale", 1.0), 0.6, 2.0)
    alpha = clampF(st.doubleSetting("ui.bar.alpha", 0.94), 0.1, 1.0)
    let ac = st.setting("ui.bar.cat", "all")
    if (ac != "all") {
      try {
        activeCat = Int64.parse(ac)
      } catch (e: Exception) {
        activeCat = -1
      }
    }
  }

  func enabled(): Bool {
    return st.setting("quickbar.enabled", "true") != "false"
  }

  func z(v: Float64): Int32 {
    return Int32(v * zoom + 0.5)
  }

  func padL(): Int32 {
    return z(14.0)
  }

  func padT(): Int32 {
    return z(10.0)
  }

  func padB(): Int32 {
    return z(12.0)
  }

  func headerH(): Int32 {
    return z(28.0)
  }

  func chipH(): Int32 {
    return z(24.0)
  }

  func gapCat(): Int32 {
    return z(6.0)
  }

  func gapTile(): Int32 {
    return z(10.0)
  }

  func tileW(): Int32 {
    return z(76.0)
  }

  func tileH(): Int32 {
    return z(85.0)
  }

  func addSize(): Int32 {
    return z(56.0)
  }

  func iconSz(): Int32 {
    return z(40.0)
  }

  func linkedActive(): Bool {
    if (activeCat < 0) {
      return false
    }
    for (c in cats) {
      if (c.id == activeCat) {
        return c.linked()
      }
    }
    return false
  }

  func searching(): Bool {
    return !search.text.trimAscii().isEmpty()
  }

  func searchTop(): Int32 {
    return padT() + headerH() + gapCat() + chipH() + z(6.0)
  }

  func searchH(): Int32 {
    return z(28.0)
  }

  func matchQuery(text: String): Bool {
    return queryHit(text, search.text)
  }

  func shownItems(): ArrayList<AppShortcut> {
    if (!searching()) {
      return items
    }
    let out = ArrayList<AppShortcut>()
    for (a in items) {
      if (matchQuery(a.name) || matchQuery(fileNameOf(a.targetPath)) || matchQuery(a.targetPath)) {
        out.add(a)
      }
    }
    return out
  }

  func shownLinked(): ArrayList<LinkedEntry> {
    if (!searching()) {
      return linked
    }
    let out = ArrayList<LinkedEntry>()
    for (e in linked) {
      if (matchQuery(e.name) || matchQuery(fileNameOf(e.path)) || matchQuery(e.path)) {
        out.add(e)
      }
    }
    return out
  }

  func gridCount(): Int64 {
    if (linkedActive()) {
      return Int64(shownLinked().size)
    }
    var n = Int64(shownItems().size)
    if (!searching()) {
      n += 1
    }
    return n
  }

  /** 列数随窗口宽度自适应：能放下几个磁贴就排几列 */
  func colsAt(width: Int32): Int64 {
    let avail = width - padL() * 2
    var c = Int64((avail + gapTile()) / (tileW() + gapTile()))
    if (c < 1) { c = 1 }
    if (c > 24) { c = 24 }
    return c
  }

  func gridWFor(c: Int64): Int32 {
    return Int32(c) * tileW() + Int32(c - 1) * gapTile()
  }

  func gridRowsAt(width: Int32): Int64 {
    let n = gridCount()
    if (n <= 0) {
      return 0
    }
    let c = colsAt(width)
    return (n + c - 1) / c
  }

  func gridHAt(width: Int32): Int32 {
    let rows = gridRowsAt(width)
    if (rows <= 0) {
      return 0
    }
    return Int32(rows) * tileH() + Int32(rows - 1) * gapTile()
  }

  /* ---------- 分类胶囊宽度 ---------- */

  func chipWidth(p: Painter, catId: Int64): Int32 {
    var label = "＋"
    var extra: Int32 = 0
    if (catId == -1) {
      label = "全部"
    } else if (catId >= 0) {
      for (c in cats) {
        if (c.id == catId) {
          label = c.name
          if (c.linked()) {
            extra = z(15.0)
          }
        }
      }
    }
    return z(24.0) + p.measure(label, Int32(12.0 * zoom), catId == activeCat) + extra
  }

  func chipIds(): ArrayList<Int64> {
    // 真实分类 id 由自增主键生成，可能远大于分类数量，不能拿 id 当循环下标
    let ids = ArrayList<Int64>()
    ids.add(-1)
    for (c in cats) {
      ids.add(c.id)
    }
    ids.add(CHIP_PLUS)
    return ids
  }

  func chipsWidth(p: Painter): Int32 {
    var total: Int32 = 0
    var first = true
    for (id in chipIds()) {
      if (!first) {
        total += gapCat()
      }
      total += chipWidth(p, id)
      first = false
    }
    return total
  }

  /* ---------- 尺寸 & 刷新 ---------- */

  func measureContent(): (Int32, Int32) {
    let p = Painter(1, 1, scale)
    let cw = chipsWidth(p)
    p.dispose()
    // 没有列数设置：默认按 8 个磁贴宽度起步，之后随窗口宽度自适应列数
    let gw = gridWFor(8)
    var contentW = cw
    if (gw > contentW) {
      contentW = gw
    }
    let totalW = contentW + padL() * 2
    let totalH = padT() + headerH() + gapCat() + chipH() + z(6.0) + searchH() + z(8.0) + gridHAt(totalW) + padB()
    return (totalW, totalH)
  }

  func manualSize(): Bool {
    return !st.setting("ui.bar.w", "").isEmpty() && !st.setting("ui.bar.h", "").isEmpty()
  }

  func applySize(): Unit {
    var nw: Int32 = 0
    var nh: Int32 = 0
    if (manualSize()) {
      nw = Int32(st.intSetting("ui.bar.w", 0))
      nh = Int32(st.intSetting("ui.bar.h", 0))
    } else {
      let (cw, ch) = measureContent()
      nw = cw
      nh = ch
    }
    if (nw < 160) { nw = 160 }
    if (nh < 80) { nh = 80 }
    if (nw != w || nh != h) {
      setBounds(x, y, nw, nh)
    }
  }

  func refresh(): Unit {
    cats = st.categories()
    var found = false
    if (activeCat >= 0) {
      for (c in cats) {
        if (c.id == activeCat) {
          found = true
        }
      }
    }
    if (!found) {
      activeCat = -1
      st.putSetting("ui.bar.cat", "all")
    }
    linked.clear()
    linkedError = ""
    items.clear()
    if (linkedActive()) {
      var dir = ""
      for (c in cats) {
        if (c.id == activeCat) {
          dir = c.linkDir
        }
      }
      if (!isDirPath(dir)) {
        linkedError = "目录不存在: ${dir}"
      } else {
        let entries = ArrayList<LinkedEntry>()
        for (it in listDirectory(dir)) {
          if (it.hidden) {
            continue
          }
          let e = LinkedEntry()
          e.path = pathJoin(dir, it.name)
          e.isDir = it.isDir
          var def = it.name
          if (!it.isDir) {
            let ext = lowerAscii(extOf(it.name))
            if (ext == "exe" || ext == "lnk" || ext == "url") {
              def = stemOf(it.name)
            }
          }
          let al = st.setting(aliasKey(e.path), "")
          e.name = if (al.isEmpty()) { def } else { al }
          entries.add(e)
        }
        sortLinked(entries)
        var i: Int64 = 0
        while (i < Int64(entries.size) && i < 300) {
          linked.add(entries[i])
          i++
        }
      }
    } else {
      for (a in st.shortcuts()) {
        if (activeCat < 0 || a.categoryId == activeCat) {
          items.add(a)
        }
      }
    }
    applySize()
    if (visible) {
      repaint()
    }
  }

  func sortLinked(list: ArrayList<LinkedEntry>): Unit {
    var i: Int64 = 1
    while (i < Int64(list.size)) {
      let cur = list[i]
      var j = i - 1
      while (j >= 0) {
        let prev = list[j]
        var swap = false
        if (prev.isDir != cur.isDir) {
          swap = !prev.isDir && cur.isDir
        } else {
          swap = lessText(cur.name, prev.name)
        }
        if (!swap) {
          break
        }
        list[j + 1] = prev
        j--
      }
      list[j + 1] = cur
      i++
    }
  }

  func savePos(): Unit {
    st.putSetting("ui.bar.x", x.toString())
    st.putSetting("ui.bar.y", y.toString())
  }

  /* ---------- 显示 / 隐藏 ---------- */

  func showBar(): Unit {
    if (!enabled()) {
      return
    }
    if (destroyed || hwnd.isNull()) {
      let cw: Int32 = if (w < 160) { 600 } else { w }
      let ch: Int32 = if (h < 80) { 200 } else { h }
      if (!create("ZHexQuickBar", "零进制 快捷界面",
        EX_LAYERED | EX_TOOLWINDOW | EX_TOPMOST, x, y, cw, ch)) {
        return
      }
    }
    search.text = ""
    search.caret = 0
    search.scroll = 0
    search.composing = ""
    selIdx = -1
    refresh()
    let wa = workArea()
    let wx = Int32(Float64(wa.left) / Float64(UI_SCALE))
    let wy = Int32(Float64(wa.top) / Float64(UI_SCALE))
    let ww = Int32(Float64(wa.right - wa.left) / Float64(UI_SCALE))
    let wh = Int32(Float64(wa.bottom - wa.top) / Float64(UI_SCALE))
    let sx = st.setting("ui.bar.x", "")
    let sy = st.setting("ui.bar.y", "")
    var nx = wx + (ww - w) / 2
    var ny = wy + wh - h - 8
    if (!sx.isEmpty() && !sy.isEmpty()) {
      nx = Int32(parseI(sx, Int64(nx)))
      ny = Int32(parseI(sy, Int64(ny)))
    }
    if (nx < wx) { nx = wx }
    if (ny < wy) { ny = wy }
    if (nx > wx + ww - w) { nx = wx + ww - w }
    if (ny > wy + wh - h) { ny = wy + wh - h }
    x = nx
    y = ny
    unsafe { SetWindowPos(hwnd, HWND_TOP, Int32(Float32(x) * scale), Int32(Float32(y) * scale), Int32(Float32(w) * scale), Int32(Float32(h) * scale), SWP_NOZORDER) }
    show(true)
    unsafe { SetFocus(hwnd) }
    visible = true
    repaint()
  }

  func hideBar(): Unit {
    hide()
    visible = false
  }

  func toggle(): Unit {
    if (visible) {
      let fg = unsafe { GetForegroundWindow() }
      if (!fg.isNull() && fg.toUIntNative() == hwnd.toUIntNative()) {
        hideBar()
        return
      }
      unsafe { SetForegroundWindow(hwnd) }
      unsafe { SetFocus(hwnd) }
      repaint()
      return
    }
    showBar()
  }

  func previewAlpha(a: Float64): Unit {
    alpha = clampF(a, 0.1, 1.0)
    repaint()
  }

  func resetGeometry(): Unit {
    zoom = 1.0
    st.delSetting("ui.bar.x")
    st.delSetting("ui.bar.y")
    st.delSetting("ui.bar.scale")
    st.delSetting("ui.bar.w")
    st.delSetting("ui.bar.h")
    refresh()
    showBar()
  }

  /* ---------- 绘制 ---------- */

  public override func onPaint(p: Painter): Unit {
    let a = Int32(alpha * 255.0 + 0.5)
    // 标题栏保持不透明，与设置窗一致；只有窗体内容区随不透明度变化
    paintChrome(p, w, h, 10, padT() + headerH(), argb(a, THEME_BG_RGB), C_TITLE_BG)
    p.strokeRound(1, 1, w - 2, h - 2, 9, C_STROKE, 1)

    let titleSize = Int32(12.0 * zoom)
    let btn = z(24.0)
    closeRect = Rect(w - padL() - btn, padT(), btn, btn)
    gearRect = Rect(closeRect.x - gapCat() - btn, padT(), btn, btn)
    p.text("零进制 快捷桌面", padL(), padT(), gearRect.x - padL() - 8, headerH(),
      titleSize, C_TITLE_TEXT, true, 0, true)
    if (hoverBtn == 1) {
      p.fillRound(gearRect.x, gearRect.y, btn, btn, 4, C_TITLE_HOVER)
    }
    drawSliders(p, gearRect.x + btn / 2, gearRect.y + btn / 2, btn - z(6.0), if (hoverBtn == 1) { C_TITLE_TEXT } else { C_TITLE_ICON })
    if (hoverBtn == 2) {
      p.fillRound(closeRect.x, closeRect.y, btn, btn, 4, C_TITLE_HOVER)
    }
    drawClose(p, closeRect.x + btn / 2, closeRect.y + btn / 2, z(11.0), if (hoverBtn == 2) { C_TITLE_TEXT } else { C_TITLE_ICON })

    paintChips(p)
    paintSearch(p)
    paintTiles(p)

    if (hoverBtn == 1) {
      drawTip(p, gearRect.x + btn / 2, gearRect.y + btn + 4, "设置", w)
    } else if (hoverBtn == 2) {
      drawTip(p, closeRect.x + btn / 2, closeRect.y + btn + 4, "隐藏", w)
    }
  }

  func paintSearch(p: Painter): Unit {
    let x = padL()
    let y = searchTop()
    let ww = w - padL() * 2
    let hh = searchH()
    searchRect = Rect(x, y, ww, hh)
    drawField(p, search, x, y, ww, hh, true, true)
    if (search.text.isEmpty() && search.composing.isEmpty()) {
      p.text("搜索名称、文件名…", x + z(10.0), y, ww - z(44.0), hh, 12, C_TEXT3, false, 0, true)
    }
    searchClearRect = Rect(0, 0, 0, 0)
    if (!search.text.isEmpty()) {
      let bs = z(18.0)
      let bx = x + ww - bs - z(6.0)
      let by = y + (hh - bs) / 2
      searchClearRect = Rect(bx - z(3.0), by - z(3.0), bs + z(6.0), bs + z(6.0))
      p.fillRound(bx, by, bs, bs, bs / 2, C_CARD_HOVER)
      drawClose(p, bx + bs / 2, by + bs / 2, z(9.0), C_TEXT2)
    }
  }

  func paintChips(p: Painter): Unit {
    chipRects.clear()
    chipCats.clear()
    let y = padT() + headerH() + gapCat()
    let hh = chipH()
    let font = Int32(12.0 * zoom)
    var x = padL()
    for (id in chipIds()) {
      var label = "＋"
      var linked = false
      if (id == -1) {
        label = "全部"
      } else if (id >= 0) {
        for (c in cats) {
          if (c.id == id) {
            label = c.name
            linked = c.linked()
          }
        }
      }
      let cw = chipWidth(p, id)
      let r = Rect(x, y, cw, hh)
      chipRects.add(r)
      chipCats.add(id)
      let idx = Int32(chipRects.size - 1)
      let active = (id == activeCat)
      if (id == CHIP_PLUS) {
        p.fillRound(r.x, r.y, r.w, r.h, 4, if (hoverChip == idx) { C_ACCENT_SOFT } else { C_CARD })
        p.strokeRound(r.x, r.y, r.w, r.h, 4, C_STROKE, 1)
        p.text("＋", r.x, r.y, r.w, r.h, font, C_ACCENT_TEXT, false, 1, true)
      } else {
        if (active) {
          p.fillRound(r.x, r.y, r.w, r.h, 4, C_ACCENT_SOFT)
        } else if (hoverChip == idx) {
          p.fillRound(r.x, r.y, r.w, r.h, 4, C_CARD_HOVER)
        }
        var tx = r.x + z(12.0)
        let ink: UInt32 = if (active) { C_ACCENT_TEXT } else { C_TEXT2 }
        if (linked) {
          drawFolder(p, tx, r.y + (hh - z(11.0)) / 2, z(11.0), ink)
          tx += z(15.0)
        }
        p.text(label, tx, r.y, r.w - (tx - r.x) - z(6.0), r.h, font, ink, active, 0, true)
      }
      x += cw + gapCat()
    }
  }

  /** 拖拽中的预览顺序：被拖项实时插到 dragTo 槽位 */
  func previewItems(): ArrayList<AppShortcut> {
    let n = Int64(items.size)
    if (!draggingTile || dragFrom < 0 || dragTo < 0 || linkedActive()) {
      return items
    }
    if (Int64(dragFrom) >= n || Int64(dragTo) >= n) {
      return items
    }
    let seq = ArrayList<AppShortcut>()
    var i: Int64 = 0
    while (i < n) {
      if (i != Int64(dragFrom)) {
        seq.add(items[i])
      }
      i++
    }
    let fin = ArrayList<AppShortcut>()
    let dest = Int64(dragTo)
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == dest) {
        fin.add(items[Int64(dragFrom)])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    return fin
  }

  func paintTiles(p: Painter): Unit {
    tileRects.clear()
    let y0 = searchTop() + searchH() + z(8.0)
    let x0 = padL()
    if (!linkedError.isEmpty()) {
      p.text(linkedError, x0, y0 + z(6.0), w - x0 * 2, z(24.0), Int32(12.0 * zoom), C_TEXT2, false, 0, true)
      return
    }
    let vis = if (searching()) { shownItems() } else { previewItems() }
    let visL = shownLinked()
    let n = gridCount()
    let c = colsAt(w)
    if (searching() && n == 0) {
      p.text("未找到匹配项", x0, y0 + z(8.0), w - x0 * 2, z(24.0), Int32(12.0 * zoom), C_TEXT2, false, 0, true)
      paintGhost(p)
      return
    }
    var i: Int64 = 0
    while (i < n) {
      let col = Int32(i % c)
      let row = Int32(i / c)
      let cx = x0 + col * (tileW() + gapTile())
      let cy = y0 + row * (tileH() + gapTile())
      if (i < Int64(vis.size) && !linkedActive()) {
        let r = Rect(cx, cy, tileW(), tileH())
        tileRects.add(r)
        paintTile(p, r, vis[Int64(i)], Int32(i))
      } else if (linkedActive() && i < Int64(visL.size)) {
        let r = Rect(cx, cy, tileW(), tileH())
        tileRects.add(r)
        paintLinkedTile(p, r, visL[Int64(i)], Int32(i))
      } else {
        let r = Rect(cx, cy, tileW(), tileH())
        tileRects.add(r)
        let sz = addSize()
        let bx = cx + (tileW() - sz) / 2
        let by = cy + z(8.0)
        let idx = Int32(i)
        if (hoverTile == idx) {
          p.fillRound(bx, by, sz, sz, 8, C_ACCENT_SOFT)
          p.strokeRound(bx, by, sz, sz, 8, C_ACCENT, 1)
        } else {
          p.strokeRound(bx, by, sz, sz, 8, C_STROKE, 1)
        }
        drawPlus(p, bx + sz / 2, by + sz / 2, z(18.0), C_ACCENT)
        p.text("新建", cx, by + sz + z(4.0), tileW(), z(16.0), Int32(11.0 * zoom), C_TEXT2, false, 1, false)
      }
      i++
    }
    paintGhost(p)
  }

  func paintGhost(p: Painter): Unit {
    if (!draggingTile || dragFrom < 0) {
      return
    }
    if (Int64(dragFrom) >= Int64(items.size)) {
      return
    }
    let gw = tileW()
    let gh = tileH()
    let gx = dragCX - gw / 2
    let gy = dragCY - gh / 2
    p.fillRound(gx + 3, gy + 6, gw, gh, 8, 0x40000000)
    p.fillRound(gx, gy, gw, gh, 8, argb(0xF0, THEME_BG_RGB))
    paintTile(p, Rect(gx, gy, gw, gh), items[Int64(dragFrom)], -1)
    p.strokeRound(gx, gy, gw, gh, 8, C_ACCENT, 1)
  }

  func paintTile(p: Painter, r: Rect, a: AppShortcut, idx: Int32): Unit {
    if (draggingTile && idx == dragTo) {
      p.fillRound(r.x, r.y, r.w, r.h, 8, C_ACCENT_SOFT)
      p.strokeRound(r.x, r.y, r.w, r.h, 8, C_ACCENT, 1)
      return
    }
    let hover = !draggingTile && hoverTile == idx
    p.fillRound(r.x, r.y, r.w, r.h, 8, if (hover) { C_CARD_HOVER } else { C_CARD })
    if (selIdx == idx) {
      p.strokeRound(r.x, r.y, r.w, r.h, 8, C_ACCENT, 1)
    }
    let sz = iconSz()
    let ix = r.x + (r.w - sz) / 2
    let iy = r.y + z(8.0)
    var drawn = false
    if (!a.iconPath.isEmpty() && pathExists(a.iconPath)) {
      p.thumb(a.iconPath, ix, iy, sz, sz)
      drawn = true
    }
    if (!drawn) {
      let hic = fileIcon(a.targetPath)
      if (!hic.isNull()) {
        p.icon(hic, ix, iy, sz)
        drawn = true
      }
    }
    if (!drawn) {
      drawInitial(p, ix, iy, sz, a.name)
    }
    let font = Int32(11.0 * zoom)
    let lineH = Int32(13.0 * zoom)
    drawWrapped(p, a.name, r.x + z(4.0), iy + sz + z(3.0), r.w - z(8.0), font, C_TEXT, 1, 2, lineH)
  }

  func paintLinkedTile(p: Painter, r: Rect, e: LinkedEntry, idx: Int32): Unit {
    let hover = hoverTile == idx
    p.fillRound(r.x, r.y, r.w, r.h, 8, if (hover) { C_CARD_HOVER } else { C_CARD })
    if (selIdx == idx) {
      p.strokeRound(r.x, r.y, r.w, r.h, 8, C_ACCENT, 1)
    }
    let sz = iconSz()
    let ix = r.x + (r.w - sz) / 2
    let iy = r.y + z(8.0)
    if (e.isDir) {
      p.fillRound(ix + z(4.0), iy + z(8.0), sz - z(8.0), sz - z(12.0), 4, C_ACCENT_SOFT)
      p.strokeRound(ix + z(4.0), iy + z(8.0), sz - z(8.0), sz - z(12.0), 4, C_ACCENT, 1)
      p.fillRect(ix + z(4.0), iy + z(6.0), (sz - z(8.0)) / 2, z(3.0), C_ACCENT_SOFT)
    } else {
      let hic = fileIcon(e.path)
      if (!hic.isNull()) {
        p.icon(hic, ix, iy, sz)
      } else {
        drawInitial(p, ix, iy, sz, e.name)
      }
    }
    let font = Int32(11.0 * zoom)
    drawWrapped(p, e.name, r.x + z(4.0), iy + sz + z(3.0), r.w - z(8.0), font, C_TEXT, 1, 2, Int32(13.0 * zoom))
  }

  func drawInitial(p: Painter, x: Int32, y: Int32, sz: Int32, name: String): Unit {
    p.fillRound(x, y, sz, sz, sz * 22 / 100, C_ACCENT)
    var initial = "?"
    let rs = name.toRuneArray()
    if (rs.size > 0) {
      initial = rs[0].toString().toAsciiUpper()
    }
    p.text(initial, x, y, sz, sz, sz * 4 / 10, C_ACCENT_INK, true, 1, true)
  }

  /* ---------- 鼠标 ---------- */

  func edgeAt(cx: Int32, cy: Int32): Int32 {
    var e: Int32 = 0
    if (cx <= 10) { e |= 1 }
    if (cx >= w - 10) { e |= 2 }
    if (cy <= 10) { e |= 4 }
    if (cy >= h - 10) { e |= 8 }
    return e
  }

  func screenLogical(p: POINT2): (Int32, Int32) {
    return (Int32(Float64(p.x) / Float64(UI_SCALE)), Int32(Float64(p.y) / Float64(UI_SCALE)))
  }

  func cursorAt(p: POINT2): Unit {
    if (resizing) {
      return
    }
    let e = edgeAt(lastMouseX, lastMouseY)
    if (e == 0) {
      if (hoverBtn != 0 || hoverChip >= 0 || hoverTile >= 0) {
        cursor(IDC_HAND)
      } else {
        cursor(IDC_ARROW)
      }
      return
    }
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
    } else {
      cursor(IDC_SIZENS)
    }
  }

  func chipHit(cx: Int32, cy: Int32): Int32 {
    var i: Int64 = 0
    while (i < Int64(chipRects.size)) {
      if (chipRects[i].contains(cx, cy)) {
        return Int32(i)
      }
      i++
    }
    return -1
  }

  func tileHit(cx: Int32, cy: Int32): Int32 {
    var i: Int64 = 0
    while (i < Int64(tileRects.size)) {
      if (tileRects[i].contains(cx, cy)) {
        return Int32(i)
      }
      i++
    }
    return -1
  }

  /** 拖拽落点：取最近磁贴槽位，网格间隙与末尾空白都能吸附 */
  func nearestTile(cx: Int32, cy: Int32): Int32 {
    let limit = Int64(items.size)
    if (tileRects.isEmpty() || limit <= 0) {
      return -1
    }
    if (cx < 0 || cy < 0 || cx >= w || cy >= h) {
      return -1
    }
    var best: Int32 = -1
    var bestD: Int64 = -1
    var i: Int64 = 0
    while (i < limit && i < Int64(tileRects.size)) {
      let r = tileRects[i]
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

  public override func onMove(cx: Int32, cy: Int32): Unit {
    if (resizing) {
      var sp = POINT2()
      unsafe { GetCursorPos(inout sp) }
      let (sx, sy) = screenLogical(sp)
      applyResize(sx, sy)
      return
    }
    if (pressed && pressTile >= 0) {
      let (sx, sy) = curScreen()
      if (!draggingTile) {
        let dx = sx - pressSX
        let dy = sy - pressSY
        if (dx * dx + dy * dy > 36) {
          pressMoved = true
          if (!searching() && pressTile < Int32(shownItems().size) && !linkedActive()) {
            draggingTile = true
            dragFrom = pressTile
            dragTo = pressTile
          }
        }
      }
      if (draggingTile) {
        dragCX = cx
        dragCY = cy
        let t = nearestTile(cx, cy)
        let changed = t >= 0 && t != dragTo && t < Int32(items.size)
        if (changed) {
          dragTo = t
        }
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
    var hb: Int32 = 0
    if (gearRect.contains(cx, cy)) {
      hb = 1
    } else if (closeRect.contains(cx, cy)) {
      hb = 2
    }
    let hc = chipHit(cx, cy)
    let ht = tileHit(cx, cy)
    if (hb != hoverBtn || hc != hoverChip || ht != hoverTile) {
      hoverBtn = hb
      hoverChip = hc
      hoverTile = ht
      repaint()
    }
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    cursorAt(sp)
  }

  func curScreen(): (Int32, Int32) {
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    return screenLogical(sp)
  }

  public override func onDown(cx: Int32, cy: Int32): Unit {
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
      repaint()
      return
    }
    if (gearRect.contains(cx, cy)) {
      opener.openSettings()
      return
    }
    if (closeRect.contains(cx, cy)) {
      hideBar()
      return
    }
    let hc = chipHit(cx, cy)
    if (hc >= 0) {
      let id = chipCats[Int64(hc)]
      if (id == CHIP_PLUS) {
        plusMenu()
      } else {
        activeCat = id
        st.putSetting("ui.bar.cat", if (id < 0) { "all" } else { id.toString() })
        search.text = ""
        search.caret = 0
        search.scroll = 0
        search.composing = ""
        selIdx = -1
        refresh()
      }
      return
    }
    if (searchRect.contains(cx, cy)) {
      if (searchClearRect.contains(cx, cy)) {
        search.text = ""
        search.caret = 0
        search.scroll = 0
        search.composing = ""
        selIdx = -1
        repaint()
      } else {
        search.composing = ""
        search.placeCaretAt(cx, searchRect.x + 10, search.scroll)
        repaint()
      }
      return
    }
    let ht = tileHit(cx, cy)
    if (ht >= 0) {
      pressTile = ht
      pressMoved = false
      draggingTile = false
      dragFrom = -1
      dragTo = -1
      let (sx, sy) = curScreen()
      pressSX = sx
      pressSY = sy
      return
    }
    // 空白/标题处拖动窗口
    movingWin = true
    movedWin = false
    let (sx, sy) = curScreen()
    dragOffX = sx - x
    dragOffY = sy - y
  }

  public override func onUp(cx: Int32, cy: Int32): Unit {
    if (resizing) {
      resizing = false
      repaint()
      st.putSetting("ui.bar.x", x.toString())
      st.putSetting("ui.bar.y", y.toString())
      st.putSetting("ui.bar.w", w.toString())
      st.putSetting("ui.bar.h", h.toString())
      return
    }
    if (pressTile >= 0) {
      let idx = pressTile
      pressTile = -1
      if (draggingTile) {
        let wasFrom = dragFrom
        let wasTo = dragTo
        draggingTile = false
        dragFrom = -1
        dragTo = -1
        let outside = cx < 0 || cy < 0 || cx >= w || cy >= h
        if (!outside && wasFrom >= 0 && wasTo >= 0 && wasFrom != wasTo && wasFrom < Int32(items.size)) {
          commitDrag(wasFrom, wasTo)
        } else {
          repaint()
        }
        return
      }
      // 移动超过点击阈值视为拖拽手势（搜索态/关联目录下拖拽被禁用），松手不激活
      if (pressMoved) {
        pressMoved = false
        return
      }
      activateTile(idx)
      return
    }
    if (movingWin) {
      movingWin = false
      if (movedWin) {
        savePos()
      }
    }
  }

  func applyResize(sx: Int32, sy: Int32): Unit {
    // 必须以按下时的几何为基准：x/w 在拖动中会被更新，直接叠加会累积位移导致尺寸失控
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
    if (nw < 160) {
      if ((resizeEdge & 1) != 0) {
        nx -= 160 - nw
      }
      nw = 160
    }
    if (nh < 80) {
      if ((resizeEdge & 4) != 0) {
        ny -= 80 - nh
      }
      nh = 80
    }
    if (nw != w || nh != h || nx != x || ny != y) {
      x = nx
      y = ny
      setBounds(x, y, nw, nh)
    }
  }

  public override func onWheel(delta: Int32): Unit {
    let ctrl = (Int64(unsafe { GetKeyState(0x11) }) & 0x8000) != 0
    if (!ctrl) {
      return
    }
    let oldBottom = y + h
    let oldZoom = zoom
    zoom = clampF(zoom * (if (delta > 0) { 1.1 } else { 1.0 / 1.1 }), 0.6, 2.0)
    if (manualSize()) {
      let f = zoom / oldZoom
      let nw = Int32(Float64(w) * f)
      let nh = Int32(Float64(h) * f)
      st.putSetting("ui.bar.w", nw.toString())
      st.putSetting("ui.bar.h", nh.toString())
    }
    refresh()
    y = oldBottom - h
    moveTo(x, y)
    st.putSetting("ui.bar.scale", zoom.toString())
    repaint()
  }

  public override func onKey(vk: Int32): Unit {
    if (vk == 0x1B) {
      if (draggingTile) {
        cancelDrag()
        return
      }
      if (searching() || !search.composing.isEmpty()) {
        search.text = ""
        search.caret = 0
        search.scroll = 0
        search.composing = ""
        selIdx = -1
        repaint()
        return
      }
      hideBar()
      return
    }
    if (!search.composing.isEmpty()) {
      return
    }
    // Ctrl+1..9 直启当前可见列表中的第 N 项（搜索态为过滤结果）
    if (vk >= 0x31 && vk <= 0x39 && unsafe { GetKeyState(0x11) } < 0) {
      let idx = vk - 0x31
      if (idx < Int32(resultCount())) {
        activateTile(idx)
      }
      return
    }
    if (vk == 0x08) {
      search.backspace()
      applySearch()
      return
    }
    if (vk == 0x2E) {
      search.delAt()
      applySearch()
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
    if (vk == 0x26) {
      moveSel(-1)
      return
    }
    if (vk == 0x28) {
      moveSel(1)
      return
    }
    if (vk == 0x0D) {
      if (selIdx >= 0) {
        activateTile(selIdx)
      } else if (searching()) {
        activateTile(0)
      }
      return
    }
  }

  func resultCount(): Int64 {
    if (linkedActive()) {
      return Int64(shownLinked().size)
    }
    return Int64(shownItems().size)
  }

  func applySearch(): Unit {
    let n = resultCount()
    if (searching() && n > 0) {
      if (selIdx < 0) {
        selIdx = 0
      } else if (Int64(selIdx) >= n) {
        selIdx = Int32(n - 1)
      }
    } else {
      selIdx = -1
    }
    repaint()
  }

  func moveSel(d: Int32): Unit {
    let n = resultCount()
    if (n <= 0) {
      return
    }
    var s = selIdx
    if (s < 0) {
      s = 0
    } else {
      s += d
      if (s < 0) {
        s = Int32(n - 1)
      }
      if (Int64(s) >= n) {
        s = 0
      }
    }
    selIdx = s
    repaint()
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
    applySearch()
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
        applySearch()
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

  func cancelDrag(): Unit {
    draggingTile = false
    dragFrom = -1
    dragTo = -1
    pressTile = -1
    pressMoved = false
    repaint()
  }

  public override func onRightUp(cx: Int32, cy: Int32): Unit {
    let hc = chipHit(cx, cy)
    if (hc >= 0) {
      let id = chipCats[Int64(hc)]
      if (id >= 0) {
        categoryMenu(id)
        return
      }
    }
    let ht = tileHit(cx, cy)
    if (ht >= 0) {
      if (linkedActive()) {
        let vis = shownLinked()
        if (ht < Int32(vis.size)) {
          linkedMenu(vis[Int64(ht)])
        }
      } else {
        let vis = shownItems()
        if (ht < Int32(vis.size)) {
          tileMenu(vis[Int64(ht)])
        }
      }
    }
  }

  public override func onDropFiles(paths: ArrayList<String>): Unit {
    addFiles(paths)
  }

  public override func onActivate(): Unit {
    if (visible) {
      repaint()
    }
  }

  /* ---------- 行为 ---------- */

  func activateTile(idx: Int32): Unit {
    if (linkedActive()) {
      let vis = shownLinked()
      if (idx < Int32(vis.size)) {
        let err = openTarget(vis[Int64(idx)].path)
        if (!err.isEmpty()) {
          showInfo("打开失败", err)
        } else {
          hideBar()
        }
      }
      return
    }
    let vis = shownItems()
    if (idx < Int32(vis.size)) {
      let a = vis[Int64(idx)]
      let err = openTarget(a.targetPath)
      if (!err.isEmpty()) {
        showInfo("启动失败", err)
      } else {
        hideBar()
      }
      return
    }
    if (searching()) {
      return
    }
    chooseAndAdd()
  }

  func addFiles(paths: ArrayList<String>): Unit {
    if (linkedActive()) {
      showInfo("提示", "关联目录菜单展示的是目录实时内容，不支持拖入添加")
      return
    }
    var added: Int64 = 0
    for (path in paths) {
      if (!pathExists(path)) {
        continue
      }
      // .lnk 落成真实目标：桌面快捷方式被删除后磁贴仍可启动
      var target = path
      let resolved = resolveLnkTarget(path)
      if (!resolved.isEmpty()) {
        target = resolved
      }
      var exists = false
      for (a in st.shortcuts()) {
        if (sameText(a.targetPath, target) || sameText(a.targetPath, path)) {
          exists = true
        }
      }
      if (exists) {
        continue
      }
      let name = stemOf(path)
      st.addShortcut(if (name.isEmpty()) { fileNameOf(path) } else { name }, target, "app", activeCat)
      added++
    }
    if (added > 0) {
      refresh()
    }
  }

  func chooseAndAdd(): Unit {
    setTopmost(false)
    let files = pickApps(hwnd, "选择应用程序")
    setTopmost(true)
    unsafe { SetForegroundWindow(hwnd) }
    if (!files.isEmpty()) {
      addFiles(files)
    }
  }

  /* ---------- 菜单 ---------- */

  func menuPos(): (Int32, Int32) {
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    return (sp.x, sp.y)
  }

  func plusMenu(): Unit {
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "新建菜单"))
    items.add(menuSpec(2, "新建关联菜单（指向一个目录）"))
    items.add(menuSep())
    items.add(menuSpec(3, "添加URL项目（网页快捷方式）"))
    items.add(menuSpec(4, "添加系统项目"))
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd == 1) {
      createCategory(false)
    } else if (cmd == 2) {
      createCategory(true)
    } else if (cmd == 3) {
      addUrlItem()
    } else if (cmd == 4) {
      addSystemItem()
    }
  }

  func categoryMenu(id: Int64): Unit {
    var name = ""
    for (c in cats) {
      if (c.id == id) {
        name = c.name
      }
    }
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "重命名"))
    items.add(menuSpec(2, "删除菜单"))
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd == 1) {
      let v = askText("重命名菜单", "菜单名称:", name, true)
      if (!v.isEmpty()) {
        st.renameCategory(id, v)
        refresh()
      }
    } else if (cmd == 2) {
      if (askConfirm("删除菜单", "删除菜单「${name}」？其下快捷方式会移回未分类，不会删除任何应用或文件。", "删除")) {
        st.deleteCategory(id)
        refresh()
      }
    }
  }

  func tileMenu(a: AppShortcut): Unit {
    let kind = a.kind
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "打开"))
    if (kind == "app") {
      items.add(menuSpec(2, "管理员方式运行"))
      items.add(menuSpec(3, "打开文件所在位置"))
      items.add(menuSpec(4, "属性"))
    }
    items.add(menuSpec(5, "重命名"))
    items.add(menuSpec(8, "更换目标…"))
    items.add(menuSpec(9, "更换图标…"))
    if (!a.iconPath.isEmpty()) {
      items.add(menuSpec(10, "恢复默认图标"))
    }
    let move = menuSpec(6, "移动到分类")
    move.children.add(menuSpec(1000, "（未分类）"))
    var i: Int64 = 0
    while (i < Int64(cats.size)) {
      let c = cats[i]
      if (!c.linked()) {
        move.children.add(menuSpec(1000 + Int32(i + 1), c.name))
      }
      i++
    }
    items.add(move)
    items.add(menuSep())
    items.add(menuSpec(7, "从列表移除"))
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd == 1) {
      let err = openTarget(a.targetPath)
      if (!err.isEmpty()) {
        showInfo("启动失败", err)
      } else {
        hideBar()
      }
    } else if (cmd == 2) {
      let err = runAsAdmin(a.targetPath)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
    } else if (cmd == 3) {
      let err = openLocation(a.targetPath)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
    } else if (cmd == 4) {
      let err = showProperties(a.targetPath)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
    } else if (cmd == 5) {
      let v = askText("重命名", "名称:", a.name, true)
      if (!v.isEmpty()) {
        st.renameShortcut(a.id, v)
        refresh()
      }
    } else if (cmd == 8) {
      setTopmost(false)
      let files = pickApps(hwnd, "选择新的目标程序")
      setTopmost(true)
      unsafe { SetForegroundWindow(hwnd) }
      if (!files.isEmpty()) {
        let nt = files[0]
        var dup = false
        for (s in st.shortcuts()) {
          if (s.id != a.id && sameText(s.targetPath, nt)) {
            dup = true
          }
        }
        if (dup) {
          showInfo("提示", "已存在指向该目标的快捷方式")
        } else {
          st.updateShortcutTarget(a.id, nt)
          refresh()
        }
      }
    } else if (cmd == 9) {
      setTopmost(false)
      let icon = pickIconFile(hwnd, "选择图标文件")
      setTopmost(true)
      unsafe { SetForegroundWindow(hwnd) }
      if (!icon.isEmpty()) {
        st.updateIcon(a.id, icon)
        refresh()
      }
    } else if (cmd == 10) {
      st.updateIcon(a.id, "")
      refresh()
    } else if (cmd == 1000) {
      st.moveShortcutCategory(a.id, -1)
      refresh()
    } else if (cmd > 1000) {
      let ci = Int64(cmd - 1000 - 1)
      if (ci >= 0 && ci < Int64(cats.size)) {
        st.moveShortcutCategory(a.id, cats[ci].id)
        refresh()
      }
    } else if (cmd == 7) {
      if (askConfirm("移除", "确定从快捷界面移除「${a.name}」吗？（不会删除应用本身）", "移除")) {
        st.deleteShortcut(a.id)
        refresh()
      }
    }
  }

  func linkedMenu(e: LinkedEntry): Unit {
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "打开"))
    if (!e.isDir) {
      items.add(menuSpec(2, "管理员方式运行"))
    }
    items.add(menuSpec(3, "打开文件所在位置"))
    items.add(menuSpec(4, "属性"))
    items.add(menuSep())
    items.add(menuSpec(5, "重命名显示名（不改真实文件）"))
    items.add(menuSpec(6, "恢复真实名称"))
    let (px, py) = menuPos()
    let cmd = popupMenu(hwnd, items, px, py)
    if (cmd == 1) {
      let err = openTarget(e.path)
      if (!err.isEmpty()) {
        showInfo("打开失败", err)
      } else {
        hideBar()
      }
    } else if (cmd == 2) {
      let err = runAsAdmin(e.path)
      if (!err.isEmpty()) {
        showInfo("提示", err)
      }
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
      let v = askText("重命名显示名", "显示名称:", e.name, true)
      if (!v.isEmpty()) {
        st.putSetting(aliasKey(e.path), v)
        refresh()
      }
    } else if (cmd == 6) {
      st.delSetting(aliasKey(e.path))
      refresh()
    }
  }

  func createCategory(linked: Bool): Unit {
    let name = askText(if (linked) { "新建关联菜单" } else { "新建菜单" }, "菜单名称:", "", true)
    if (name.isEmpty()) {
      return
    }
    if (!linked) {
      st.addCategory(name, "")
      refresh()
      return
    }
    setTopmost(false)
    let dir = pickFolder(hwnd, "选择要关联的目录")
    setTopmost(true)
    unsafe { SetForegroundWindow(hwnd) }
    if (dir.isEmpty()) {
      return
    }
    let id = st.addCategory(name, dir)
    activeCat = id
    st.putSetting("ui.bar.cat", id.toString())
    refresh()
  }

  func addUrlItem(): Unit {
    let url = askUrl()
    if (url.isEmpty() || url == "https://") {
      return
    }
    var def = url
    let low = lowerAscii(url)
    if (low.startsWith("https://")) {
      def = url[8..url.toRuneArray().size]
    } else if (low.startsWith("http://")) {
      def = url[7..url.toRuneArray().size]
    }
    let name = askText("添加URL项目", "显示名称:", def, true)
    if (name.isEmpty()) {
      return
    }
    st.addShortcut(name, url, "url", activeCat)
    refresh()
  }

  func addSystemItem(): Unit {
    let labels = ArrayList<String>()
    for (t in systemToolLabels()) {
      labels.add(t)
    }
    let idx = chooseIndex("添加系统项目", labels)
    if (idx < 0) {
      return
    }
    let label = labels[Int64(idx)]
    let cmd = systemToolCommand(label)
    let name = askText("添加系统项目", "显示名称:", label, true)
    if (name.isEmpty()) {
      return
    }
    st.addShortcut(name, cmd, "system", activeCat)
    refresh()
  }

  /* ---------- 排序 ---------- */

  func commitDrag(from: Int32, to: Int32): Unit {
    let n = Int64(items.size)
    if (Int64(from) >= n || Int64(to) >= n) {
      repaint()
      return
    }
    let seq = ArrayList<AppShortcut>()
    var i: Int64 = 0
    while (i < n) {
      if (i != Int64(from)) {
        seq.add(items[i])
      }
      i++
    }
    let fin = ArrayList<AppShortcut>()
    let dest = Int64(to)
    var k: Int64 = 0
    while (k <= Int64(seq.size)) {
      if (k == dest) {
        fin.add(items[Int64(from)])
      }
      if (k < Int64(seq.size)) {
        fin.add(seq[k])
      }
      k++
    }
    var moved = false
    let ids = ArrayList<Int64>()
    i = 0
    while (i < Int64(fin.size)) {
      ids.add(fin[i].id)
      if (fin[i].id != items[i].id) {
        moved = true
      }
      i++
    }
    if (!moved) {
      repaint()
      return
    }
    applyVisibleOrder(ids)
  }

  /** 可见项按新顺序落位，其他分类的条目保持原位 */
  func applyVisibleOrder(ids: ArrayList<Int64>): Unit {
    let all = st.shortcuts()
    let out = ArrayList<Int64>()
    var k: Int64 = 0
    for (s in all) {
      var visible = false
      for (it in items) {
        if (it.id == s.id) {
          visible = true
          break
        }
      }
      if (visible) {
        if (k < Int64(ids.size)) {
          out.add(ids[k])
          k++
        }
      } else {
        out.add(s.id)
      }
    }
    st.reorderShortcuts(out)
    refresh()
  }
}

var SYSTEM_TOOL_LABELS: Array<String> = [
  "回收站", "控制面板", "Windows 设置", "任务管理器", "设备管理器", "服务",
  "注册表编辑器", "资源监视器", "任务计划程序", "命令提示符", "此电脑"]

var SYSTEM_TOOL_CMDS: Array<String> = [
  "shell:RecycleBinFolder", "control", "ms-settings:", "taskmgr", "devmgmt.msc", "services.msc",
  "regedit.exe", "resmon.exe", "taskschd.msc", "cmd.exe", "shell:MyComputerFolder"]

func systemToolLabels(): Array<String> {
  return SYSTEM_TOOL_LABELS
}

func systemToolCommand(label: String): String {
  var i: Int64 = 0
  while (i < Int64(SYSTEM_TOOL_LABELS.size)) {
    if (SYSTEM_TOOL_LABELS[i] == label) {
      return SYSTEM_TOOL_CMDS[i]
    }
    i++
  }
  return ""
}