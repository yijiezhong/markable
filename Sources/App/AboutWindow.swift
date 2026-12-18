import AppKit
import SwiftUI

/// 「关于」窗口（自定义）。
///
/// 为什么不用系统的 `orderFrontStandardAboutPanel`：标准面板把 credits 固定放在
/// 版本号下方，无法把版权行提到第二行，也无法单独指定颜色/字重。
/// 这里用 SwiftUI 自绘一版，按「图标 → 应用名 → 版本 → 说明 → © 钟义杰」排列。
@MainActor
final class AboutWindowController: NSObject {
    static let shared = AboutWindowController()

    private var window: NSWindow?

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(rootView: AboutView())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 320),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "关于 Markable"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.backgroundColor = .white
        window.contentViewController = hosting
        window.center()
        self.window = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// 关于窗口的动态图标（《App 图标绘制规则》第四节）：
/// 用 AppIconNoBar.png 作底图，在竖条位置叠一个白色 α 0.5 的圆角矩形，
/// TimelineView 每 0.5 秒硬切亮灭（像终端光标，不是淡入淡出）。
/// 位置/尺寸按 96×96 图标：竖条 3.4 × 47.9，offset(x: 13.1, y: −0.7)。
private struct AnimatedAppIcon: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let on = Int(context.date.timeIntervalSince1970 * 2) % 2 == 0
            ZStack {
                if let url = Bundle.main.url(forResource: "AppIconNoBar", withExtension: "png"),
                   let image = NSImage(contentsOf: url) {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                } else if let icon = NSApp.applicationIconImage {
                    // 无 bundle 直接运行时（swift run）退回静态图标
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                } else {
                    Image(systemName: "book")
                        .resizable()
                        .scaledToFit()
                        .padding(12)
                }
                RoundedRectangle(cornerRadius: 1.7)
                    .fill(Color.white.opacity(on ? 0.5 : 0))
                    .frame(width: 3.4, height: 47.9)
                    .offset(x: 17.3, y: -0.7)   // 竖条中心 x=697 → (697−512)/1024×96 = 17.34
            }
            .frame(width: 96, height: 96)
        }
        .frame(width: 96, height: 96)
    }
}

private struct AboutView: View {
    var body: some View {
        // 版式（自上而下）：图标 → Markable（24pt 加粗）→ 版本号 → 说明 → © 钟义杰（最后一行）。
        // 其余文字统一 16pt 常规；窗口固定浅色底，文字纯黑。
        VStack(spacing: 10) {
            AnimatedAppIcon()

            Text("Markable")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.black)

            Text("版本 \(AppVersion.short) (\(AppVersion.build))")
                .font(.system(size: 16))
                .foregroundColor(.black)

            Text("纯粹的Markdown阅读器")
                .font(.system(size: 16))
                .foregroundColor(.black)

            Text("© 钟义杰")
                .font(.system(size: 16))
                .foregroundColor(.black)
        }
        .padding(.horizontal, 40)
        .padding(.top, 26)
        .padding(.bottom, 26)
        .fixedSize()
        .background(Color.white)
    }
}
