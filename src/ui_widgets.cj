package zhex

import std.collection.*
import std.convert.*
import std.math.*

/* ==================== 通用小工具 ==================== */

func clampI(v: Int64, lo: Int64, hi: Int64): Int32 {
  if (v < lo) {
    return Int32(lo)
  }
  if (v > hi) {
    return Int32(hi)
  }
  return Int32(v)
}

func clampF(v: Float64, lo: Float64, hi: Float64): Float64 {
  if (v < lo) {
    return lo
  }
  if (v > hi) {
    return hi
  }
  return v
}

func parseF(v: String, def: Float64): Float64 {
  if (v.isEmpty()) {
    return def
  }
  try {
    return Float64.parse(v)
  } catch (e: Exception) {
    return def
  }
}

func parseI(v: String, def: Int64): Int64 {
  if (v.isEmpty()) {
    return def
  }
  try {
    return Int64.parse(v)
  } catch (e: Exception) {
    return def
  }
}

func intText(v: Int64): String {
  return v.toString()
}

func pctText(v: Float64): String {
  return "${Int64(v * 100.0 + 0.5)}%"
}

/** 按逻辑宽度折行（逐字符累加，\n 视为硬换行），返回最多 maxLines 行，截断时最后一行带省略号 */
func wrapLines(p: Painter, s: String, width: Int32, size: Int32, maxLines: Int64): ArrayList<String> {
  let out = ArrayList<String>()
  if (s.isEmpty() || width <= 0) {
    return out
  }
  let runes = s.toRuneArray()
  var line = ""
  var i: Int64 = 0
  var truncated = false
  while (i < runes.size) {
    let ch = runes[i]
    let cp = UInt32(ch)
    if (cp == 13) {
      // \r 丢弃，避免 \r\n 产生空行
      i++
      continue
    }
    if (cp == 10) {
      out.add(line)
      line = ""
      i++
      if (Int64(out.size) >= maxLines) {
        truncated = i < runes.size
        break
      }
      continue
    }
    let trial = line + ch.toString()
    if (p.measure(trial, size, false) > width && !line.isEmpty()) {
      out.add(line)
      line = ch.toString()
      i++
      if (Int64(out.size) >= maxLines) {
        truncated = i < runes.size
        break
      }
    } else {
      line = trial
      i++
    }
  }
  if (!line.isEmpty() && Int64(out.size) < maxLines) {
    out.add(line)
  }
  if (truncated && !out.isEmpty()) {
    let last = out[Int64(out.size - 1)]
    out[Int64(out.size - 1)] = last + "…"
  }
  return out
}

func drawWrapped(p: Painter, s: String, x: Int32, y: Int32, w: Int32, size: Int32,
                 color: UInt32, align: Int32, maxLines: Int64, lineH: Int32): Unit {
  let lines = wrapLines(p, s, w, size, maxLines)
  var yy = y
  for (line in lines) {
    p.text(line, x, yy, w, lineH, size, color, false, align, false)
    yy += lineH
  }
}

/* ==================== 自绘文本框（含 IME） ==================== */

class Field {
  var text: String = ""
  var caret: Int64 = 0
  var scroll: Int32 = 0
  var composing: String = ""
  var stops: ArrayList<Int32> = ArrayList<Int32>()
  var caretX: Int32 = 0
  var caretY: Int32 = 0

  init(v: String) {
    this.text = v
    this.caret = Int64(v.toRuneArray().size)
  }

  func prefix(): String {
    let r = text.toRuneArray()
    var s = ""
    var i: Int64 = 0
    while (i < caret && i < r.size) {
      s += r[i].toString()
      i++
    }
    return s
  }

  func insert(s: String): Unit {
    if (s.isEmpty()) {
      return
    }
    let r = text.toRuneArray()
    let c = clampI(caret, 0, r.size)
    var out = ""
    var i: Int64 = 0
    while (i < Int64(c)) {
      out += r[i].toString()
      i++
    }
    out += s
    while (i < r.size) {
      out += r[i].toString()
      i++
    }
    text = out
    caret = Int64(c) + Int64(s.toRuneArray().size)
  }

  func backspace(): Unit {
    let r = text.toRuneArray()
    if (caret <= 0 || r.size == 0) {
      return
    }
    let c = clampI(caret, 0, r.size)
    var out = ""
    var i: Int64 = 0
    while (i < r.size) {
      if (i != Int64(c - 1)) {
        out += r[i].toString()
      }
      i++
    }
    text = out
    caret = Int64(c) - 1
  }

  func delAt(): Unit {
    let r = text.toRuneArray()
    if (caret >= r.size) {
      return
    }
    var out = ""
    var i: Int64 = 0
    while (i < r.size) {
      if (i != caret) {
        out += r[i].toString()
      }
      i++
    }
    text = out
  }

  func caretLeft(): Unit {
    if (caret > 0) {
      caret--
    }
  }

  func caretRight(): Unit {
    if (caret < Int64(text.toRuneArray().size)) {
      caret++
    }
  }

  /** 点击定位：用最后一次绘制记录的字符边界 */
  func placeCaretAt(mx: Int32, textX: Int32, scrolled: Int32): Unit {
    if (stops.isEmpty()) {
      caret = 0
      return
    }
    let rel = Int64(mx - textX + scrolled)
    var i: Int64 = 0
    while (i < Int64(stops.size)) {
      if (Int64(stops[i]) > rel) {
        break
      }
      i++
    }
    caret = if (i > 0) { i - 1 } else { 0 }
  }

  /** 光标保持在可视区内 */
  func ensureVisible(p: Painter, innerW: Int32, size: Int32): Unit {
    let cx = p.measure(prefix(), size, false)
    if (cx - scroll > innerW) {
      scroll = cx - innerW
    }
    if (cx - scroll < 0) {
      scroll = cx
    }
  }
}

const FIELD_FONT: Int32 = 13
const FIELD_H: Int32 = 30

func drawField(p: Painter, f: Field, x: Int32, y: Int32, w: Int32, hgt: Int32,
               focused: Bool, caretOn: Bool): Unit {
  p.fillRound(x, y, w, hgt, 4, C_INPUT)
  if (focused) {
    p.fillRect(x + 1, y + hgt - 2, w - 2, 2, C_ACCENT)
  } else {
    p.fillRect(x + 1, y + hgt - 1, w - 2, 1, C_OUTLINE)
  }
  let pad: Int32 = 10
  let textX = x + pad
  let innerW = w - pad * 2
  if (focused || !f.composing.isEmpty()) {
    f.ensureVisible(p, innerW, FIELD_FONT)
  } else {
    f.scroll = 0
  }
  f.stops.clear()
  var acc = ""
  f.stops.add(0)
  for (r in f.text.toRuneArray()) {
    acc += r.toString()
    f.stops.add(p.measure(acc, FIELD_FONT, false))
  }
  p.clip(textX, y + 2, innerW, hgt - 4)
  let baseY = y + (hgt - FIELD_FONT) / 2 - 3
  // 按 前段/组合串/后段 分段绘制，避免输入法组合串叠印在已有文字上
  let rs = f.text.toRuneArray()
  let cIdx = clampI(f.caret, 0, rs.size)
  var pre = ""
  var post = ""
  var ri: Int64 = 0
  while (ri < rs.size) {
    if (ri < Int64(cIdx)) {
      pre += rs[ri].toString()
    } else {
      post += rs[ri].toString()
    }
    ri++
  }
  let preW = p.measure(pre, FIELD_FONT, false)
  let compW: Int32 = if (f.composing.isEmpty()) { 0 } else { p.measure(f.composing, FIELD_FONT, false) }
  p.text(pre, textX - f.scroll, baseY, 4000, FIELD_FONT + 8, FIELD_FONT, C_TEXT, false, 0, false)
  if (!f.composing.isEmpty()) {
    p.text(f.composing, textX + preW - f.scroll, baseY, 4000, FIELD_FONT + 8, FIELD_FONT, C_ACCENT_TEXT, false, 0, false)
    p.fillRect(textX + preW - f.scroll, baseY + FIELD_FONT + 2, compW, 1, C_ACCENT)
  }
  if (!post.isEmpty()) {
    p.text(post, textX + preW + compW - f.scroll, baseY, 4000, FIELD_FONT + 8, FIELD_FONT, C_TEXT, false, 0, false)
  }
  let caretX = textX + preW - f.scroll
  f.caretX = caretX
  f.caretY = baseY
  if (focused && caretOn) {
    // 汉字笔画贴边，白色 1px 光标会与字形粘连；用主题蓝 2px 居中于字符边界以示区分
    p.fillRect(caretX - 1, y + 7, 2, hgt - 14, C_ACCENT)
  }
  p.unclip()
}

/* ==================== 按钮 ==================== */

const BTN_CARD: Int32 = 0
const BTN_PRIMARY: Int32 = 1
const BTN_GHOST: Int32 = 2
const BTN_DANGER: Int32 = 3

func drawButton(p: Painter, x: Int32, y: Int32, w: Int32, hgt: Int32, label: String,
                kind: Int32, hover: Bool, enabled: Bool): Unit {
  var fill: UInt32 = C_CARD
  var strokeOn = true
  var ink: UInt32 = C_TEXT
  var bold = false
  var size: Int32 = 12
  if (kind == BTN_PRIMARY) {
    fill = if (hover) { C_ACCENT_FILL_HOVER } else { C_ACCENT_FILL }
    strokeOn = false
    ink = 0xFFFFFFFF
    bold = true
  } else if (kind == BTN_GHOST) {
    fill = if (hover) { C_CARD_HOVER } else { 0x00000000 }
    strokeOn = false
    size = 14
  } else if (kind == BTN_DANGER) {
    fill = if (hover) { C_DANGER_HOVER } else { C_CARD }
    ink = C_DANGER
  } else {
    fill = if (hover) { C_CARD_HOVER } else { C_CARD }
  }
  if (!enabled) {
    ink = C_TEXT3
  }
  if ((fill & 0xFF000000) != 0) {
    p.fillRound(x, y, w, hgt, 4, fill)
  }
  if (strokeOn) {
    p.strokeRound(x, y, w, hgt, 4, if (enabled) { C_STROKE } else { C_BTN_OFF_STROKE }, 1)
  }
  p.text(label, x, y, w, hgt, size, ink, bold, 1, true)
}

/* ==================== 滑块 ==================== */

func drawSlider(p: Painter, x: Int32, y: Int32, w: Int32, value: Float64, hover: Bool): Unit {
  let cy = y + 9
  p.fillRound(x, cy - 2, w, 4, 2, C_TRACK)
  let fillW = Int32(Float64(w) * value)
  p.fillRound(x, cy - 2, fillW, 4, 2, C_ACCENT)
  let tx = x + Int32(Float64(w) * value) - 3
  p.fillRound(tx, y, 6, 18, 3, if (hover) { C_ACCENT_HOVER } else { C_ACCENT })
}

func sliderValue(x: Int32, w: Int32, mx: Int32): Float64 {
  if (w <= 0) {
    return 0.0
  }
  return clampF(Float64(mx - x) / Float64(w), 0.0, 1.0)
}

/* ==================== 复选框 ==================== */

func drawCheckbox(p: Painter, x: Int32, y: Int32, on: Bool, hover: Bool, label: String): Unit {
  let box: Int32 = 18
  var fill: UInt32 = if (hover) { C_HOVER_SOFT } else { C_HAIRLINE }
  var stroke: UInt32 = C_CHIP_OUTLINE
  if (on) {
    fill = C_ACCENT
    stroke = C_ACCENT
  }
  p.fillRound(x, y, box, box, 4, fill)
  p.strokeRound(x, y, box, box, 4, stroke, 1)
  if (on) {
    p.line(x + 4, y + 9, x + 8, y + 13, C_ACCENT_INK, 2)
    p.line(x + 8, y + 13, x + 14, y + 5, C_ACCENT_INK, 2)
  }
  p.text(label, x + box + 8, y, 4000, box, 12, C_TEXT, false, 0, true)
}

func checkboxWidth(p: Painter, label: String): Int32 {
  return 18 + 8 + p.measure(label, 12, false)
}

/* ==================== 矢量小图标 ==================== */

/* 操作图标统一规格：16px 设计网格、1.5px 线宽、2px 圆角线帽 */
let ICON_W: Float32 = 1.5

func drawClose(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let h = s / 2
  p.lineF(cx - h, cy - h, cx + h, cy + h, color, ICON_W)
  p.lineF(cx - h, cy + h, cx + h, cy - h, color, ICON_W)
}

func drawSliders(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let half = s / 2
  let rows: Array<Int32> = [cy - 4, cy, cy + 4]
  let knobs: Array<Int32> = [cx - 2, cx + 3, cx - 1]
  var i: Int64 = 0
  while (i < 3) {
    p.lineF(cx - half, rows[i], cx + half, rows[i], color, ICON_W)
    p.fillRound(knobs[i] - 2, rows[i] - 2, 4, 4, 4, color)
    i++
  }
}

func drawRefresh(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let r = Float64(s / 2 - 1)
  let cxf = Float64(cx)
  let cyf = Float64(cy)
  let pi = 3.141592653589793
  let a0 = -20.0 * pi / 180.0
  let sweep = 310.0 * pi / 180.0
  let steps = 22
  var px = cxf + r * cos(a0)
  var py = cyf + r * sin(a0)
  var i: Int64 = 0
  while (i < steps) {
    let a = a0 + sweep * Float64(i + 1) / Float64(steps)
    let nx = cxf + r * cos(a)
    let ny = cyf + r * sin(a)
    p.lineF(Int32(px), Int32(py), Int32(nx), Int32(ny), color, ICON_W)
    px = nx
    py = ny
    i++
  }
  // 箭头置于弧线起点，指向顺时针旋转方向
  let tang = a0 + pi / 2.0
  let wing = 4.2
  p.lineF(Int32(cxf + r * cos(a0)), Int32(cyf + r * sin(a0)),
    Int32(cxf + r * cos(a0) + wing * cos(tang + 2.45)), Int32(cyf + r * sin(a0) + wing * sin(tang + 2.45)), color, ICON_W)
  p.lineF(Int32(cxf + r * cos(a0)), Int32(cyf + r * sin(a0)),
    Int32(cxf + r * cos(a0) + wing * cos(tang - 2.45)), Int32(cyf + r * sin(a0) + wing * sin(tang - 2.45)), color, ICON_W)
}

/** 撤销：逆时针圆弧箭头，与刷新（顺时针）区分 */
func drawUndo(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let r = Float64(s / 2 - 1)
  let cxf = Float64(cx)
  let cyf = Float64(cy)
  let pi = 3.141592653589793
  let a0 = -20.0 * pi / 180.0
  let sweep = 310.0 * pi / 180.0
  let steps = 22
  var i: Int64 = 0
  var px = cxf + r * cos(a0 + sweep)
  var py = cyf + r * sin(a0 + sweep)
  while (i < steps) {
    let a = a0 + sweep * Float64(steps - i - 1) / Float64(steps)
    let nx = cxf + r * cos(a)
    let ny = cyf + r * sin(a)
    p.lineF(Int32(px), Int32(py), Int32(nx), Int32(ny), color, ICON_W)
    px = nx
    py = ny
    i++
  }
  // 箭头放在弧线末端，指向逆时针切线方向
  let a1 = a0 + sweep
  let tang = a1 - pi / 2.0
  let wing = 4.2
  p.lineF(Int32(cxf + r * cos(a1)), Int32(cyf + r * sin(a1)),
    Int32(cxf + r * cos(a1) + wing * cos(tang + 2.45)), Int32(cyf + r * sin(a1) + wing * sin(tang + 2.45)), color, ICON_W)
  p.lineF(Int32(cxf + r * cos(a1)), Int32(cyf + r * sin(a1)),
    Int32(cxf + r * cos(a1) + wing * cos(tang - 2.45)), Int32(cyf + r * sin(a1) + wing * sin(tang - 2.45)), color, ICON_W)
}

/** 书签：收藏为片段 */
func drawBookmark(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let hw = s / 2 - 2
  let top = cy - s / 2 + 1
  let bot = cy + s / 2 - 1
  p.lineF(cx - hw, top, cx + hw, top, color, ICON_W)
  p.lineF(cx - hw, top, cx - hw, bot, color, ICON_W)
  p.lineF(cx + hw, top, cx + hw, bot, color, ICON_W)
  p.lineF(cx - hw, bot, cx, bot - 4, color, ICON_W)
  p.lineF(cx + hw, bot, cx, bot - 4, color, ICON_W)
}

func drawSweep(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  let w = s / 2 - 2
  p.lineF(cx - w, cy - 2, cx - w, cy + w, color, ICON_W)
  p.lineF(cx + w, cy - 2, cx + w, cy + w, color, ICON_W)
  p.lineF(cx - w, cy + w, cx + w, cy + w, color, ICON_W)
  p.lineF(cx, cy - 7, cx, cy + 1, color, ICON_W)
  p.lineF(cx - 4, cy - 3, cx, cy + 1, color, ICON_W)
  p.lineF(cx + 4, cy - 3, cx, cy + 1, color, ICON_W)
}

func drawLock(p: Painter, cx: Int32, cy: Int32, s: Int32, locked: Bool, color: UInt32): Unit {
  p.strokeRoundF(cx - 5, cy - 1, 10, 7, 2, color, ICON_W)
  let top = if (locked) { cy - 5 } else { cy - 7 }
  let legB = if (locked) { cy - 1 } else { cy - 3 }
  p.lineF(cx - 3, legB, cx - 3, top, color, ICON_W)
  p.lineF(cx - 3, top, cx + 3, top, color, ICON_W)
  p.lineF(cx + 3, top, cx + 3, legB, color, ICON_W)
}

/** 图钉：实心圆头 + 针杆（置顶按钮） */
func drawPin(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  p.fillRound(cx - 3, cy - 7, 6, 6, 6, color)
  p.lineF(cx, cy - 1, cx, cy + 6, color, ICON_W)
}

/** 悬停说明气泡：以 cx 为中心在 top 处绘制，自动收进窗口左右边界 */
func drawTip(p: Painter, cx: Int32, top: Int32, text: String, winW: Int32): Unit {
  let pad: Int32 = 8
  let th: Int32 = 22
  let tw = p.measure(text, 11, false) + 8
  let bw = tw + pad * 2
  var bx = cx - bw / 2
  if (bx + bw > winW - 6) {
    bx = winW - 6 - bw
  }
  if (bx < 6) {
    bx = 6
  }
  p.fillRound(bx, top, bw, th, 4, C_FLYOUT)
  p.strokeRoundF(bx, top, bw, th, 4, C_FLYOUT_STROKE, 1.0)
  p.text(text, bx + pad, top, tw, th, 11, C_TEXT, false, 0, true)
}

func drawFolder(p: Painter, x: Int32, y: Int32, s: Int32, color: UInt32): Unit {
  let w = s
  let h = s * 3 / 4
  p.fillRound(x, y + 2, w, h - 2, 2, C_ACCENT_SOFT)
  p.strokeRound(x, y + 2, w, h - 2, 2, color, 1)
  p.fillRect(x, y, w / 2, 3, C_ACCENT_SOFT)
}

func drawPlus(p: Painter, cx: Int32, cy: Int32, s: Int32, color: UInt32): Unit {
  p.line(cx - s / 2, cy, cx + s / 2, cy, color, 2)
  p.line(cx, cy - s / 2, cx, cy + s / 2, color, 2)
}

func drawChevron(p: Painter, x: Int32, y: Int32, up: Bool, color: UInt32): Unit {
  if (up) {
    p.line(x - 4, y + 2, x, y - 2, color, 1)
    p.line(x, y - 2, x + 4, y + 2, color, 1)
  } else {
    p.line(x - 4, y - 2, x, y + 2, color, 1)
    p.line(x, y + 2, x + 4, y - 2, color, 1)
  }
}