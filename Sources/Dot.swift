import SwiftUI

// دوت: الشخصية الوحيدة في التطبيق.
// كل حركة بتعدّي على springs، فمفيش مود بيقطع اللي قبله. ولما دوت يستقر الرسم بيقف خالص.

/// حركة قصيرة ليها بداية ونهاية، بتتحط فوق المود
enum DotGesture {
    case blink, doubleBlink, hop, perk, stretch, settle, travel, fidget

    var duration: Double {
        switch self {
        case .blink: return 0.09
        case .doubleBlink: return 0.33
        case .hop: return 0.52
        case .perk: return 0.45
        case .stretch: return 0.95
        case .settle: return 0.5
        case .travel: return 0.34
        case .fidget: return 0.7
        }
    }

    func apply(_ t: Double, _ p: inout DotPose) {
        switch self {
        case .blink:
            p.open = 0
        case .doubleBlink:
            if t < 0.08 || t > 0.24 { p.open = 0 }
        case .hop:
            // بيتجمع، ينط، ينزل
            if t < 0.11 { p.squash += 0.2 }
            else if t < 0.3 { p.lift += 0.2; p.squash -= 0.14 }
            else if t < 0.42 { p.squash += 0.16 }
        case .perk:
            if t < 0.2 { p.squash -= 0.11; p.lift += 0.06 }
        case .stretch:
            // بيتمطّع وهو صاحي: يطوّل وعينه مقفولة، وبعدين يفتّح
            if t < 0.5 { p.squash -= 0.12; p.open = 0; p.tilt += 6; p.mouth = 0.3 }
            else if t < 0.65 { p.squash += 0.1 }
        case .settle:
            p.squash += 0.05
        case .travel:
            if t < 0.2 { p.squash -= 0.13 } else { p.squash += 0.08 }
        case .fidget:
            p.tilt += t < 0.35 ? -7 : 5
        }
    }
}

final class DotRig {
    /// واقف: مفيش تايمر ولا أي رسم
    var resting: Bool { timer == nil }
    /// الـ layer اللي بيرسمه، بيتنادى بعد كل خطوة
    var onFrame: (() -> Void)?
    private var timer: Timer?
    private(set) var pose = DotPose()
    private var velocity = SIMD16<Double>.zero
    private var gestures: [(kind: DotGesture, start: Double)] = []
    private var clock = 0.0
    private var last: Date?

    private(set) var mood: Mood = .idle
    var look = CGPoint.zero { didSet { if look != oldValue { wake() } } }
    var level = 0.0 { didSet { if level != oldValue { wake() } } }
    var dancing = false { didSet { if dancing != oldValue { wake() } } }
    /// كبير على الشاشة: ساعتها بس التنفس بيبان ويستاهل يترسم
    var large = false { didSet { if large != oldValue { wake() } } }
    var reduceMotion = false { didSet { if reduceMotion { snap() } } }

    func set(_ new: Mood) {
        guard new != mood else { return }
        let old = mood
        mood = new
        switch new {
        case .happy: play(.hop)
        case .alert, .surprised: play(old == .sleepy ? .stretch : .perk)
        case .sleepy: play(.settle)
        default: if old == .sleepy { play(.stretch) }
        }
        // مع Reduce Motion مفيش حركات، بس الوش لازم يتغيّر برضه
        wake()
    }

    func play(_ g: DotGesture) {
        guard !reduceMotion || g == .blink else { return }
        gestures.removeAll { $0.kind == g }
        gestures.append((g, clock))
        wake()
    }

    /// الرمشة بتيجي من الـ tick كل كام ثانية، وساعات بيزوّد عليها حركة صغيرة
    func blink() {
        guard mood != .sleepy, mood != .happy else { return }
        if reduceMotion { return }
        play(Int.random(in: 0..<5) == 0 ? .doubleBlink : .blink)
        if mood == .alert { play(.hop) }                       // بيفكّرك إنه مستنيك
        else if mood == .idle, large, Int.random(in: 0..<3) == 0 { play(.fidget) }
    }

    private func wake() {
        if reduceMotion { snap(); return }
        // بنعيد التايمر لو كان على السرعة الهادية
        guard timer == nil || calm else { return }
        run(calm: false)
    }

    /// التنفس لوحده بطيء، فنص الفريمات يكفيه
    private var calm = false
    private func run(calm: Bool) {
        if timer == nil { last = nil }
        timer?.invalidate()
        self.calm = calm
        let t = Timer(timeInterval: calm ? 1.0 / 24 : 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        calm = false
    }

    private var lively: Bool { dancing || mood == .talking || mood == .listening }

    private var continuous: Bool {
        !reduceMotion && (lively || large)
    }

    /// الوضع اللي رايح له دلوقتي
    private func target() -> DotPose {
        var p = DotPose()
        p.gazeX = look.x; p.gazeY = look.y
        p.tilt = look.x * 4
        switch mood {
        case .idle: break
        case .happy: p.open = 0.3; p.wide = 1.5; p.arch = 1; p.smile = 1
        case .sleepy:
            p.open = 0.02; p.wide = 1.6; p.arch = -0.5
            p.gazeX = 0; p.gazeY = 0.9; p.squash = 0.1; p.tilt = -5; p.dim = 0.38; p.smile = 0.2
        case .surprised: p.open = 1.18; p.wide = 1.35; p.squash = -0.05; p.mouth = 0.4; p.smile = 0
        case .alert: p.open = 1.15; p.wide = 1.15; p.squash = -0.05; p.smile = 0
        case .thinking: p.squint = 0.4; p.open = 0.92; p.smile = 0.1; p.tilt = look.x * 7
        case .listening: p.open = 1.08; p.wide = 1.08; p.tilt = 7; p.squash = -0.07 * level
        case .talking: p.mouth = 0.12 + level * 0.75; p.squash = -0.05 * level; p.tilt = look.x * 5
        }
        guard !reduceMotion else { return p }
        if dancing, mood == .idle || mood == .happy || mood == .thinking {
            // نطّة في كل دقة، وميلة لناحية مختلفة كل مرة
            let beat = clock * 2.1
            let up = abs(sin(beat * .pi))
            p.lift += up * 0.09
            p.squash += 0.09 - up * 0.15
            p.tilt += sin(beat * .pi) * 7
        } else if large {
            p.squash += sin(clock * (mood == .sleepy ? 1.5 : 2.2)) * (mood == .sleepy ? 0.03 : 0.014)
        }
        for g in gestures { g.kind.apply(clock - g.start, &p) }
        if !large {
            // في النوتش المقفول السقف واطي: الحركة بتصغر بدل ما راسه تتقص
            p.lift *= 0.25
            p.squash = max(-0.06, p.squash * 0.7)
        }
        return p
    }

    func snap() {
        gestures = []
        pose = target()
        velocity = .zero
        stop()
        onFrame?()
    }

    /// وضع ثابت على طول من غير حركة (لصور المراجعة)
    func reset(_ new: Mood, expanded: Bool) {
        mood = new
        large = expanded
        snap()
    }

    private func tick() {
        let now = Date()
        let dt = last.map { min(now.timeIntervalSince($0), 1.0 / 15) } ?? 1.0 / 60
        last = now
        step(dt)
        if gestures.isEmpty, !lively {
            if large {
                if !calm, settled { run(calm: true) }
            } else if settled {
                pose = target()
                velocity = .zero
                stop()
            }
        }
        onFrame?()
    }

    private var settled: Bool {
        let gap = pose.v - target().v
        for i in 0..<12 where abs(gap[i]) >= DotPose.epsilon[i] || abs(velocity[i]) >= DotPose.epsilon[i] * 8 { return false }
        return true
    }

    /// بخطوات صغيرة ثابتة عشان النتيجة واحدة مهما كان معدل الفريمات
    func step(_ dt: Double) {
        let n = max(1, Int((dt * 120).rounded(.up)))
        let h = dt / Double(n)
        for _ in 0..<n {
            clock += h
            gestures.removeAll { clock - $0.start >= $0.kind.duration }
            let t = target()
            var response = DotPose.response
            // العين بتقفل أسرع ما بتفتح، والنوم بييجي على مهله
            if t.open < pose.open { response[0] = mood == .sleepy ? 0.6 : 0.09 }
            let w = 2 * Double.pi / response
            let damping: SIMD16<Double> = 2 * DotPose.damping * w
            // semi-implicit: ثابت حتى مع الـ springs السريعة
            velocity = (velocity + w * w * h * (t.v - pose.v)) / (1 + damping * h)
            pose.v += velocity * h
        }
    }
}

/// دوت مرسوم بـ layers. الفريمات بتعدّل الـ layers بس، فـ SwiftUI مبيعيدش حساب النوتش كله مع كل فريم
struct DotLayers: NSViewRepresentable {
    let rig: DotRig
    let color: Color

    final class Surface: NSView {
        var rig: DotRig?
        var color = NSColor.white
        private let shapes = (0..<3).map { _ in CAShapeLayer() }

        override var isFlipped: Bool { true }
        /// الدوس بياخده SwiftUI
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.masksToBounds = false
            shapes.forEach { layer?.addSublayer($0) }
        }
        required init?(coder: NSCoder) { fatalError() }

        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            render()
        }

        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            shapes.forEach { $0.contentsScale = window?.backingScaleFactor ?? 2 }
        }

        func render() {
            guard let rig, bounds.width > 0 else { return }
            let parts = DotArt.parts(rig.pose, in: bounds.size)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            shapes[0].path = parts.body.cgPath
            shapes[0].fillColor = (color.blended(withFraction: max(0, min(1, rig.pose.dim)), of: .black) ?? color).cgColor
            shapes[1].path = parts.features.cgPath
            shapes[1].fillColor = NSColor(DotArt.ink).cgColor
            shapes[2].path = parts.shine.cgPath
            shapes[2].fillColor = .white
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> Surface {
        let v = Surface(frame: .zero)
        v.rig = rig
        rig.onFrame = { [weak v] in v?.render() }
        return v
    }

    func updateNSView(_ v: Surface, context: Context) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        if v.color != c { v.color = c; v.render() }
    }
}

/// دوت على الشاشة. فيه واحد بس في النوتش كله، وبيتنقل بين المقفول والمفتوح
struct DotView: View {
    @ObservedObject var m: NotchModel
    @ObservedObject var e: EyeState
    let rig: DotRig
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DotLayers(rig: rig, color: glow)
            .frame(width: size * DotArt.room, height: size * DotArt.room)
            .overlay(Color.clear.frame(width: size, height: size).contentShape(Circle()).onTapGesture { m.poke() })
        .help(tr("دوس على دوت", "Poke Dot"))
        .accessibilityLabel(tr("دوت", "Dot"))
        .onAppear { sync(); rig.snap() }
        .onChange(of: m.mood) { rig.set($0) }
        .onChange(of: e.look) { rig.look = $0 }
        .onChange(of: e.blinking) { if $0 { rig.blink() } }
        .onChange(of: m.media.isPlaying) { rig.dancing = $0 }
        .onChange(of: level) { rig.level = $0 }
        .onChange(of: reduceMotion) { rig.reduceMotion = $0 }
        .onChange(of: m.expanded) { on in rig.large = on; rig.play(.travel) }
        .onChange(of: m.pokes) { _ in rig.play(.hop) }
    }

    private var level: Double { min(max(m.voice.level, m.live.level, 0), 1) }

    private func sync() {
        rig.set(m.mood)
        rig.look = e.look
        rig.level = level
        rig.dancing = m.media.isPlaying
        rig.large = m.expanded
        rig.reduceMotion = reduceMotion
    }
}
