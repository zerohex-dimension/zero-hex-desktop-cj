package zhex

import std.collection.*

/* ==================== 模态对话框基类 ==================== */

open class DlgWindow <: AppWindow {
  var title: String = ""
  var okText: String = "确定"
  var cancelText: String = "取消"
  var hasCancel: Bool = true
  var hasField: Bool = false
  var field: Field = Field("")
  var caretOn: Bool = true
  var finished: Bool = false
  var pressedIdx: Int32 = -1
  var hoverIdx: Int32 = -1
  var lastImeTick: UInt32 = 0
  var fieldCaretX: Int32 = 18
  var fieldCaretY: Int32 = 74

  init() {}

  func btnW(): Int32 {
    return 78
  }

  func okRect(): Rect {
    let bw = btnW()
    return Rect(w - 18 - bw, h - 46, bw, 30)
  }

  func cancelRect(): Rect {
    let bw = btnW()
    return Rect(w - 18 - bw - 10 - bw, h - 46, bw, 30)
  }

  func closeRect(): Rect {
    return Rect(w - 34, 6, 28, 28)
  }

  func createDlg(dw: Int32, dh: Int32): Bool {
    let wa = workArea()
    let sw = Int32(Float32(wa.right - wa.left) / UI_SCALE)
    let sh = Int32(Float32(wa.bottom - wa.top) / UI_SCALE)
    var px = wa.left + Int32(Float32(sw - dw) * UI_SCALE / 2.0)
    var py = wa.top + Int32(Float32(sh - dh) * UI_SCALE / 2.0)
    if (px < wa.left) {
      px = wa.left
    }
    if (py < wa.top) {
      py = wa.top
    }
    let ok = create("ZHexDlg", title, EX_LAYERED | EX_TOOLWINDOW | EX_TOPMOST,
      Int32(Float32(px) / UI_SCALE), Int32(Float32(py) / UI_SCALE), dw, dh)
    if (ok) {
      unsafe { SetTimer(hwnd, 1, 530, CPointer<Unit>()) }
    }
    return ok
  }

  func closeDlg(): Unit {
    if (finished) {
      return
    }
    finished = true
    unsafe { KillTimer(hwnd, 1) }
    unsafe { DestroyWindow(hwnd) }
  }

  /** 子类实现：内容绘制 / 内容点击；返回 true 表示已消费 */
  public open func paintContent(p: Painter): Unit {}
  public open func contentDown(cx: Int32, cy: Int32): Bool { return false }
  public open func contentMove(cx: Int32, cy: Int32): Unit {}
  public open func contentCursor(cx: Int32, cy: Int32): UIntNative { return IDC_ARROW }
  public open func contentKey(vk: Int32): Bool { return false }
  public open func contentChar(ch: UInt32): Bool { return false }
  public open func onOk(): Unit { closeDlg() }

  func handleChar(ch: UInt32): Unit {
    if (!hasField || ch < 32 || ch == 127) {
      return
    }
    if (unsafe { GetTickCount() } - lastImeTick < 80) {
      return
    }
    var ok = false
    if (ch <= 0x10FFFF) {
      try {
        field.insert(Rune(ch).toString())
        ok = true
      } catch (e: Exception) {
        ok = false
      }
    }
    if (ok) {
      field.composing = ""
      repaint()
    }
  }

  public override func onPaint(p: Painter): Unit {
    paintChromeFlat(p, w, h, 10, 42, C_WIN_BG, C_TITLE_BG)
    p.strokeRound(1, 1, w - 2, h - 2, 9, C_WIN_STROKE, 1)
    p.text(title, 18, 10, w - 64, 30, 14, C_TITLE_TEXT, true, 0, true)
    if (hoverIdx == 2) {
      p.fillRound(w - 34, 6, 28, 28, 4, C_TITLE_HOVER)
    }
    drawClose(p, w - 20, 20, 12, C_TITLE_ICON)
    paintContent(p)
    let ok = okRect()
    drawButton(p, ok.x, ok.y, ok.w, ok.h, okText, BTN_PRIMARY, hoverIdx == 1, true)
    if (hasCancel) {
      let ca = cancelRect()
      drawButton(p, ca.x, ca.y, ca.w, ca.h, cancelText, BTN_CARD, hoverIdx == 0, true)
    }
  }

  public override func onDown(cx: Int32, cy: Int32): Unit {
    if (closeRect().contains(cx, cy)) {
      pressedIdx = 2
      return
    }
    if (okRect().contains(cx, cy)) {
      pressedIdx = 1
      return
    }
    if (hasCancel && cancelRect().contains(cx, cy)) {
      pressedIdx = 0
      return
    }
    if (contentDown(cx, cy)) {
      repaint()
      return
    }
    pressedIdx = -1
  }

  public override func onUp(cx: Int32, cy: Int32): Unit {
    let idx = hitIndex(cx, cy)
    let was = pressedIdx
    pressedIdx = -1
    if (was == -1) {
      return
    }
    if (was != idx) {
      return
    }
    if (was == 2) {
      closeDlg()
    } else if (was == 1) {
      onOk()
    } else if (was == 0) {
      closeDlg()
    }
  }

  func hitIndex(cx: Int32, cy: Int32): Int32 {
    if (closeRect().contains(cx, cy)) {
      return 2
    }
    if (okRect().contains(cx, cy)) {
      return 1
    }
    if (hasCancel && cancelRect().contains(cx, cy)) {
      return 0
    }
    return -1
  }

  public override func onMove(cx: Int32, cy: Int32): Unit {
    let idx = hitIndex(cx, cy)
    if (idx != hoverIdx) {
      hoverIdx = idx
      repaint()
    }
    if (idx >= 0) {
      cursor(IDC_HAND)
    } else {
      cursor(contentCursor(cx, cy))
    }
    contentMove(cx, cy)
  }

  public open override func onKey(vk: Int32): Unit {
    if (vk == 0x1B) {
      closeDlg()
      return
    }
    if (vk == 0x0D) {
      onOk()
      return
    }
    if (hasField) {
      if (vk == 0x08) {
        if (!field.composing.isEmpty()) {
          return
        }
        field.backspace()
        repaint()
        return
      }
      if (vk == 0x2E) {
        field.delAt()
        repaint()
        return
      }
      if (vk == 0x25) {
        field.caretLeft()
        repaint()
        return
      }
      if (vk == 0x27) {
        field.caretRight()
        repaint()
        return
      }
      if (vk == 0x24) {
        field.caret = 0
        repaint()
        return
      }
      if (vk == 0x23) {
        field.caret = Int64(field.text.toRuneArray().size)
        repaint()
        return
      }
      let ctrl = (Int64(unsafe { GetKeyState(0x11) }) & 0x8000) != 0
      if (ctrl && vk == 0x56) {
        let t = clipboardText()
        var clean = ""
        for (r in t.toRuneArray()) {
          if (UInt32(r) >= 32) {
            clean += r.toString()
          }
        }
        field.insert(clean)
        repaint()
        return
      }
    }
    contentKey(vk)
  }

  public override func onChar(ch: UInt32): Unit {
    if (contentChar(ch)) {
      repaint()
      return
    }
    handleChar(ch)
  }

  public override func onImeStart(): Unit {
    if (!hasField) {
      return
    }
    imePlace(hwnd, field.caretX, field.caretY, scale)
  }

  public override func onImeComposition(flags: Int32): Unit {
    if (!hasField) {
      return
    }
    if ((flags & GCS_RESULTSTR) != 0) {
      let s = imeString(hwnd, GCS_RESULTSTR)
      if (!s.isEmpty()) {
        field.insert(s)
        lastImeTick = unsafe { GetTickCount() }
      }
      field.composing = ""
      repaint()
    } else if ((flags & GCS_COMPSTR) != 0) {
      field.composing = imeString(hwnd, GCS_COMPSTR)
      repaint()
    }
    imePlace(hwnd, field.caretX, field.caretY, scale)
  }

  public override func onImeEnd(): Unit {
    if (hasField && !field.composing.isEmpty()) {
      field.composing = ""
      repaint()
    }
  }

  public override func onTimer(id: UIntNative): Unit {
    if (id == 1) {
      caretOn = !caretOn
      if (hasField) {
        repaint()
      }
    }
  }

  public override func onDestroy(): Unit {
    finished = true
    unsafe { KillTimer(hwnd, 1) }
  }
}

func runDialog(d: DlgWindow): Unit {
  d.show(true)
  unsafe { SetFocus(d.hwnd) }
  var msg = MSG()
  while (!d.finished) {
    let r = unsafe { GetMessageW(inout msg, CPointer<Unit>(), 0, 0) }
    if (r <= 0) {
      break
    }
    unsafe { TranslateMessage(inout msg) }
    unsafe { DispatchMessageW(inout msg) }
  }
}

/* ==================== 单行输入 ==================== */

class InputDlg <: DlgWindow {
  var label: String = ""
  var err: String = ""
  var requireText: Bool = true
  var accepted: Bool = false

  init(title: String, label: String, initial: String, requireText: Bool) {
    super()
    this.title = title
    this.label = label
    this.requireText = requireText
    this.hasField = true
    this.field = Field(initial)
    this.fieldCaretX = 18
    this.fieldCaretY = 76
  }

  public override func paintContent(p: Painter): Unit {
    p.text(label, 18, 48, w - 36, 20, 12, C_TEXT2, false, 0, true)
    drawField(p, field, 18, 72, w - 36, 32, true, caretOn)
    if (!err.isEmpty()) {
      p.text(err, 18, 108, w - 36, 18, 11, C_DANGER, false, 0, false)
    }
    fieldCaretY = 72
    fieldCaretX = 18
  }

  public override func contentDown(cx: Int32, cy: Int32): Bool {
    if (Rect(10, 66, w - 20, 44).contains(cx, cy)) {
      field.placeCaretAt(cx, 28, field.scroll)
      return true
    }
    return false
  }

  public override func onOk(): Unit {
    let v = field.text.trimAscii()
    if (requireText && v.isEmpty()) {
      err = "内容不能为空"
      repaint()
      return
    }
    accepted = true
    closeDlg()
  }

  public override func contentCursor(cx: Int32, cy: Int32): UIntNative {
    if (Rect(10, 66, w - 20, 44).contains(cx, cy)) {
      return IDC_IBEAM
    }
    return IDC_ARROW
  }
}

func askText(title: String, label: String, initial: String, requireText: Bool): String {
  let d = InputDlg(title, label, initial, requireText)
  if (!d.createDlg(380, 196)) {
    return ""
  }
  runDialog(d)
  return if (d.accepted) { d.field.text.trimAscii() } else { "" }
}

/* ==================== 文本消息 / 确认 ==================== */

class MsgDlg <: DlgWindow {
  var msg: String = ""
  var confirmed: Bool = false

  init(title: String, msg: String, okText: String, hasCancel: Bool) {
    super()
    this.title = title
    this.msg = msg
    this.okText = okText
    this.hasCancel = hasCancel
  }

  public override func paintContent(p: Painter): Unit {
    drawWrapped(p, msg, 18, 52, w - 36, 12, C_TEXT, 0, 4, 20)
  }

  public override func onOk(): Unit {
    confirmed = true
    closeDlg()
  }
}

func showInfo(title: String, msg: String): Unit {
  let d = MsgDlg(title, msg, "确定", false)
  if (!d.createDlg(420, 190)) {
    return
  }
  runDialog(d)
}

func askConfirm(title: String, msg: String, okText: String): Bool {
  let d = MsgDlg(title, msg, okText, true)
  if (!d.createDlg(440, 210)) {
    return false
  }
  runDialog(d)
  return d.confirmed
}

/* ==================== 关于 ==================== */

class AboutDlg <: DlgWindow {
  init() {
    super()
    this.title = "关于 ${APP_TITLE}"
    this.okText = "确定"
    this.hasCancel = false
  }

  func info(p: Painter, y: Int32, key: String, value: String): Unit {
    p.text(key, 22, y, 92, 22, 12, C_TEXT3, false, 0, true)
    p.text(value, 116, y, w - 138, 22, 12, C_TEXT2, false, 0, true)
  }

  public override func paintContent(p: Painter): Unit {
    let ico = resourceIcon()
    if (!ico.isNull()) {
      p.icon(ico, 22, 52, 48)
    } else {
      let ai = appIcon()
      if (!ai.isNull()) {
        p.icon(ai, 22, 52, 48)
      }
    }
    p.text(APP_TITLE, 84, 50, w - 106, 26, 16, C_TEXT, true, 0, true)
    p.text("版本 ${APP_VERSION}", 84, 80, w - 106, 20, 11, C_TEXT2, false, 0, true)
    drawWrapped(p, "一款用仓颉（Cangjie）打造的 Windows 桌面助手，集快捷启动、桌面文件收纳与剪贴板历史于一体。",
      22, 114, w - 44, 11, C_TEXT2, 0, 2, 19)
    p.fillRect(22, 158, w - 44, 1, C_HAIRLINE)
    var y: Int32 = 170
    info(p, y, "快捷界面", "Ctrl+Alt+H 呼出 · 分类磁贴 · 拼音首字母搜索")
    y += 26
    info(p, y, "剪贴板历史", "Ctrl+Alt+V 呼出 · 记录文本 / 图片 / 文件")
    y += 26
    info(p, y, "桌面助手", "桌面文件收纳 · 自动归类 · 一键撤销")
    p.fillRect(22, y + 32, w - 44, 1, C_HAIRLINE)
    var iy: Int32 = y + 44
    info(p, iy, "数据目录", "%LOCALAPPDATA%\\ZeroHex")
    iy += 24
    info(p, iy, "技术栈", "Cangjie 1.2.1 · Win32 · GDI+ · SQLite")
    iy += 24
    info(p, iy, "开源协议", "Apache License 2.0")
    p.text("© 2026 零进制", 22, h - 86, w - 44, 18, 10, C_TEXT3, false, 0, true)
  }
}

func showAbout(): Unit {
  let d = AboutDlg()
  if (!d.createDlg(480, 430)) {
    return
  }
  runDialog(d)
}

/* ==================== 列表选择 ==================== */

class ListDlg <: DlgWindow {
  var items: ArrayList<String> = ArrayList<String>()
  var selected: Int32 = 0
  var start: Int32 = 0
  var accepted: Bool = false
  var hoverRow: Int32 = -1

  init(title: String, items: ArrayList<String>) {
    super()
    this.title = title
    this.items = items
  }

  func listTop(): Int32 {
    return 48
  }

  func listBottom(): Int32 {
    return h - 58
  }

  func rowH(): Int32 {
    return 30
  }

  func visibleRows(): Int32 {
    return (listBottom() - listTop()) / rowH()
  }

  public override func paintContent(p: Painter): Unit {
    let top = listTop()
    p.fillRound(10, top - 4, w - 20, listBottom() - top + 8, 6, C_HAIRLINE_SOFT)
    var i: Int32 = start
    var y = top
    while (i < Int32(items.size) && y + rowH() <= listBottom()) {
      let r = Rect(14, y, w - 28, rowH())
      if (i == hoverRow) {
        p.fillRound(r.x, r.y + 1, r.w, r.h - 2, 4, C_CARD_HOVER)
      }
      if (i == selected) {
        p.fillRound(r.x, r.y + 1, r.w, r.h - 2, 4, C_ACCENT_SOFT)
      }
      p.text(items[Int64(i)], r.x + 10, r.y, r.w - 20, r.h, 12,
        if (i == selected) { C_ACCENT_TEXT } else { C_TEXT }, false, 0, true)
      y += rowH()
      i++
    }
    if (Int32(items.size) > visibleRows()) {
      p.text("滚轮查看更多（${items.size} 项）", 18, listBottom() + 2, w - 36, 14, 10, C_TEXT3, false, 0, false)
    }
  }

  public override func contentDown(cx: Int32, cy: Int32): Bool {
    if (cx < 14 || cx > w - 14 || cy < listTop() || cy >= listBottom()) {
      return false
    }
    let row = start + (cy - listTop()) / rowH()
    if (row >= 0 && row < Int32(items.size)) {
      selected = row
      return true
    }
    return false
  }

  public override func contentMove(cx: Int32, cy: Int32): Unit {
    var r: Int32 = -1
    if (cx >= 14 && cx <= w - 14 && cy >= listTop() && cy < listBottom()) {
      let row = start + (cy - listTop()) / rowH()
      if (row >= 0 && row < Int32(items.size)) {
        r = row
      }
    }
    if (r != hoverRow) {
      hoverRow = r
      repaint()
    }
  }

  public override func onWheel(delta: Int32): Unit {
    if (delta < 0) {
      if (start + visibleRows() < Int32(items.size)) {
        start++
      }
    } else if (start > 0) {
      start--
    }
    repaint()
  }

  public override func onDoubleClick(cx: Int32, cy: Int32): Unit {
    onOk()
  }

  public override func onOk(): Unit {
    if (selected >= 0 && selected < Int32(items.size)) {
      accepted = true
      closeDlg()
    }
  }

  public open override func onKey(vk: Int32): Unit {
    if (vk == 0x26) {
      if (selected > 0) {
        selected--
      }
      ensureVisible()
      repaint()
      return
    }
    if (vk == 0x28) {
      if (selected < Int32(items.size) - 1) {
        selected++
      }
      ensureVisible()
      repaint()
      return
    }
    super.onKey(vk)
  }

  func ensureVisible(): Unit {
    if (selected < start) {
      start = selected
    }
    if (selected >= start + visibleRows()) {
      start = selected - visibleRows() + 1
    }
    if (start < 0) {
      start = 0
    }
  }
}

func chooseIndex(title: String, items: ArrayList<String>): Int32 {
  return chooseIndexSel(title, items, 0)
}

/** 同 chooseIndex，但预先选中 sel（用于编辑已有项） */
func chooseIndexSel(title: String, items: ArrayList<String>, sel: Int32): Int32 {
  let d = ListDlg(title, items)
  var dh: Int32 = 120 + Int32(items.size) * 30
  if (dh > 520) {
    dh = 520
  }
  if (!d.createDlg(380, dh)) {
    return -1
  }
  // 必须等窗口按 dh 创建后再定位，否则 visibleRows 以高度 0 计算会把首项滚出可视区
  if (sel >= 0 && sel < Int32(items.size)) {
    d.selected = sel
    d.ensureVisible()
    d.repaint()
  }
  runDialog(d)
  return if (d.accepted) { d.selected } else { -1 }
}

/* ==================== 文件夹 / 文件选择 ==================== */

func pickFolder(owner: CPointer<Unit>, title: String): String {
  let bi = zeroBuf(64)
  let disp = unsafe { LibC.malloc<UInt16>(count: 260) }
  unsafe { disp.write(0, UInt16(0)) }
  let wt = toWide(title)
  putPtr(bi, 0, owner)
  putPtr(bi, 2, CPointer<Unit>(disp))
  putPtr(bi, 3, CPointer<Unit>(wt))
  putU32(bi, 8, 0x51)
  let pidl = unsafe { SHBrowseForFolderW(bi) }
  freeWide(wt)
  var out = ""
  if (!pidl.isNull()) {
    let buf = unsafe { LibC.malloc<UInt16>(count: 1024) }
    unsafe { buf.write(0, UInt16(0)) }
    unsafe { SHGetPathFromIDListW(pidl, buf) }
    out = fromWide(buf)
    unsafe { LibC.free(buf) }
    unsafe { CoTaskMemFree(pidl) }
  }
  unsafe { LibC.free(disp) }
  freeBuf(bi)
  return out
}

/** 拼多段以 NUL 分隔的宽字符串（过滤器用） */
func wideMulti(parts: ArrayList<String>): CPointer<UInt16> {
  var units = ArrayList<UInt16>()
  for (s in parts) {
    for (r in s.toRuneArray()) {
      let cp = UInt32(r)
      if (cp <= 0xFFFF) {
        units.add(UInt16(cp))
      } else {
        let v = cp - 0x10000
        units.add(UInt16(0xD800 + ((v >> 10) & 0x3FF)))
        units.add(UInt16(0xDC00 + (v & 0x3FF)))
      }
    }
    units.add(UInt16(0))
  }
  units.add(UInt16(0))
  let p = unsafe { LibC.malloc<UInt16>(count: Int64(units.size)) }
  for (i in 0..units.size) {
    unsafe { p.write(Int64(i), units[i]) }
  }
  return p
}

func pickApps(owner: CPointer<Unit>, title: String): ArrayList<String> {
  let out = ArrayList<String>()
  let ofn = zeroBuf(152)
  let fileBuf = unsafe { LibC.malloc<UInt16>(count: 8192) }
  unsafe { fileBuf.write(0, UInt16(0)) }
  let filter = wideMulti(ArrayList<String>(["程序与快捷方式", "*.exe;*.lnk;*.bat;*.cmd;*.msi;*.url", "所有文件", "*.*"]))
  let wt = toWide(title)
  putU32(ofn, 0, 152)
  putPtr(ofn, 1, owner)
  putPtr(ofn, 3, CPointer<Unit>(filter))
  putU32(ofn, 11, 1)
  putPtr(ofn, 6, CPointer<Unit>(fileBuf))
  putU32(ofn, 14, 8192)
  putPtr(ofn, 11, CPointer<Unit>(wt))
  putU32(ofn, 24, 0x80000 | 0x1000 | 0x800 | 0x200 | 0x8 | 0x4)
  if (unsafe { GetOpenFileNameW(ofn) } != 0) {
    var parts = ArrayList<String>()
    var off: Int64 = 0
    while (off < 8192) {
      // wideLenAt 返回的是结束下标而非长度，必须减去起点，否则会跳过结尾双 NUL 一直越界扫描
      let n = wideLenAt(fileBuf, off) - off
      if (n <= 0) {
        break
      }
      parts.add(fromWideAt(fileBuf, off))
      off += n + 1
    }
    if (parts.size == 1) {
      out.add(parts[0])
    } else if (parts.size > 1) {
      let dir = parts[0]
      var i: Int64 = 1
      while (i < parts.size) {
        out.add(pathJoin(dir, parts[Int64(i)]))
        i++
      }
    }
  }
  unsafe { LibC.free(fileBuf) }
  unsafe { LibC.free(filter) }
  freeWide(wt)
  freeBuf(ofn)
  return out
}

/** 打开 URL 输入（预填 https://），返回空串表示取消 */
func askUrl(): String {
  return askText("添加网页快捷方式", "网址（如 https://www.example.com）", "https://", true)
}

/** 选择窗口背景图片，返回空串表示取消 */
func pickImageFile(owner: CPointer<Unit>, title: String): String {
  let ofn = zeroBuf(152)
  let fileBuf = unsafe { LibC.malloc<UInt16>(count: 4096) }
  unsafe { fileBuf.write(0, UInt16(0)) }
  let filter = wideMulti(ArrayList<String>(["图片", "*.jpg;*.jpeg;*.png;*.bmp;*.gif", "所有文件", "*.*"]))
  let wt = toWide(title)
  putU32(ofn, 0, 152)
  putPtr(ofn, 1, owner)
  putPtr(ofn, 3, CPointer<Unit>(filter))
  putU32(ofn, 11, 1)
  putPtr(ofn, 6, CPointer<Unit>(fileBuf))
  putU32(ofn, 14, 4096)
  putPtr(ofn, 11, CPointer<Unit>(wt))
  putU32(ofn, 24, 0x80000 | 0x1000 | 0x800 | 0x200 | 0x8 | 0x4)
  var picked = ""
  if (unsafe { GetOpenFileNameW(ofn) } != 0) {
    picked = fromWide(fileBuf)
  }
  unsafe { LibC.free(fileBuf) }
  unsafe { LibC.free(filter) }
  freeWide(wt)
  freeBuf(ofn)
  return picked
}

/** 选择自定义图标文件，返回空串表示取消 */
func pickIconFile(owner: CPointer<Unit>, title: String): String {
  let ofn = zeroBuf(152)
  let fileBuf = unsafe { LibC.malloc<UInt16>(count: 4096) }
  unsafe { fileBuf.write(0, UInt16(0)) }
  let filter = wideMulti(ArrayList<String>(["图标图片", "*.ico;*.png;*.bmp;*.jpg;*.jpeg", "所有文件", "*.*"]))
  let wt = toWide(title)
  putU32(ofn, 0, 152)
  putPtr(ofn, 1, owner)
  putPtr(ofn, 3, CPointer<Unit>(filter))
  putU32(ofn, 11, 1)
  putPtr(ofn, 6, CPointer<Unit>(fileBuf))
  putU32(ofn, 14, 4096)
  putPtr(ofn, 11, CPointer<Unit>(wt))
  putU32(ofn, 24, 0x80000 | 0x1000 | 0x800 | 0x200 | 0x8 | 0x4)
  var picked = ""
  if (unsafe { GetOpenFileNameW(ofn) } != 0) {
    picked = fromWide(fileBuf)
  }
  unsafe { LibC.free(fileBuf) }
  unsafe { LibC.free(filter) }
  freeWide(wt)
  freeBuf(ofn)
  return picked
}