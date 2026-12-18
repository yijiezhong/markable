// make-icon.swift —— 按《App 图标绘制规则》生成 Markable 的应用图标（1024×1024 PNG）。
//
// 用法：
//   swift scripts/make-icon.swift <输出.png>            # 带右侧竖条（主图）
//   swift scripts/make-icon.swift <输出.png> --no-bar   # 无竖条（关于窗口动态闪烁的底图）
//
// 规则来源：~/PARA/8.Code/AICode/Stoic/docs/图标绘制规则.md
// 风格：渐变圆角方块（配色按《图标绘制规则》v1.3：Pantone 年度色、明亮鲜艳、避让已占用色系）
//       + 白色粗体字母 + 右侧半透明竖条（命令行光标）。
// 硬避坑：颜色用 sRGB；NSGradient angle 0=左→右、270=上→下；lockFocus 在 Retina
// 下输出 2048，再用 sips 缩回 1024；改参数重新绘制，不修补位图。

import AppKit
import CoreText

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    FileHandle.standardError.write(Data("用法：swift make-icon.swift <输出.png> [--no-bar]\n".utf8))
    exit(2)
}
let outputPath = arguments[1]
let drawBar = !arguments.contains("--no-bar")

let S: CGFloat = 1024
let image = NSImage(size: NSSize(width: S, height: S))
image.lockFocus()
NSGraphicsContext.current?.imageInterpolation = .high

let rect = NSRect(x: 100, y: 100, width: 824, height: 824)
let clipPath = NSBezierPath(roundedRect: rect, xRadius: 230, yRadius: 230)

NSGraphicsContext.saveGraphicsState()
clipPath.addClip()

// 1) 基底：垂直渐变（顶亮底暗）—— sRGB 颜色，角度 270 = 从上到下
// 配色（《App 图标绘制规则》v1.3 第八节）：从 Pantone 年度色中选明亮鲜艳的
// （HSV S ≥ 55、V ≥ 70），并避开登记表「已占用的色系」。
// Markable：Pantone 2010 Turquoise #45B5AA（S 62 / V 71）；
// 底色 = 同色相压暗 V×0.55 → #45B5AA × 0.55 = #26645E。
let top = NSColor(srgbRed: 0x45 / 255, green: 0xB5 / 255, blue: 0xAA / 255, alpha: 1)    // #45B5AA
let bottom = NSColor(srgbRed: 0x26 / 255, green: 0x64 / 255, blue: 0x5E / 255, alpha: 1) // #26645E
NSGradient(starting: top, ending: bottom)?.draw(in: rect, angle: 270)

// 2) 横向暗化（右暗）：左透明 → 右黑 5%，角度 0 = 左→右
NSGradient(colors: [NSColor.black.withAlphaComponent(0), NSColor.black.withAlphaComponent(0.05)])!
    .draw(in: rect, angle: 0)

// 3) 左上高光：中心 (280, 744)、半径 340，白 α 0.26 → 0
NSGradient(colors: [NSColor.white.withAlphaComponent(0.26), NSColor.white.withAlphaComponent(0)])!
    .draw(fromCenter: NSPoint(x: 280, y: 744), radius: 0,
          toCenter: NSPoint(x: 280, y: 744), radius: 340, options: [])

// 4) 底部线性内阴影：全高，顶透明 → 底黑 18%
NSGradient(colors: [NSColor.black.withAlphaComponent(0), NSColor.black.withAlphaComponent(0.18)])!
    .draw(in: rect, angle: 270)

// 5) 内描边：3px，白 α 0.30，圆角 228.5（inset 1.5）
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
clipPath.addClip()
let inside = NSBezierPath(roundedRect: rect.insetBy(dx: 1.5, dy: 1.5), xRadius: 228.5, yRadius: 228.5)
NSColor.white.withAlphaComponent(0.30).setStroke()
inside.lineWidth = 3
inside.stroke()

// 6) 字母 M：白色 heavy，阴影 blur 24 / offset (10, −16) / 黑 α 0.50
//    规则：字形高度约 300px；白色 bbox 中心 (475, 512)（水平略偏左给竖条让位）。
//    用 CoreText 的 glyph path bounds 取墨迹 bbox（不是行高框），据此精确居中。
let letter = "M"
var fontSize: CGFloat = 430
func inkBounds(_ size: CGFloat) -> CGRect {
    let attributed = NSAttributedString(string: letter, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: .heavy),
        .foregroundColor: NSColor.white,
    ])
    let line = CTLineCreateWithAttributedString(attributed)
    return CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
}

var ink = inkBounds(fontSize)
// 字形高度目标 300px（规则：换字母时先改字号让字形高度约 300px）
if ink.height > 0 {
    fontSize *= 300 / ink.height
    ink = inkBounds(fontSize)
}
// 宽字母（M）在高 300 时宽 328px（bbox 311–639，中心 475）。
// 规则里「竖条 634–670」是给窄字母 P 的数值（P 的 bbox 356–594）；对 M 若仍放 634，
// 要么压到字母、要么把字母缩到 219 高（不符合「字形高度约 300px」）。
// 所以按规则的意图统一：字高 300、bbox 中心 475、间距 40（P 的间距）、
// **字母+竖条整体居中** → 竖条放在 字母右缘 + 40 → 679–715；
// 组合 311–715 → 中心 513 ≈ 512 ✓。竖条 y 250–760 / 宽 36 / 圆角 18 不变。
let barLeft: CGFloat = 475 + ink.width / 2 + 40
let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
let title = NSAttributedString(string: letter, attributes: [.font: font, .foregroundColor: NSColor.white])
let titleLine = CTLineCreateWithAttributedString(title)

let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.50)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 10, height: -16)

NSGraphicsContext.saveGraphicsState()
shadow.set()
// 把 ink bbox 放到规则位置：中心 x = 475、y = 512。
// 用 CTLineDraw + textPosition（baseline 原点，y 向上）：NSAttributedString.draw(at:)
// 的 origin 不是 ink bbox 参考点，实测 y 会偏 76px（字母浮到图标上部）。
let letterCenterX: CGFloat = 475
if let cg = NSGraphicsContext.current?.cgContext {
    cg.textPosition = CGPoint(x: letterCenterX - ink.midX, y: 512 - ink.midY)
    CTLineDraw(titleLine, cg)
}
NSGraphicsContext.restoreGraphicsState()

if drawBar {
    // 7) 竖条：宽 36、y 250–760（高 510），圆角 18，白 α 0.50；
    //    x = barLeft（字母右缘 + 40）→ M 为 679–715
    let barRect = NSRect(x: barLeft, y: 1024 - 760, width: 36, height: 510)
    let bar = NSBezierPath(roundedRect: barRect, xRadius: 18, yRadius: 18)
    NSColor.white.withAlphaComponent(0.50).setFill()
    bar.fill()
}

NSGraphicsContext.restoreGraphicsState()
image.unlockFocus()

guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write(Data("PNG 编码失败\n".utf8))
    exit(1)
}
let url = URL(fileURLWithPath: outputPath)
try png.write(to: url)

// Retina 下 lockFocus 输出 2048，sips 缩回 1024
let sips = Process()
sips.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
sips.arguments = ["-z", "1024", "1024", outputPath, "--out", outputPath]
sips.standardOutput = FileHandle.nullDevice
sips.standardError = FileHandle.nullDevice
try sips.run()
sips.waitUntilExit()
guard sips.terminationStatus == 0 else {
    FileHandle.standardError.write(Data("sips 缩放失败\n".utf8))
    exit(1)
}
print("written \(outputPath) (\(drawBar ? "bar" : "no-bar")) font=\(Int(fontSize)) ink=\(Int(ink.width))x\(Int(ink.height))")
