package zhex

import std.collection.*

/* ==================== 快捷键管理 ==================== */

class HotkeyRef {
  var label: String = ""
  var spec: String = ""

  init() {}

  init(label: String, spec: String) {
    this.label = label
    this.spec = spec
  }
}

/** 录制快捷键：确认返回组合文本，取消返回空串 */
class KeyCaptureDlg <: DlgWindow {
  var spec: String = ""
  var err: String = ""
  var taken: ArrayList<HotkeyRef> = ArrayList<HotkeyRef>()
  var accepted: Bool = false

  init(initial: String, taken: ArrayList<HotkeyRef>) {
    super()
    this.title = "录制快捷键"
    this.okText = "确定"
    this.hasCancel = true
    this.spec = initial
    this.taken = taken
  }

  public override func paintContent(p: Painter): Unit {
    drawWrapped(p, "按下新的快捷键组合，需包含至少一个修饰键（Ctrl / Alt / Shift / Win）；"
      + "主键支持字母、数字、F1-F12 与空格。",
      18, 48, w - 36, 11, C_TEXT2, 0, 3, 18)
    let r = Rect(18, 112, w - 36, 38)
    p.fillRound(r.x, r.y, r.w, r.h, 4, C_INPUT)
    p.fillRect(r.x + 1, r.y + r.h - 2, r.w - 2, 2, C_ACCENT)
    if (spec.isEmpty()) {
      p.text("等待按键…", r.x + 12, r.y, r.w - 24, r.h, 12, C_TEXT3, false, 0, true)
    } else {
      p.text(spec, r.x + 12, r.y, r.w - 24, r.h, 14, C_TEXT, true, 0, true)
    }
    if (!err.isEmpty()) {
      p.text(err, 18, 158, w - 36, 18, 11, C_DANGER, false, 0, false)
    }
  }

  public override func contentKey(vk: Int32): Bool {
    return captureKey(vk)
  }

  public open override func onSysKey(vk: Int32): Bool {
    return captureKey(vk)
  }

  func captureKey(vk: Int32): Bool {
    if (vk == 0x10 || vk == 0x11 || vk == 0x12 || vk == 0x5B || vk == 0x5C || vk == 0x5D) {
      return true
    }
    let keyName = hkKeyName(vk)
    if (keyName.isEmpty()) {
      return true
    }
    let m = hkMods()
    if (m == 0) {
      err = "需要一个修饰键（Ctrl / Alt / Shift / Win）"
      repaint()
      return true
    }
    let ns = hkModSpec(m) + keyName
    for (t in taken) {
      if (sameHotkey(t.spec, ns)) {
        err = "与「${t.label}」（${t.spec}）冲突，请换一个组合"
        repaint()
        return true
      }
    }
    if (!hotkeyFree(hwnd, ns)) {
      err = "该组合已被其他程序占用，请换一个组合"
      repaint()
      return true
    }
    spec = ns
    err = ""
    repaint()
    return true
  }

  public override func onOk(): Unit {
    if (spec.isEmpty()) {
      err = "请先按下快捷键组合"
      repaint()
      return
    }
    accepted = true
    closeDlg()
  }
}

func captureHotkeyDlg(initial: String, taken: ArrayList<HotkeyRef>): String {
  let d = KeyCaptureDlg(initial, taken)
  if (!d.createDlg(480, 240)) {
    return ""
  }
  runDialog(d)
  return if (d.accepted) { d.spec } else { "" }
}

/** 由目标推导默认名称：URL 去掉协议头，其余取文件名 */
func deriveHotkeyName(target: String): String {
  let r = target.toRuneArray()
  var i: Int64 = 0
  while (i + 2 < r.size) {
    if (r[i] == r':' && r[i + 1] == r'/' && r[i + 2] == r'/') {
      var out = ""
      var n = i + 3
      while (n < r.size) {
        out += r[n].toString()
        n++
      }
      return if (out.isEmpty()) { target } else { out }
    }
    i++
  }
  let name = fileNameOf(target)
  return if (name.isEmpty()) { target } else { name }
}

/* ==================== 管理窗口 ==================== */

class HotkeyDlg <: DlgWindow {
  var st: Storage
  var hotkeys: ArrayList<AppHotkey> = ArrayList<AppHotkey>()
  var builtins: ArrayList<HotkeyRef> = ArrayList<HotkeyRef>()
  var sel: Int32 = -1
  var start: Int32 = 0
  var hoverRow: Int32 = -1
  var hoverBtn: Int32 = -1
  var status: String = ""

  init(st: Storage) {
    super()
    this.st = st
    this.title = "快捷键管理"
    this.okText = "关闭"
    this.hasCancel = false
    this.hotkeys = st.hotkeys()
    this.builtins.add(HotkeyRef("快捷界面 显示/隐藏",
      st.setting("quickbar.hotkey", "CTRL+ALT+H")))
    this.builtins.add(HotkeyRef("剪贴板历史 唤出",
      st.setting("clip.hotkey", "CTRL+ALT+V")))
    if (!this.hotkeys.isEmpty()) {
      this.sel = 0
    }
  }

  func listTop(): Int32 {
    return 222
  }

  func listBottom(): Int32 {
    return h - 104
  }

  func rowH(): Int32 {
    return 44
  }

  func visibleRows(): Int32 {
    return (listBottom() - listTop()) / rowH()
  }

  func addR(): Rect {
    return Rect(18, h - 46, 78, 30)
  }

  func editR(): Rect {
    return Rect(104, h - 46, 78, 30)
  }

  func delR(): Rect {
    return Rect(190, h - 46, 78, 30)
  }

  func hasSel(): Bool {
    return sel >= 0 && sel < Int32(hotkeys.size)
  }

  func rowAt(cx: Int32, cy: Int32): Int32 {
    if (cx < 14 || cx > w - 14 || cy < listTop() || cy >= listBottom()) {
      return -1
    }
    let row = start + (cy - listTop()) / rowH()
    if (row >= 0 && row < Int32(hotkeys.size)) {
      return row
    }
    return -1
  }

  /** 录制时需要避开的组合：内置 + 其他自定义（skipId 为正在编辑的条目） */
  func takenList(skipId: Int64): ArrayList<HotkeyRef> {
    let list = ArrayList<HotkeyRef>()
    for (b in builtins) {
      list.add(b)
    }
    for (hk in hotkeys) {
      if (hk.id != skipId) {
        list.add(HotkeyRef("自定义 ${hk.name}", hk.spec))
      }
    }
    return list
  }

  public override func paintContent(p: Painter): Unit {
    drawWrapped(p, "自定义快捷键为全局热键，按下后打开指定的程序 / 文件 / 文件夹 / 网址；"
      + "内置快捷键请在设置中修改。",
      18, 44, w - 36, 11, C_TEXT3, 0, 2, 18)

    p.text("内置快捷键", 18, 88, 200, 20, 13, C_TEXT, true, 0, true)
    var by: Int32 = 116
    for (b in builtins) {
      p.fillRound(14, by, w - 28, 28, 4, C_HAIRLINE_SOFT)
      p.text(b.spec, 26, by, 160, 28, 11, C_TEXT2, true, 0, true)
      p.text(b.label, 196, by, w - 216, 28, 11, C_TEXT2, false, 0, true)
      by += 32
    }
    p.fillRect(18, 186, w - 36, 1, C_HAIRLINE)
    p.text("自定义快捷键", 18, 194, 200, 20, 13, C_TEXT, true, 0, true)

    let top = listTop()
    p.fillRound(10, top - 4, w - 20, listBottom() - top + 8, 6, C_HAIRLINE_SOFT)
    if (hotkeys.isEmpty()) {
      p.text("还没有自定义快捷键。点“新建”录制组合键，再选择要启动的目标。",
        w / 2 - 230, top + 16, 460, 20, 11, C_TEXT3, false, 1, true)
    }
    var i: Int32 = start
    var y = top
    while (i < Int32(hotkeys.size) && y + rowH() <= listBottom()) {
      let hk = hotkeys[Int64(i)]
      if (i == hoverRow) {
        p.fillRound(14, y + 1, w - 28, rowH() - 2, 4, C_CARD_HOVER)
      }
      if (i == sel) {
        p.fillRound(14, y + 1, w - 28, rowH() - 2, 4, C_ACCENT_SOFT)
        p.fillRound(16, y + 12, 3, rowH() - 22, 1, C_ACCENT)
      }
      let ink: UInt32 = if (i == sel) { C_ACCENT_TEXT } else { C_TEXT }
      p.text(hk.spec, 30, y + 3, 150, 18, 12, ink, true, 0, true)
      p.text(hk.name, 186, y + 3, w - 206, 18, 12, C_TEXT, false, 0, true)
      p.text(hk.target, 186, y + 22, w - 206, 16, 10, C_TEXT3, false, 0, false)
      y += rowH()
      i++
    }
    if (Int32(hotkeys.size) > visibleRows()) {
      p.text("滚轮查看更多（共 ${hotkeys.size} 条）", 18, listBottom() + 2, w - 36, 14, 10, C_TEXT3, false, 0, false)
    }

    let ok = hasSel()
    drawButton(p, addR().x, addR().y, addR().w, addR().h, "新建", BTN_CARD, hoverBtn == 0, true)
    drawButton(p, editR().x, editR().y, editR().w, editR().h, "编辑", BTN_CARD, hoverBtn == 1, ok)
    drawButton(p, delR().x, delR().y, delR().w, delR().h, "删除", BTN_CARD, hoverBtn == 2, ok)

    let note = if (status.isEmpty()) { "修改将在关闭本窗口后生效。" } else { status }
    p.text(note, 280, h - 46, w - 280 - 108, 30, 10, C_TEXT3, false, 0, true)
  }

  public override func contentDown(cx: Int32, cy: Int32): Bool {
    if (addR().contains(cx, cy)) {
      newHotkey()
      return true
    }
    if (editR().contains(cx, cy)) {
      if (hasSel()) {
        editHotkey()
      }
      return true
    }
    if (delR().contains(cx, cy)) {
      if (hasSel()) {
        removeHotkey()
      }
      return true
    }
    let row = rowAt(cx, cy)
    if (row >= 0) {
      sel = row
      ensureVisible()
      repaint()
      return true
    }
    return false
  }

  public override func contentMove(cx: Int32, cy: Int32): Unit {
    var hr = rowAt(cx, cy)
    var hb: Int32 = -1
    if (addR().contains(cx, cy)) {
      hb = 0
    } else if (editR().contains(cx, cy)) {
      hb = 1
    } else if (delR().contains(cx, cy)) {
      hb = 2
    }
    if (hb >= 0) {
      hr = -1
    }
    if (hr != hoverRow || hb != hoverBtn) {
      hoverRow = hr
      hoverBtn = hb
      repaint()
    }
  }

  public override func contentCursor(cx: Int32, cy: Int32): UIntNative {
    if (rowAt(cx, cy) >= 0 || addR().contains(cx, cy) || editR().contains(cx, cy)
      || delR().contains(cx, cy)) {
      return IDC_HAND
    }
    return IDC_ARROW
  }

  public override func onWheel(delta: Int32): Unit {
    if (delta < 0) {
      if (start + visibleRows() < Int32(hotkeys.size)) {
        start++
      }
    } else if (start > 0) {
      start--
    }
    repaint()
  }

  public override func onDoubleClick(cx: Int32, cy: Int32): Unit {
    let row = rowAt(cx, cy)
    if (row >= 0) {
      sel = row
      editHotkey()
    }
  }

  public override func contentKey(vk: Int32): Bool {
    if (vk == 0x26) {
      if (sel > 0) {
        sel--
      }
      ensureVisible()
      repaint()
      return true
    }
    if (vk == 0x28) {
      if (sel < Int32(hotkeys.size) - 1) {
        sel++
      }
      ensureVisible()
      repaint()
      return true
    }
    if (vk == 0x2E) {
      if (hasSel()) {
        removeHotkey()
      }
      return true
    }
    return false
  }

  func ensureVisible(): Unit {
    if (sel < start) {
      start = sel
    }
    if (sel >= start + visibleRows()) {
      start = sel - visibleRows() + 1
    }
    if (start < 0) {
      start = 0
    }
  }

  func pickTarget(): String {
    let kinds = ArrayList<String>()
    kinds.add("应用程序或文件（exe / 文档 / 任意文件）")
    kinds.add("文件夹（在资源管理器中打开）")
    kinds.add("网址（用默认浏览器打开）")
    let k = chooseIndex("选择要启动的目标", kinds)
    if (k < 0) {
      return ""
    }
    if (k == 0) {
      let picked = pickApps(hwnd, "选择要启动的程序或文件")
      if (picked.isEmpty()) {
        return ""
      }
      return picked[0]
    }
    if (k == 1) {
      return pickFolder(hwnd, "选择要打开的文件夹")
    }
    let url = askUrl()
    if (url.isEmpty() || url == "https://") {
      return ""
    }
    return url
  }

  func newHotkey(): Unit {
    let spec = captureHotkeyDlg("", takenList(-1))
    if (spec.isEmpty()) {
      return
    }
    let target = pickTarget()
    if (target.isEmpty()) {
      return
    }
    let name = deriveHotkeyName(target)
    st.addHotkey(name, spec, target)
    hotkeys = st.hotkeys()
    sel = Int32(hotkeys.size) - 1
    status = "已新增 ${spec}，关闭本窗口后生效。"
    ensureVisible()
    repaint()
  }

  func editHotkey(): Unit {
    if (!hasSel()) {
      return
    }
    let hk = hotkeys[Int64(sel)]
    let actions = ArrayList<String>()
    actions.add("更换快捷键（当前 ${hk.spec}）")
    actions.add("更换目标（当前 ${deriveHotkeyName(hk.target)}）")
    actions.add("重命名（当前 ${hk.name}）")
    let k = chooseIndex("编辑「${hk.name}」", actions)
    if (k < 0) {
      return
    }
    if (k == 0) {
      let ns = captureHotkeyDlg(hk.spec, takenList(hk.id))
      if (ns.isEmpty()) {
        return
      }
      st.updateHotkey(hk.id, hk.name, ns, hk.target)
      status = "已改为 ${ns}，关闭本窗口后生效。"
    } else if (k == 1) {
      let target = pickTarget()
      if (target.isEmpty()) {
        return
      }
      let nm = deriveHotkeyName(target)
      st.updateHotkey(hk.id, nm, hk.spec, target)
      status = "已更换目标，关闭本窗口后生效。"
    } else {
      let nm = askText("重命名快捷键", "名称", hk.name, true)
      if (nm.isEmpty()) {
        return
      }
      st.updateHotkey(hk.id, nm, hk.spec, hk.target)
      status = "已重命名，关闭本窗口后生效。"
    }
    hotkeys = st.hotkeys()
    repaint()
  }

  func removeHotkey(): Unit {
    if (!hasSel()) {
      return
    }
    let hk = hotkeys[Int64(sel)]
    if (!askConfirm("删除快捷键", "确定删除「${hk.name}」（${hk.spec}）吗？", "删除")) {
      return
    }
    st.deleteHotkey(hk.id)
    hotkeys = st.hotkeys()
    if (sel >= Int32(hotkeys.size)) {
      sel = Int32(hotkeys.size) - 1
    }
    status = "已删除，关闭本窗口后生效。"
    ensureVisible()
    repaint()
  }
}
