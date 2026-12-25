import SwiftUI

// شكل دوت من غير أي اعتماد على باقي التطبيق، فأيقونة التطبيق بتترسم من نفس الكود (icon/make_icon.swift)

/// كل اللي بيوصف شكل دوت في لحظة. القيم نسبة من حجمه، ومخزّنة في متجه واحد عشان الـ springs تتحسب مرة واحدة
struct DotPose {
    var v = SIMD16<Double>(1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0.55, 0, 0, 0, 0, 0)

    var open: Double { get { v[0] } set { v[0] = newValue } }   // العين: 1 مفتوحة، 0 خط
    var wide: Double { get { v[1] } set { v[1] = newValue } }   // عرض العين
    var arch: Double { get { v[2] } set { v[2] = newValue } }   // + قوس مبسوط، − جفن نايم
    var squint: Double { get { v[3] } set { v[3] = newValue } }   // عين أضيق من التانية (بيفكر)
    var gazeX: Double { get { v[4] } set { v[4] = newValue } }
    var gazeY: Double { get { v[5] } set { v[5] = newValue } }
    var tilt: Double { get { v[6] } set { v[6] = newValue } }   // درجات، حوالين قاعدته
    var squash: Double { get { v[7] } set { v[7] = newValue } }   // + مفلطح، − ممطوط
    var lift: Double { get { v[8] } set { v[8] = newValue } }   // ارتفاعه عن الأرض
    var mouth: Double { get { v[9] } set { v[9] = newValue } }   // 0 مقفول، 1 مفتوح
    var smile: Double { get { v[10] } set { v[10] = newValue } }
    var dim: Double { get { v[11] } set { v[11] = newValue } }

    /// سرعة كل جزء بنفس الترتيب: العين أسرع من الجسم، فالحركة بتبدأ من عينه والجسم بيحصّلها
    static let response = SIMD16<Double>(0.16, 0.22, 0.2, 0.25, 0.22, 0.22, 0.42, 0.24, 0.2, 0.1, 0.25, 0.7, 1, 1, 1, 1)
    static let damping = SIMD16<Double>(0.9, 0.75, 0.85, 0.9, 0.82, 0.82, 0.55, 0.55, 0.8, 0.9, 0.85, 1, 1, 1, 1, 1)
    /// الفرق اللي العين مبتشوفهوش (الميل بالدرجات)
    static let epsilon = SIMD16<Double>(0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.1, 0.004, 0.004, 0.004, 0.004, 0.004, 1, 1, 1, 1)
}

/// الرسم: دالة في الـ pose واللون بس، فنفس دوت بالظبط في النوتش والأيقونة والصور
enum DotArt {
    static let ink = Color(red: 0.055, green: 0.05, blue: 0.075)
    /// مساحة زيادة حواليه عشان النطّة متتقصّش
    static let room: CGFloat = 1.7

    /// أجزاء دوت جاهزة للرسم، بإحداثيات المربع اللي مقاسه size (الصفر فوق شمال)
    struct Parts {
        var body = Path()
        var features = Path()   // العينين والبوق
        var shine = Path()
    }

    static func parts(_ p: DotPose, in size: CGSize) -> Parts {
        let s = Double(min(size.width, size.height)) / Double(room)
        // نقطة ارتكازه تحت: بيتفلطح ويميل على الأرض مش من وسطه
        let q = max(-0.35, min(0.35, p.squash))
        let place = CGAffineTransform(translationX: size.width / 2, y: size.height / 2 + 0.38 * s - p.lift * s)
            .rotated(by: p.tilt * .pi / 180)
            .scaledBy(x: 1 + q, y: 1 / (1 + q))

        var out = Parts()
        out.body = unitBody.applying(place.scaledBy(x: s, y: s))
        let cy = -0.44 * s + p.gazeY * 0.07 * s
        let cx = p.gazeX * 0.1 * s
        for side in [-1.0, 1.0] {
            // العين اللي في ناحية النظرة بتضيق شوية كأن الوش بيلف
            let turn = 1 - 0.16 * max(0, side * p.gazeX)
            let squint = side < 0 ? 1 - p.squint : 1
            let w = 0.115 * s * max(0.3, p.wide) * turn
            let h = max(0.032 * s, 0.25 * s * max(0, p.open) * squint)
            let x = cx + side * 0.155 * s * (1 - 0.06 * abs(p.gazeX))
            out.features.addPath(bar(width: w, height: h, arch: p.arch * 0.075 * s), transform: place.translatedBy(x: x, y: cy))
            // لمعة بتروح مع العين وهي بتقفل
            let shine = 0.042 * s * min(1, max(0, (p.open - 0.45) * 2.5)) * (1 - max(0, min(1, p.arch)))
            if shine > 0.004 * s {
                out.shine.addEllipse(in: CGRect(x: x + 0.004 * s, y: cy - h / 2 + 0.032 * s, width: shine, height: shine), transform: place)
            }
        }
        // البوق نفس فكرة العين: خط مبتسم بيتفتح لدايرة
        let open = max(0, p.mouth)
        out.features.addPath(bar(width: s * (0.15 - 0.03 * open), height: s * (0.026 + 0.17 * open),
                                 arch: -p.smile * 0.05 * s * (1 - min(1, open * 1.5))),
                             transform: place.translatedBy(x: cx * 1.1, y: cy + 0.2 * s))
        return out
    }

    static func draw(_ p: DotPose, color: Color, in ctx: GraphicsContext, size: CGSize) {
        let parts = parts(p, in: size)
        ctx.fill(parts.body, with: .color(color))
        if p.dim > 0.01 { ctx.fill(parts.body, with: .color(.black.opacity(p.dim))) }
        ctx.fill(parts.features, with: .color(ink))
        ctx.fill(parts.shine, with: .color(.white))
    }

    /// نقطة تقيلة من تحت شوية. الأصل عند قاعدتها
    private static let unitBody: Path = {
        let a = 0.41, b = 0.385, n = 2 / 2.35
        var p = Path()
        for i in 0..<120 {
            let t = Double(i) / 120 * 2 * .pi
            let cx = cos(t), sy = sin(t)
            let y = copysign(pow(abs(sy), n), sy)
            let x = copysign(pow(abs(cx), n), cx) * (1 + 0.055 * y)
            let pt = CGPoint(x: x * a, y: y * b - b)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }()

    /// شكل واحد للعين والبوق: كبسولة بتتقفل لخط وبتتقوّس، فمفيش تبديل بين رسومات
    private static func bar(width w: Double, height h: Double, arch: Double) -> Path {
        let r = min(w, h) / 2, hw = w / 2, hh = h / 2
        var pts: [CGPoint] = []
        func corner(_ x: Double, _ y: Double, _ from: Double) {
            for i in 0...8 {
                let t = from + Double(i) / 8 * .pi / 2
                pts.append(CGPoint(x: x + cos(t) * r, y: y + sin(t) * r))
            }
        }
        func edge(_ x0: Double, _ x1: Double, _ y: Double) {
            for i in 1..<8 { pts.append(CGPoint(x: x0 + (x1 - x0) * Double(i) / 8, y: y)) }
        }
        corner(hw - r, hh - r, 0)
        edge(hw - r, -hw + r, hh)
        corner(-hw + r, hh - r, .pi / 2)
        corner(-hw + r, -hh + r, .pi)
        edge(-hw + r, hw - r, -hh)
        corner(hw - r, -hh + r, 1.5 * .pi)
        var p = Path()
        p.addLines(pts.map { CGPoint(x: $0.x, y: $0.y - arch * (1 - pow($0.x / hw, 2)) + arch * 0.4) })
        p.closeSubpath()
        return p
    }
}
