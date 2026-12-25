// بيرسم أيقونة التطبيق من نفس رسم دوت. من فولدر المشروع:
//   cat Sources/DotArt.swift icon/make_icon.swift > /tmp/dot_icon.swift && swift /tmp/dot_icon.swift icon
//   iconutil -c icns icon/AppIcon.iconset -o icon/AppIcon.icns
import AppKit
import SwiftUI

let glow = Color(red: 0.31, green: 0.96, blue: 1.0)

struct Icon: View {
    var body: some View {
        ZStack {
            // مربع ماك بحواف ناعمة على مقاس 1024 (824 + هوامش)
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.19), Color(white: 0.09)], startPoint: .top, endPoint: .bottom))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.35), radius: 20, y: 12)
            // النوتش فوق
            UnevenRoundedRectangle(bottomLeadingRadius: 46, bottomTrailingRadius: 46)
                .fill(.black)
                .frame(width: 400, height: 92)
                .offset(y: -366)
            Canvas { ctx, size in
                var p = DotPose()
                p.gazeY = -0.35
                DotArt.draw(p, color: glow, in: ctx, size: size)
            }
            .frame(width: 660 * DotArt.room, height: 660 * DotArt.room)
            .offset(y: 50)
        }
        .frame(width: 1024, height: 1024)
    }
}

let dir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon")
let set = dir.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

MainActor.assumeIsolated {
    for (size, name) in [(16, "16x16"), (32, "16x16@2x"), (32, "32x32"), (64, "32x32@2x"), (128, "128x128"),
                         (256, "128x128@2x"), (256, "256x256"), (512, "256x256@2x"), (512, "512x512"),
                         (1024, "512x512@2x")] {
        let r = ImageRenderer(content: Icon())
        r.scale = CGFloat(size) / 1024
        guard let cg = r.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { exit(1) }
        try! png.write(to: set.appendingPathComponent("icon_\(name).png"))
    }
}
