// make-icon.swift —— 按《App 图标绘制规则》生成 Markable 的应用图标（1024×1024 PNG）。
//
// 用法：
//   swift scripts/make-icon.swift <输出.png>            # 带右侧竖条（主图）
//   swift scripts/make-icon.swift <输出.png> --no-bar   # 无竖条（关于窗口动态闪烁的底图）
//
// 规则来源：~/PARA/8.Code/AICode/Stoic/docs/图标绘制规则.md
// 风格：渐变圆角方块（色系按 app 区分，查登记表选未占用色）+ 白色粗体字母 + 右侧半透明竖条（命令行光标）。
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
// 色系：每个 app 用不同颜色（查《App 图标登记表》避开已占用色系）。
// Markable 用「翡翠绿」：顶 #34D399 → 底 #047857（番茄红已归 Stoic 等）。
let top = NSColor(srgbRed: 0.204, green: 0.827, blue: 0.600, alpha: 1)  // #34D399
let bottom = NSColor(srgbRed: 0.016, green: 0.471, blue: 0.341, alpha: 1) // #047857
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
// 宽字母（M）在高 300 时会宽到 328px，既压到竖条又不居中。
// 规则要求：竖条固定在 x 634–670、竖条与字母无重叠、**字母+竖条组合中心 = 512**。
// 于是：字母右缘 = 634 − 4（gap）= 630；组合左缘 = 2×512 − 670 = 354
// → 字母 bbox 354–630（宽 276，中心 492），按它缩字号。
// 间距按 Stoic 的 P 规格：竖条 634 起，字母右缘 594（gap 40px）——用户反馈 4px 太挤。
let targetRight: CGFloat = 634 - 40
let targetLeft: CGFloat = 2 * 512 - 670
let targetInkWidth = targetRight - targetLeft
if ink.width > targetInkWidth {
    fontSize *= targetInkWidth / ink.width
    ink = inkBounds(fontSize)
}
let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
let title = NSAttributedString(string: letter, attributes: [.font: font, .foregroundColor: NSColor.white])
let titleLine = CTLineCreateWithAttributedString(title)

let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.50)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 10, height: -16)

NSGraphicsContext.saveGraphicsState()
shadow.set()
// 把 ink bbox 放到「组合居中」的位置：中心 x = (354+630)/2 = 492（不是 475）；y 中心 512。
// 用 CTLineDraw + textPosition（baseline 原点，y 向上）：NSAttributedString.draw(at:)
// 的 origin 不是 ink bbox 参考点，实测 y 会偏 76px（字母浮到图标上部）。
let letterCenterX = (targetLeft + targetRight) / 2
if let cg = NSGraphicsContext.current?.cgContext {
    cg.textPosition = CGPoint(x: letterCenterX - ink.midX, y: 512 - ink.midY)
    CTLineDraw(titleLine, cg)
}
NSGraphicsContext.restoreGraphicsState()

if drawBar {
    // 7) 竖条：x 634–670（宽 36）、y 250–760（高 510），圆角 18，白 α 0.50
    let barRect = NSRect(x: 634, y: 1024 - 760, width: 36, height: 510)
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
