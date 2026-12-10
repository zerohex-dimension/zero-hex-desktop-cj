package zhex

import std.collection.*

/* ==================== 收纳规则管理 ==================== */

class RuleDlg <: DlgWindow {
  var desk: DeskService
  var rules: ArrayList<DeskRule> = ArrayList<DeskRule>()
  var sel: Int32 = 0
  var start: Int32 = 0
  var hoverRow: Int32 = -1
  var hoverBtn: Int32 = -1
  var status: String = ""

  init(desk: DeskService) {
    super()
    this.desk = desk
    this.title = "收纳规则"
    this.okText = "关闭"
    this.hasCancel = false
    this.rules = desk.loadRules()
  }

  func listTop(): Int32 {
    return 66
  }

  func listBottom(): Int32 {
    return h - 100
  }

  func rowH(): Int32 {
    return 38
  }

  func visibleRows(): Int32 {
    return (listBottom() - listTop()) / rowH()
  }

  func addR(): Rect {
    return Rect(18, h - 46, 74, 30)
  }

  func editR(): Rect {
    return Rect(100, h - 46, 74, 30)
  }

  func delR(): Rect {
    return Rect(182, h - 46, 74, 30)
  }

  func upR(): Rect {
    return Rect(264, h - 46, 74, 30)
  }

  func downR(): Rect {
    return Rect(346, h - 46, 74, 30)
  }

  func hasSel(): Bool {
    return sel >= 0 && sel < Int32(rules.size)
  }

  func rowAt(cx: Int32, cy: Int32): Int32 {
    if (cx < 14 || cx > w - 14 || cy < listTop() || cy >= listBottom()) {
      return -1
    }
    let row = start + (cy - listTop()) / rowH()
    if (row >= 0 && row < Int32(rules.size)) {
      return row
    }
    return -1
  }

  public override func paintContent(p: Painter): Unit {
    let top = listTop()
    p.fillRound(10, top - 4, w - 20, listBottom() - top + 8, 6, C_HAIRLINE_SOFT)
    p.text("按从上到下的顺序匹配，先命中先生效；手动归类优先于规则，分类被删的规则自动跳过。",
      18, 42, w - 36, 16, 10, C_TEXT3, false, 0, true)
    if (rules.size == 0) {
      p.text("还没有规则。点“新建”添加一条，例如：扩展名 docx, xlsx → 归档",
        w / 2 - 190, top + 14, 380, 20, 11, C_TEXT3, false, 0, true)
    }
    var i: Int32 = start
    var y = top
    while (i < Int32(rules.size) && y + rowH() <= listBottom()) {
      let r = rules[Int64(i)]
      if (i == hoverRow) {
        p.fillRound(14, y + 1, w - 28, rowH() - 2, 4, C_CARD_HOVER)
      }
      if (i == sel) {
        p.fillRound(14, y + 1, w - 28, rowH() - 2, 4, C_ACCENT_SOFT)
      }
      drawCheckbox(p, 24, y + (rowH() - 18) / 2, r.enabled, false, "")
      p.text(ruleDesc(r), 54, y, w - 54 - 14, rowH(), 12,
        if (i == sel) { C_ACCENT_TEXT } else { C_TEXT }, false, 0, true)
      y += rowH()
      i++
    }
    if (Int32(rules.size) > visibleRows()) {
      p.text("滚轮查看更多（共 ${rules.size} 条）", 18, listBottom() + 2, w - 36, 14, 10, C_TEXT3, false, 0, false)
    }
    let ok = hasSel()
    let upOk = ok && sel > 0
    let downOk = ok && sel < Int32(rules.size) - 1
    drawButton(p, addR().x, addR().y, addR().w, addR().h, "新建", BTN_CARD, hoverBtn == 0, true)
    drawButton(p, editR().x, editR().y, editR().w, editR().h, "编辑", BTN_CARD, hoverBtn == 1, ok)
    drawButton(p, delR().x, delR().y, delR().w, delR().h, "删除", BTN_CARD, hoverBtn == 2, ok)
    drawButton(p, upR().x, upR().y, upR().w, upR().h, "上移", BTN_CARD, hoverBtn == 3, upOk)
    drawButton(p, downR().x, downR().y, downR().w, downR().h, "下移", BTN_CARD, hoverBtn == 4, downOk)
    if (!status.isEmpty()) {
      p.text(status, 18, h - 66, w - 36, 14, 10, C_TEXT3, false, 0, true)
    }
  }

  public override func contentDown(cx: Int32, cy: Int32): Bool {
    if (addR().contains(cx, cy)) {
      createRule()
      return true
    }
    if (editR().contains(cx, cy)) {
      if (hasSel()) {
        editRule(sel)
      }
      return true
    }
    if (delR().contains(cx, cy)) {
      if (hasSel()) {
        deleteRule(sel)
      }
      return true
    }
    if (upR().contains(cx, cy)) {
      moveRule(-1)
      return true
    }
    if (downR().contains(cx, cy)) {
      moveRule(1)
      return true
    }
    let row = rowAt(cx, cy)
    if (row >= 0) {
      sel = row
      if (cx >= 20 && cx <= 46) {
        let r = rules[Int64(row)]
        r.enabled = !r.enabled
        desk.saveRules(rules)
        status = if (r.enabled) { "已启用该规则" } else { "已停用该规则" }
      }
      ensureVisible()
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
    } else if (upR().contains(cx, cy)) {
      hb = 3
    } else if (downR().contains(cx, cy)) {
      hb = 4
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
      || delR().contains(cx, cy) || upR().contains(cx, cy) || downR().contains(cx, cy)) {
      return IDC_HAND
    }
    return IDC_ARROW
  }

  public override func onWheel(delta: Int32): Unit {
    if (delta < 0) {
      if (start + visibleRows() < Int32(rules.size)) {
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
      editRule(row)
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
      if (sel < Int32(rules.size) - 1) {
        sel++
      }
      ensureVisible()
      repaint()
      return true
    }
    if (vk == 0x2E) {
      if (hasSel()) {
        deleteRule(sel)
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

  func createRule(): Unit {
    let kinds = ArrayList<String>()
    kinds.add("按扩展名归类（如 docx、xlsx、pdf）")
    kinds.add("按名称关键词归类（文件名或文件夹名包含任意关键词）")
    let k = chooseIndex("选择规则条件", kinds)
    if (k < 0) {
      return
    }
    let kind = if (k == 0) { "EXT" } else { "NAME" }
    let label = if (kind == "EXT") {
      "扩展名（多个用逗号或空格隔开，如：docx, xlsx, pdf）"
    } else {
      "关键词（多个用逗号或空格隔开，如：报告, 发票）"
    }
    let pv = askText("规则关键词", label, "", true)
    if (pv.isEmpty()) {
      return
    }
    let groups = desk.allGroups()
    let gi = chooseIndex("归入分类", groups)
    if (gi < 0) {
      return
    }
    let r = DeskRule()
    r.enabled = true
    r.kind = kind
    r.pattern = pv
    r.group = groups[Int64(gi)]
    rules.add(r)
    sel = Int32(rules.size) - 1
    desk.saveRules(rules)
    status = "已新建规则：${ruleDesc(r)}"
    ensureVisible()
  }

  func editRule(idx: Int32): Unit {
    if (idx < 0 || idx >= Int32(rules.size)) {
      return
    }
    let cur = rules[Int64(idx)]
    let kinds = ArrayList<String>()
    kinds.add("按扩展名归类（如 docx、xlsx、pdf）")
    kinds.add("按名称关键词归类（文件名或文件夹名包含任意关键词）")
    let k = chooseIndexSel("选择规则条件", kinds, if (cur.kind == "EXT") { 0 } else { 1 })
    if (k < 0) {
      return
    }
    let kind = if (k == 0) { "EXT" } else { "NAME" }
    let label = if (kind == "EXT") {
      "扩展名（多个用逗号或空格隔开，如：docx, xlsx, pdf）"
    } else {
      "关键词（多个用逗号或空格隔开，如：报告, 发票）"
    }
    let initial = if (kind == cur.kind) { cur.pattern } else { "" }
    let pv = askText("规则关键词", label, initial, true)
    if (pv.isEmpty()) {
      return
    }
    let groups = desk.allGroups()
    var gsel: Int32 = 0
    var gi0: Int32 = 0
    for (gn in groups) {
      if (gn == cur.group) {
        gsel = gi0
      }
      gi0++
    }
    let gi = chooseIndexSel("归入分类", groups, gsel)
    if (gi < 0) {
      return
    }
    cur.kind = kind
    cur.pattern = pv
    cur.group = groups[Int64(gi)]
    desk.saveRules(rules)
    status = "已修改规则：${ruleDesc(cur)}"
  }

  func deleteRule(idx: Int32): Unit {
    if (idx < 0 || idx >= Int32(rules.size)) {
      return
    }
    let r = rules[Int64(idx)]
    if (!askConfirm("删除规则", "确定删除规则“${ruleDesc(r)}”吗？\n已归类的文件不会被移动。", "删除")) {
      return
    }
    rules.remove(at: Int64(idx))
    if (sel >= Int32(rules.size)) {
      sel = Int32(rules.size) - 1
    }
    desk.saveRules(rules)
    status = "已删除规则"
    ensureVisible()
  }

  func moveRule(dir: Int32): Unit {
    if (!hasSel()) {
      return
    }
    let to = sel + dir
    if (to < 0 || to >= Int32(rules.size)) {
      return
    }
    let a = rules[Int64(sel)]
    rules[Int64(sel)] = rules[Int64(to)]
    rules[Int64(to)] = a
    sel = to
    desk.saveRules(rules)
    status = "已调整规则顺序"
    ensureVisible()
  }
}

/** 打开收纳规则管理；返回是否有改动（供设置页决定是否刷新桌面助手） */
func manageRules(desk: DeskService): Bool {
  let before = desk.loadRules()
  let d = RuleDlg(desk)
  if (!d.createDlg(560, 480)) {
    return false
  }
  runDialog(d)
  let after = desk.loadRules()
  if (before.size != after.size) {
    return true
  }
  var i: Int64 = 0
  while (i < Int64(before.size)) {
    let a = before[i]
    let b = after[i]
    if (a.enabled != b.enabled || a.kind != b.kind || a.pattern != b.pattern || a.group != b.group) {
      return true
    }
    i++
  }
  return false
}
