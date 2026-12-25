import SwiftUI

// MARK: - شكل النوتش

/// زي الـ Dynamic Island: كبسولة وهو مقفول، ومستطيل بحواف Apple كبيرة وهو مفتوح.
/// نص القطر بيتحرك مع الـ spring فالشكل بيتمط ويرجع زي الآيفون
struct IslandShape: Shape {
    var radius: CGFloat
    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in r: CGRect) -> Path {
        let c = min(radius, r.height / 2, r.width / 2)
        return RoundedRectangle(cornerRadius: c, style: .continuous).path(in: r)
    }
}

/// المحتوى بيظهر ويختفي بـ blur وتصغير بسيط، زي محتوى الـ Dynamic Island
struct BlurFade: ViewModifier {
    let radius: CGFloat
    let opacity: Double
    func body(content: Content) -> some View { content.blur(radius: radius).opacity(opacity) }
}

extension AnyTransition {
    static var island: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: BlurFade(radius: 10, opacity: 0), identity: BlurFade(radius: 0, opacity: 1))
                .combined(with: .scale(scale: 0.9, anchor: .top)),
            // بيخرج بـ fade لوحده وأسرع من الجزيرة، فميبقاش فيه صندوق فاضي ولا كلام مضغوط
            removal: .opacity.animation(.easeOut(duration: 0.18)))
    }
}

/// الـ spring بتاع الجزيرة: سريع وفيه نطّة خفيفة في الآخر
extension Animation {
    static let island = Animation.spring(response: 0.5, dampingFraction: 0.7)
}

// MARK: - Root

struct NotchView: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        let shape = IslandShape(radius: min(m.size.height / 2, m.expanded ? 42 : 36))
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                background
                // من غير zIndex اللي خارج بيتحط ورا الخلفية السودا وبيختفي في لحظة
                if m.expanded {
                    ExpandedContent(m: m).transition(.island).zIndex(1)
                } else {
                    CollapsedContent(m: m).transition(.island).zIndex(1)
                }
                // نسخة واحدة من دوت فوق الاتنين: بيمشي من النوتش لمكانه جوه بدل ما يختفي ويظهر
                DotView(m: m, e: m.eyes, rig: m.dot, size: m.dotSize)
                    .position(x: dotX, y: m.dotCenter.y)
                    .opacity(m.dotHidden ? 0 : 1)
                    .allowsHitTesting(!m.dotHidden)
                    .zIndex(2)
            }
            .frame(width: m.size.width, height: m.size.height)
            .clipShape(shape)
            .overlay {
                if m.skin == .neon {
                    shape.stroke(glow.opacity(0.9), lineWidth: 1.5).shadow(color: glow, radius: 6)
                }
            }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                ShelfStore.log("drop على النوتش: \(providers.count)")
                ShelfStore.load(providers) { urls in m.shelf.add(urls) }
                return true
            }
            // وميض خفيف بلون الأغنية، زي الـ Dynamic Island
            .shadow(color: m.skin == .minimal ? .clear
                        : m.media.isPlaying ? m.accent.opacity(m.expanded ? 0.18 : 0.28)
                                            : .black.opacity(m.expanded ? 0.5 : 0),
                    radius: m.media.isPlaying ? 7 : 12, y: m.media.isPlaying ? 1 : 4)
            .animation(.easeInOut(duration: 0.6), value: m.accent)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.island, value: m.expanded)
        .animation(.island, value: m.size)
        .animation(.island, value: m.dotSize)
        .animation(.easeOut(duration: 0.25), value: m.dotHidden)
        .fontDesign(.rounded)
        .environment(\.colorScheme, .dark)
    }

    /// الإنجليزي مراية العربي: الكلام بيبدأ من ناحية ودوت في الناحية التانية
    private var dotX: CGFloat {
        m.expanded && Lang.current == .en ? m.size.width - m.dotCenter.x : m.dotCenter.x
    }

    /// الزجاج بيبان بس تحت النوتش الحقيقي؛ الشريط اللي فوقه لازم يفضل أسود عشان الكاميرا متبانش
    @ViewBuilder private var background: some View {
        if m.skin == .glass {
            let solid = m.baseSize.height / (m.baseSize.height + 16)
            ZStack(alignment: .top) {
                GlassBackground(radius: min(m.size.height / 2, m.expanded ? 42 : 36))
                Color.black.opacity(0.35)
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: solid),
                                       .init(color: .black.opacity(0), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: m.baseSize.height + 16)
            }
        } else {
            Color.black
        }
    }
}

// MARK: - النوتش المقفول (Live Activities)

/// دايرة تقدم صغيرة (التايمر، مهام كلود)
struct ProgressRing: View {
    let progress: Double
    let color: Color
    var size: CGFloat = 11
    var line: CGFloat = 2

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: line)
            Circle().trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.4), value: progress)
    }
}

/// بطارية بتتملي قدامك: وانت بتوصّل الشاحن بتطلع من الصفر لحد النسبة
struct BatteryGlyph: View {
    let level: Int
    let color: Color
    let charging: Bool
    @State private var fill: Double = 0

    var body: some View {
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(color.opacity(0.6), lineWidth: 1.2)
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(color)
                    .frame(width: max(2, 22 * fill))
                    .padding(2)
                if charging {
                    Image(systemName: "bolt.fill").font(.system(size: 8, weight: .black)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(width: 26, height: 13)
            Capsule().fill(color.opacity(0.6)).frame(width: 2, height: 5)
        }
        .fixedDirection()
        .onAppear {
            fill = charging ? 0 : Double(level) / 100
            withAnimation(.easeOut(duration: 1.2)) { fill = Double(level) / 100 }
        }
    }
}

/// سطر الـ Live Activity تحت النوتش: أغنية جديدة أو مهمة كلود اللي بعدها
struct ActivityRow: View {
    @ObservedObject var m: NotchModel
    let a: Activity
    private var song: Bool { a.icon == "music.note" }

    var body: some View {
        HStack(spacing: 10) {
            if song {
                EqualizerBars(color: m.accent).frame(width: 20)
            } else if let p = a.progress {
                ProgressRing(progress: p, color: a.color, size: 20, line: 2.5)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                Text(a.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                Text(a.subtitle).font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.secondary)
            }
            .lineLimit(1)
            if song {
                Artwork(image: m.media.artwork, size: 30, radius: 7)
            } else {
                AppGlyph(icon: a.icon, color: a.color, size: 30)
            }
        }
        .langDirection()
        .padding(.horizontal, 18)
        .frame(height: 42)
    }
}

struct ClaudeBadge: View {
    @ObservedObject var m: NotchModel
    var body: some View {
        let c = m.claude
        let color = c.sessions.first?.provider == .codex ? codexBlue : claudeOrange
        HStack(spacing: 3) {
            if !c.waiting.isEmpty {
                AnimatedSymbol(name: "exclamationmark.bubble.fill", color: color, motion: .pulse)
            } else if !c.working.isEmpty {
                AnimatedSymbol(name: "sparkle", color: color, motion: .spin)
                if c.working.count > 1 {
                    Text("\(c.working.count)").foregroundStyle(color)
                } else if let p = c.working[0].progress {
                    // تقدم قايمة المهام
                    ProgressRing(progress: Double(p.done) / Double(max(p.total, 1)), color: color)
                }
            } else if c.recentlyDone {
                AnimatedSymbol(name: "checkmark.circle.fill", color: Theme.green, motion: .still)
            } else {
                // جلسة مفتوحة بس مستنية أمر منك
                AnimatedSymbol(name: "sparkle", color: claudeOrange.opacity(0.55), motion: .still)
                if c.sessions.count > 1 {
                    Text("\(c.sessions.count)").foregroundStyle(claudeOrange.opacity(0.55))
                }
            }
        }
        .font(.system(size: 12, weight: .bold))
        .frame(width: 34)
    }
}

/// جلسة Gemini Live مفتوحة: مايك = بيسمعك، موجة = بيتكلم
struct LiveBadge: View {
    @ObservedObject var l: LiveStore
    var body: some View {
        AnimatedSymbol(name: l.sharing && l.state == .listening ? "eye.fill"
                       : l.state == .speaking ? "waveform" : l.state == .listening ? "mic.fill" : "ellipsis",
                       color: l.state == .listening ? Theme.red : glow, motion: .pulse)
            .frame(width: 30)
    }
}

func clock(_ t: TimeInterval) -> String {
    let s = Int(t.rounded(.up))
    return String(format: "%d:%02d", s / 60, s % 60)
}

struct CollapsedContent: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if m.media.isPlaying {
                    Artwork(image: m.media.artwork, size: 20, radius: 5)
                        .padding(.leading, m.hasNotch ? 34 : 0)
                        .frame(width: m.wings.left, alignment: .leading)
                }
                // مكان دوت، وهو نفسه مرسوم في NotchView
                Spacer(minLength: 0)
                if m.rightWingWidth > 0 {
                    HStack(spacing: 6) {
                        if m.voice.active { VoiceBadge(v: m.voice) }
                        if m.fathy.showsBadge { FathyBadge(f: m.fathy) }
                        if m.live.active { LiveBadge(l: m.live) }
                        if m.hasAgentBadge { ClaudeBadge(m: m) }
                        if m.timerActive {
                            let c = m.timerEnd == nil ? Theme.secondary : Theme.orange
                            HStack(spacing: 4) {
                                ProgressRing(progress: 1 - m.timerLeft / max(m.timerTotal, 1), color: c)
                                Text(clock(m.timerLeft))
                                    .font(.system(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(c)
                            }
                            .fixedDirection()
                            .frame(width: 58)
                        }
                        if m.media.isPlaying { EqualizerBars(color: m.accent).frame(width: 20) }
                        if m.lowBattery {
                            AnimatedSymbol(name: "battery.25", color: Theme.red, motion: .pulse, size: 13).frame(width: 26)
                        }
                    }
                    .frame(width: m.wings.right, alignment: .trailing)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: m.baseSize.height)

            if let ask = m.claude.asks.first, !ask.questions.isEmpty {
                QuestionCard(m: m, ask: ask)
                    .id(ask.id)
                    .transition(.island)
            } else if let ask = m.claude.asks.first {
                PermissionCard(m: m, ask: ask)
                    .transition(.island)
            } else if let c = m.live.confirm {
                LiveConfirmCard(m: m, c: c)
                    .id(c.id)
                    .transition(.island)
            } else if let b = m.banner {
                VStack(spacing: 3) {
                    HStack(spacing: 6) {
                        Text(b.text).lineLimit(1)
                        if let level = b.battery {
                            BatteryGlyph(level: level, color: b.color, charging: b.icon == "bolt.fill")
                        } else {
                            Image(systemName: b.icon)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(b.color)
                    if let d = b.detail {
                        Text(d)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(height: b.detail == nil ? 30 : 54)
                .padding(.horizontal, 20)
                .transition(.island)
                .id(b.id)
            } else if let a = m.activity {
                ActivityRow(m: m, a: a)
                    .transition(.island)
                    .id(a.id)
            }
        }
        .animation(.island, value: m.banner)
        .animation(.island, value: m.activity)
        .animation(.island, value: m.claude.asks)
        .animation(.island, value: m.live.confirm)
    }
}

/// دوت عايز ينفّذ أمر ممكن يغيّر حاجة: بيستنى زرارك
struct LiveConfirmCard: View {
    @ObservedObject var m: NotchModel
    let c: LiveConfirm

    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            HStack(spacing: 10) {
                button("checkmark", Theme.green, tr("نفّذ", "Run")) { m.live.answerConfirm(true) }
                button("xmark", Theme.red, tr("لأ", "Don't")) { m.live.answerConfirm(false) }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(c.shell ? tr("دوت عايز يشغّل أمر في Terminal", "Dot wants to run a Terminal command")
                                 : tr("دوت عايز يتحكم في الماك", "Dot wants to control your Mac"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                    Text(c.summary)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .lineLimit(1)
                AppGlyph(icon: c.shell ? "terminal.fill" : "applescript.fill", color: Theme.blue)
            }
            Text(c.code)
                .font(.system(size: 11, design: .monospaced)).fontDesign(.monospaced)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                .environment(\.layoutDirection, .leftToRight)
                .help(c.code)
        }
        .langDirection()
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private func button(_ icon: String, _ bg: Color, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(bg))
                .fixedDirection()
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// أيقونة مربعة بحواف Apple، زي أيقونة التطبيق في الـ Dynamic Island
struct AppGlyph: View {
    let icon: String
    var color: Color = claudeOrange
    var size: CGFloat = 38

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(color.gradient)
            .frame(width: size, height: size)
            .overlay(Image(systemName: icon).font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(.white))
    }
}

/// كلود مستني موافقتك — زي مكالمة جاية في الـ Dynamic Island. الرد بيتكتب بس لما تدوس زرار
struct PermissionCard: View {
    @ObservedObject var m: NotchModel
    let ask: PermissionAsk

    private var icon: String {
        switch ask.tool {
        case "Bash": return "terminal.fill"
        case "Edit", "Write", "MultiEdit", "NotebookEdit": return "pencil"
        case "Read": return "doc.text.fill"
        case "WebFetch", "WebSearch": return "globe"
        default: return "wrench.and.screwdriver.fill"
        }
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            HStack(spacing: 10) {
                circle("checkmark", Theme.green, tr("وافق", "Allow")) { m.claude.answer(ask, .allow) }
                circle("xmark", Theme.red, tr("ارفض", "Deny")) { m.claude.answer(ask, .deny) }
                circle("arrow.up.forward.app", Theme.fill, tr("جاوب من التيرمنال", "Answer in the terminal")) {
                    m.claude.answer(ask, .terminal)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        if m.claude.asks.count > 1 {
                            Text("+\(m.claude.asks.count - 1)").foregroundStyle(claudeOrange)
                        }
                        Text(ask.project).foregroundStyle(Theme.secondary)
                    }
                    .font(.system(size: 11, weight: .medium))
                    Text(tr("\(ask.provider.title) عايز يستخدم \(ask.tool)",
                            "\(ask.provider.title) wants to use \(ask.tool)"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ask.provider == .codex ? codexBlue : Color.white)
                }
                .lineLimit(1)
                AppGlyph(icon: icon, color: ask.provider == .codex ? codexBlue : claudeOrange)
            }
            Text(ask.detail.isEmpty ? ask.tool : ask.detail)
                .font(.system(size: 11, design: .monospaced)).fontDesign(.monospaced)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                .environment(\.layoutDirection, .leftToRight)
        }
        .langDirection()
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private func circle(_ icon: String, _ bg: Color, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(bg))
                .fixedDirection()
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// كلود بيسألك (AskUserQuestion): سؤال في كل صفحة زي قايمة iOS، والإجابات بتتبعت مرة واحدة في الآخر
struct QuestionCard: View {
    @ObservedObject var m: NotchModel
    let ask: PermissionAsk
    @State private var page = 0
    @State private var picked: [Int: Set<Int>] = [:]

    private var q: AskQuestion { ask.questions[page] }
    private var isLast: Bool { page == ask.questions.count - 1 }
    private var answered: Bool { !(picked[page] ?? []).isEmpty }

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack(spacing: 6) {
                if ask.questions.count > 1 {
                    Text(tr("\(page + 1) من \(ask.questions.count)", "\(page + 1) of \(ask.questions.count)"))
                        .foregroundStyle(Theme.tertiary)
                }
                if m.claude.asks.count > 1 {
                    Text("+\(m.claude.asks.count - 1)").foregroundStyle(claudeOrange)
                }
                Spacer(minLength: 0)
                Text("\(q.header.isEmpty ? tr("كلود بيسألك", "Claude asks") : q.header) · \(ask.project)")
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                AppGlyph(icon: "questionmark", size: 20)
            }
            .font(.system(size: 11, weight: .medium))
            Text(q.text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            VStack(spacing: 0) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in
                    if i > 0 { Rectangle().fill(Theme.separator).frame(height: 0.5).padding(.horizontal, 12) }
                    option(i, o)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
            HStack(spacing: 8) {
                Button { m.claude.answer(ask, .terminal) } label: {
                    Text(tr("جاوب من التيرمنال", "Answer in Terminal"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.blue)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                if page > 0 {
                    capsule(tr("السابق", "Back"), primary: false) { page -= 1 }
                }
                capsule(isLast ? tr("ابعت", "Send") : tr("التالي", "Next"), primary: true) { next() }
                    .disabled(!answered)
            }
        }
        .langDirection()
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
        .onReceive(NotificationCenter.default.publisher(for: .demoQuestion)) { n in
            guard ask.sessionId.hasPrefix("demo-"), let c = n.object as? String else { return }
            if c == "send" { next() } else if let i = Int(c.dropFirst(5)), q.options.indices.contains(i) { select(i) }
        }
    }

    private func select(_ i: Int) {
        var set = picked[page] ?? []
        if q.multi {
            if set.contains(i) { set.remove(i) } else { set.insert(i) }
        } else {
            set = [i]
        }
        picked[page] = set
    }

    /// اختيار واحد: علامة صح في الآخر. أكتر من اختيار: دايرة في الأول (زي وضع التعديل في iOS)
    private func option(_ i: Int, _ o: AskQuestion.Option) -> some View {
        let on = picked[page]?.contains(i) ?? false
        return Button { select(i) } label: {
            HStack(spacing: 10) {
                if !q.multi {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.blue)
                        .opacity(on ? 1 : 0)
                }
                VStack(alignment: .trailing, spacing: 1) {
                    Text(o.label)
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                    if !o.detail.isEmpty {
                        Text(o.detail)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
                if q.multi {
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17))
                        .foregroundStyle(on ? Theme.blue : Theme.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: AskQuestion.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func next() {
        guard answered else { return }
        if !isLast { page += 1; return }
        var answers: [String: String] = [:]
        for (n, question) in ask.questions.enumerated() {
            let labels = (picked[n] ?? []).sorted().map { question.options[$0].label }
            answers[question.text] = labels.joined(separator: ", ")
        }
        m.claude.answer(ask, .answers(answers))
    }

    private func capsule(_ title: String, primary: Bool, _ action: @escaping () -> Void) -> some View {
        let on = !primary || answered
        return Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(primary ? (on ? Color.white : Theme.tertiary) : .white)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(primary && on ? Theme.blue : Theme.fill))
        }
        .buttonStyle(.plain)
    }
}

extension Notification.Name {
    /// سكريبت الـ demo بيختار في كارت السؤال
    static let demoQuestion = Notification.Name("NotchRobotDemoQuestion")
}

extension AskQuestion {
    static let rowHeight: CGFloat = 34
}

struct Artwork: View {
    let image: NSImage?
    let size: CGFloat
    let radius: CGFloat
    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(colors: [glow.opacity(0.5), .purple.opacity(0.6)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note").font(.system(size: size * 0.45, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    /// التصميم معمول يمين لشمال بإيدينا جوه LTR؛ في الإنجليزي بنعكسه
    func langDirection() -> some View {
        environment(\.layoutDirection, Lang.current == .en ? .rightToLeft : .leftToRight)
    }
    /// حاجات ترتيبها ثابت في اللغتين (أزرار التشغيل، شريط التبويبات)
    func fixedDirection() -> some View { environment(\.layoutDirection, .leftToRight) }
}

// MARK: - النوتش المفتوح

struct ExpandedContent: View {
    @ObservedObject var m: NotchModel
    /// العمود اللي دوت واقف فيه
    private static let dotColumn: CGFloat = 124

    var body: some View {
        Group {
            if let page = m.onboarding {
                OnboardingView(m: m, page: page)
                    .id(page)
                    .transition(.opacity.combined(with: .offset(y: 6)))
                    .padding(.leading, Self.dotColumn)
                    .padding(.top, m.headerHeight - 8)
            } else {
                VStack(alignment: .trailing, spacing: 0) {
                    AreaBar(m: m).frame(height: m.headerHeight)
                    VStack(alignment: .trailing, spacing: 10) {
                        PageBar(m: m)
                        page
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .id(m.tab)
                            .transition(tabTransition)
                    }
                    .padding(.leading, m.tab.dense || m.skin == .minimal ? 0 : Self.dotColumn)
                    .clipped()
                }
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.9), value: m.tab)
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: m.onboarding)
        .padding(.horizontal, 26)
        .padding(.bottom, 16)
        .langDirection()
    }

    @ViewBuilder private var page: some View {
        switch m.tab {
        case .home: HomeTab(m: m)
        case .music: MusicTab(m: m)
        case .timer: TimerTab(m: m)
        case .claude: ClaudeTab(m: m)
        case .accounts: AccountsTab(codex: m.accounts)
        case .clipboard: ClipboardTab(m: m)
        case .shelf: ShelfTab(m: m)
        case .style: StyleTab(m: m)
        case .voice: VoiceTab(m: m)
        case .sounds: SoundsTab(m: m)
        case .settings: GeneralTab(m: m)
        }
    }

    /// الصفحة بتيجي من ناحية اسمها في السطر اللي فوق. الإزاحة بتتعكس لوحدها مع اتجاه اللغة
    private var tabTransition: AnyTransition {
        let x: CGFloat = m.tabForward ? -16 : 16
        return .asymmetric(insertion: .offset(x: x).combined(with: .opacity),
                           removal: .offset(x: -x).combined(with: .opacity))
    }
}

/// الأقسام الأربعة. على شاشة فيها كاميرا بتبقى أيقونات بس عشان متدخلش وراها
struct AreaBar: View {
    @ObservedObject var m: NotchModel
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            Spacer(minLength: 0)
            ForEach(Area.allCases.reversed(), id: \.self) { a in
                let on = m.tab.area == a
                Button { m.open(a) } label: {
                    HStack(spacing: 5) {
                        if !m.hasNotch { Text(a.title).font(.system(size: 11, weight: .semibold)) }
                        Image(systemName: a.icon).font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(on ? Color.white : Theme.secondary)
                    .padding(.horizontal, m.hasNotch ? 0 : 11)
                    .frame(width: m.hasNotch ? 34 : nil, height: 26)
                    .background {
                        if on { Capsule().fill(Theme.fill).matchedGeometryEffect(id: "area", in: ns) }
                    }
                    .overlay(alignment: .topTrailing) {
                        if let c = alert(a) { Circle().fill(c).frame(width: 6, height: 6).offset(x: -4, y: 3) }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(a.title)
                .accessibilityLabel(a.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.8), value: m.tab.area)
    }

    private func alert(_ a: Area) -> Color? {
        if a == .assistants, !m.claude.waiting.isEmpty { return Theme.yellow }
        if a == .settings, m.updates.latest != nil { return Theme.blue }
        return nil
    }
}

/// صفحات القسم بأساميها. النقطة اللي تحت المختار بتتنقل معاك
struct PageBar: View {
    @ObservedObject var m: NotchModel
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 18) {
            ForEach(m.tab.area.tabs.reversed(), id: \.self) { t in
                let on = m.tab == t
                Button { m.tab = t } label: {
                    Text(t.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(on ? Color.white : Theme.secondary)
                        .frame(height: 16)
                        .padding(.bottom, 6)
                        .overlay(alignment: .bottom) {
                            if on { Circle().fill(glow).frame(width: 4, height: 4).matchedGeometryEffect(id: "page", in: ns) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 4)
        .animation(.spring(response: 0.32, dampingFraction: 0.75), value: m.tab)
    }
}

/// صفحة لسه مفيهاش حاجة: إيه اللي ناقص، وتعمل إيه عشان تملاها
struct EmptyPage: View {
    let title: String
    let hint: String
    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
            Text(hint).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 14)
    }
}

struct HomeTab: View {
    @ObservedObject var m: NotchModel

    private var greeting: String {
        switch Calendar.current.component(.hour, from: m.now) {
        case 5..<12: return tr("صباح الخير", "Good morning")
        case 12..<17: return tr("يومك سعيد", "Good afternoon")
        case 17..<22: return tr("مساء الخير", "Good evening")
        default: return tr("لسه صاحي؟", "Still up?")
        }
    }

    private static let fmts: [Lang: (time: DateFormatter, date: DateFormatter)] = [
        .ar: (make("h:mm a", "ar_EG"), make("EEEE، d MMMM", "ar_EG")),
        .en: (make("h:mm a", "en_US"), make("EEEE, MMMM d", "en_US")),
    ]
    private static var timeFmt: DateFormatter { fmts[Lang.current]!.time }
    private static var dateFmt: DateFormatter { fmts[Lang.current]!.date }
    private static func make(_ f: String, _ locale: String) -> DateFormatter {
        let d = DateFormatter()
        d.locale = Locale(identifier: locale)
        d.dateFormat = f
        return d
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(m.speech ?? greeting)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(m.speech == nil ? Theme.secondary : glow)
                .id(m.speech)
                .transition(.opacity)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.dateFmt.string(from: m.now)).foregroundStyle(Theme.secondary)
                    if let b = m.battery {
                        HStack(spacing: 4) {
                            Image(systemName: m.charging ? "battery.100.bolt"
                                  : b > 75 ? "battery.100" : b > 50 ? "battery.75"
                                  : b > 25 ? "battery.50" : "battery.25")
                            Text("\(b)%").monospacedDigit()
                        }
                        .foregroundStyle(b <= 20 && !m.charging ? Theme.red : m.charging ? Theme.green : Theme.secondary)
                    }
                }
                .font(.system(size: 11, weight: .medium))
                Spacer(minLength: 0)
                Text(Self.timeFmt.string(from: m.now))
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if let i = m.media.info {
                    glance(i.playing ? "play.fill" : "pause.fill", m.media.accent ?? glow, i.title) { m.tab = .music }
                }
                if let s = m.claude.sessions.first {
                    glance("sparkle", s.provider == .codex ? codexBlue : claudeOrange,
                           m.claude.sessions.count > 1 ? tr("\(m.claude.sessions.count) جلسات", "\(m.claude.sessions.count) sessions") : s.project,
                           progress: s.progress.map { Double($0.done) / Double(max($0.total, 1)) }) { m.tab = .claude }
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: m.speech)
    }

    /// اللي شغال دلوقتي، ودوسة توديك لصفحته
    private func glance(_ icon: String, _ color: Color, _ title: String, progress: Double? = nil,
                        _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let progress { ProgressRing(progress: progress, color: color, size: 14, line: 2.5) }
                Spacer(minLength: 0)
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                Image(systemName: icon).font(.system(size: 11, weight: .bold)).foregroundStyle(color)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MusicTab: View {
    @ObservedObject var m: NotchModel
    /// مكان الصباع على الشريط (من 0 لـ 1) وانت بتسحب
    @State private var scrub: Double?

    var body: some View {
        if let i = m.media.info {
            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 12) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(i.title).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                        Text(i.artist).font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.secondary)
                        if let app = m.media.appName {
                            HStack(spacing: 4) {
                                Text(app)
                                if let icon = m.media.appIcon {
                                    Image(nsImage: icon).resizable().frame(width: 12, height: 12)
                                }
                            }
                            .font(.system(size: 10)).foregroundStyle(Theme.tertiary)
                        }
                    }
                    .lineLimit(1)
                    Artwork(image: m.media.artwork, size: 56, radius: 10)
                }
                if i.duration > 0 {
                    // وانت بتسحب بنعرض مكان صباعك، ولما تسيب بنبعت التقديم
                    let pos = scrub.map { $0 * i.duration } ?? i.position(at: m.now)
                    let en = Lang.current == .en
                    HStack(spacing: 6) {
                        Text(clock(en ? pos : i.duration))
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.15))
                                Capsule().fill(scrub == nil ? m.accent : .white)
                                    .frame(width: g.size.width * min(1, pos / i.duration))
                            }
                            .frame(height: scrub == nil ? 4 : 8)
                            .frame(maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 0)
                                .onChanged { v in scrub = min(max(0, v.location.x / g.size.width), 1) }
                                .onEnded { v in
                                    m.media.seek(to: min(max(0, v.location.x / g.size.width), 1) * i.duration)
                                    scrub = nil
                                })
                            .animation(.spring(response: 0.25, dampingFraction: 0.85), value: scrub == nil)
                        }
                        .frame(height: 14)
                        Text(clock(en ? i.duration : pos))
                    }
                    .fixedDirection()
                    .font(.system(size: 9, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 22) {
                    control("backward.fill") { m.media.send(.previous) }
                    control(i.playing ? "pause.fill" : "play.fill", size: 18) { m.media.send(.toggle) }
                    control("forward.fill") { m.media.send(.next) }
                }
                .fixedDirection()
                .frame(maxWidth: .infinity)
            }
        } else {
            EmptyPage(title: tr("مفيش حاجة شغالة", "Nothing playing"),
                      hint: tr("شغّل أغنية من Spotify أو Music أو YouTube وهتظهر هنا", "Play something on Spotify, Music, or YouTube and it shows up here"))
        }
    }

    private func control(_ icon: String, size: CGFloat = 14, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size, weight: .bold)).foregroundStyle(.white)
                .frame(width: 30, height: 26)
        }
        .buttonStyle(.plain)
    }
}

struct ClaudeTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if m.claude.usage5h != nil || m.claude.usageWeek != nil { UsageRow(m: m) }
            sessions
        }
    }

    @ViewBuilder private var sessions: some View {
        if m.claude.sessions.isEmpty {
            EmptyPage(title: tr("مفيش جلسات مفتوحة", "No open sessions"), hint: sessionsHint)
        } else {
            VStack(spacing: 6) {
                ForEach(m.claude.sessions.prefix(4)) { s in
                    SessionRow(s: s, now: m.now)
                        .contentShape(Rectangle())
                        .onTapGesture { m.claude.focus(s) }
                        .contextMenu { Button(tr("شيلها من القايمة", "Remove from list")) { m.claude.remove(s) } }
                }
            }
        }
    }

    private var sessionsHint: String {
        let claudeInstalled = m.claude.hooksInstalled
        let codexInstalled = m.claude.codexHooksInstalled
        let claude = claudeInstalled && m.claude.claudeEnabled
        let codex = codexInstalled && m.claude.codexEnabled
        if !claude && !codex && (claudeInstalled || codexInstalled) {
            return tr("فعّل Claude أو Codex من الإعدادات عشان تظهر الجلسات", "Enable Claude or Codex in Settings to show sessions")
        }
        if claude && codex {
            return tr("افتح claude أو codex في التيرمنال وهيظهر هنا", "Run claude or codex in a terminal and it shows up here")
        }
        if codex {
            return tr("افتح codex في التيرمنال. ثبّت Claude من ./install-hooks.sh", "Run codex in a terminal. Set up Claude with ./install-hooks.sh")
        }
        if claude {
            return tr("افتح claude في التيرمنال. ثبّت Codex من ./install-codex-hooks.sh", "Run claude in a terminal. Set up Codex with ./install-codex-hooks.sh")
        }
        return tr("ثبّت الربط من ./install-hooks.sh و ./install-codex-hooks.sh", "Set up with ./install-hooks.sh and ./install-codex-hooks.sh")
    }
}

/// استهلاك الحساب كله (مش الجلسة): نافذة الـ 5 ساعات والأسبوع — لمشتركين Pro و Max
struct UsageRow: View {
    @ObservedObject var m: NotchModel

    private static let fmts: [Lang: (time: DateFormatter, day: DateFormatter)] = [
        .ar: (make("h:mm", "ar_EG"), make("EEEE", "ar_EG")),
        .en: (make("h:mm a", "en_US"), make("EEE", "en_US")),
    ]
    private static func make(_ f: String, _ locale: String) -> DateFormatter {
        let d = DateFormatter()
        d.locale = Locale(identifier: locale)
        d.dateFormat = f
        return d
    }

    var body: some View {
        let c = m.claude
        let f = Self.fmts[Lang.current]!
        // الأرقام بتتحدّث بس وفيه جلسة شغالة، فلو قديمة بنبهتها
        let stale = c.usageUpdated.map { m.now.timeIntervalSince($0) > 30 * 60 } ?? true
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            if let w = c.usageWeek { meter(tr("الأسبوع", "Week"), w, f.day) }
            if let w = c.usage5h { meter(tr("5 ساعات", "5h"), w, f.time) }
        }
        .opacity(stale ? 0.5 : 1)
        .help(tr("استهلاك حسابك من الـ status line بتاع كلود كود", "Your account usage, from Claude Code's status line"))
    }

    private func meter(_ title: String, _ w: UsageWindow, _ fmt: DateFormatter) -> some View {
        let color: Color = w.percent < 70 ? Theme.green : w.percent < 90 ? Theme.orange : Theme.red
        return HStack(spacing: 5) {
            Text("↻ " + fmt.string(from: w.resetsAt)).foregroundStyle(Theme.tertiary)
            Text("\(Int(w.percent.rounded()))%").foregroundStyle(color).monospacedDigit()
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.12))
                    Capsule().fill(color).frame(width: g.size.width * min(1, w.percent / 100))
                }
            }
            .frame(width: 28, height: 4)
            .fixedDirection()
            Text(title).foregroundStyle(Theme.secondary)
        }
        .font(.system(size: 10, weight: .semibold))
        .lineLimit(1)
    }
}

struct SessionRow: View {
    let s: ClaudeSession
    let now: Date

    private var chip: (String, Color) {
        switch s.state {
        case .working: return (tr("شغال", "Working"), claudeOrange)
        case .waiting: return (tr("مستنيك", "Waiting"), Theme.yellow)
        case .done: return (tr("خلص", "Done"), Theme.green)
        case .idle: return (tr("جاهز", "Ready"), .gray)
        case .failed: return ("error", Theme.red)
        }
    }

    private var ago: String {
        let d = Int(now.timeIntervalSince(s.updated))
        if d < 60 { return tr("دلوقتي", "now") }
        if d < 3600 { return tr("\(d / 60)د", "\(d / 60)m") }
        return tr("\(d / 3600)س", "\(d / 3600)h")
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(ago).font(.system(size: 9)).foregroundStyle(Theme.tertiary)
                .frame(width: 34, alignment: .leading)
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 5) {
                    Text(s.project).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    if s.provider == .codex {
                        Text("Codex").font(.system(size: 9, weight: .semibold)).foregroundStyle(codexBlue)
                    }
                }
                if let p = s.progress {
                    Text("\(p.done)/\(p.total) · \(s.activeTask ?? s.detail)")
                        .font(.system(size: 10)).foregroundStyle(Theme.secondary)
                } else {
                    Text(s.detail).font(.system(size: 10)).foregroundStyle(Theme.secondary)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .trailing)
            Text(chip.0)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(chip.1)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(chip.1.opacity(0.18)))
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
        .overlay(alignment: .bottom) {
            // شريط تقدم المهام في أسفل الكارت
            if let p = s.progress {
                GeometryReader { g in
                    Capsule().fill(claudeOrange)
                        .frame(width: g.size.width * CGFloat(p.done) / CGFloat(max(p.total, 1)))
                }
                .frame(height: 2)
                .fixedDirection()
                .padding(.horizontal, 12)
                .padding(.bottom, 1)
            }
        }
        .help(tr("اضغط عشان تروح للتيرمنال", "Click to jump to the terminal"))
    }
}

struct ClipboardTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        let c = m.clipboard
        if c.visible.isEmpty {
            EmptyPage(title: tr("لسه منسختش حاجة", "Nothing copied yet"),
                      hint: tr("آخر 20 حاجة تنسخها هتلاقيها هنا، وتقدر تثبّت اللي بتستخدمه كتير", "Your last 20 copies show up here. Pin the ones you use a lot"))
        } else {
            VStack(alignment: .trailing, spacing: 4) {
                ForEach(c.visible) { item in row(item, c) }
            }
        }
    }

    private func row(_ item: ClipItem, _ c: ClipboardStore) -> some View {
        let pinned = c.isPinned(item)
        let copied = c.lastCopied == item.id
        return HStack(spacing: 8) {
            Group {
                if copied {
                    Text(tr("اتنسخ ✓", "Copied ✓")).foregroundStyle(Theme.green)
                } else if pinned {
                    Image(systemName: "pin.fill").foregroundStyle(Theme.orange)
                } else {
                    Text(ago(item.date)).foregroundStyle(.white.opacity(0.35))
                }
            }
            .font(.system(size: 9, weight: .medium))
            .frame(width: 46, alignment: .leading)
            if let a = action(item.kind) {
                Button { c.act(item) } label: {
                    Text(a)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.blue)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.blue.opacity(0.15)))
                }
                .buttonStyle(.plain)
            }
            Text(item.preview)
                .font(.system(size: 11, design: .monospaced)).fontDesign(.monospaced)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
            kindMark(item.kind)
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
        .contentShape(Rectangle())
        .onTapGesture { c.copy(item) }
        .contextMenu {
            Button(tr("انسخ", "Copy")) { c.copy(item) }
            Button(pinned ? tr("شيل التثبيت", "Unpin") : tr("ثبّت", "Pin")) { c.togglePin(item) }
                .disabled(!pinned && c.pinned.count >= ClipboardStore.maxPins)
            Button(tr("امسح", "Delete")) { c.remove(item) }
            Divider()
            Button(tr("امسح الكل (المثبّت بيفضل)", "Clear all (keeps pinned)")) { c.clear() }
        }
        .help(String(item.text.prefix(500)))
    }

    /// زرار صغير على حسب النوع
    private func action(_ k: ClipKind) -> String? {
        switch k {
        case .text: return nil
        case .link: return tr("افتح", "Open")
        case .email: return tr("ابعت", "Mail")
        case .color: return "rgb()"
        case .json: return tr("رتّب", "Format")
        case .path: return "Finder"
        }
    }

    @ViewBuilder private func kindMark(_ k: ClipKind) -> some View {
        switch k {
        case .text: EmptyView()
        case let .color(col, _):
            Circle().fill(col).overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 1)).frame(width: 12, height: 12)
        default:
            Image(systemName: k.icon).font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.secondary)
        }
    }

    private func ago(_ d: Date) -> String {
        let s = Int(m.now.timeIntervalSince(d))
        if s < 60 { return tr("دلوقتي", "now") }
        if s < 3600 { return tr("\(s / 60)د", "\(s / 60)m") }
        return tr("\(s / 3600)س", "\(s / 3600)h")
    }
}

struct ShelfTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        let shelf = m.shelf
        if m.dragging {
            HStack(spacing: 10) {
                DropZone(icon: "dot.radiowaves.left.and.right", title: tr("ابعته AirDrop", "AirDrop it")) { urls in
                    ShelfStore.airDrop(urls)
                }
                DropZone(icon: "tray.and.arrow.down.fill", title: tr("حطه على الرف", "Put it on the shelf")) { urls in
                    shelf.add(urls)
                }
            }
            .padding(.top, 4)
        } else if shelf.items.isEmpty {
            VStack(alignment: .trailing, spacing: 6) {
                EmptyPage(title: tr("الرف فاضي", "Shelf is empty"),
                          hint: tr("اسحب أي ملف على النوتش وسيبه هنا، أو ابعته AirDrop على طول", "Drag any file onto the notch to keep it here, or AirDrop it right away"))
                ScreenshotButton(m: m).padding(.top, 4)
            }
        } else {
            VStack(alignment: .trailing, spacing: 6) {
                HStack(spacing: 12) {
                    Button { shelf.clear() } label: { Text(tr("مسح", "Clear")) }
                        .foregroundStyle(Theme.tertiary)
                    Button { ShelfStore.airDrop(shelf.items) } label: {
                        Label(tr("AirDrop الكل", "AirDrop all"), systemImage: "dot.radiowaves.left.and.right")
                    }
                    .foregroundStyle(Theme.blue)
                    ScreenshotButton(m: m).fixedSize()
                    Spacer(minLength: 0)
                    Text(tr("\(shelf.items.count) ملف", "\(shelf.items.count) files")).foregroundStyle(Theme.tertiary)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                HStack(spacing: 8) {
                    if shelf.items.count > 4 {
                        Text("+\(shelf.items.count - 4)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.secondary)
                            .help(tr("الباقي في Finder: كليك يمين ← وريهولي", "The rest: right-click → Show in Finder"))
                    }
                    ForEach(shelf.items.prefix(4).reversed(), id: \.self) { u in ShelfItem(url: u, shelf: shelf) }
                }
                Text(tr("اسحب الملف من هنا لأي مكان، أو كليك يمين للاختيارات", "Drag a file out from here, or right-click for options"))
                    .font(.system(size: 9)).foregroundStyle(Theme.tertiary)
            }
        }
    }
}

/// سكرين شوت لحتة من الشاشة وتتحط على الرف
struct ScreenshotButton: View {
    @ObservedObject var m: NotchModel
    var body: some View {
        Button { m.screenshot() } label: {
            HStack(spacing: 5) {
                KeyCaps(keys: Hotkeys.screenshotKeys)
                Label(tr("سكرين شوت", "Screenshot"), systemImage: "camera.viewfinder")
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.blue)
        }
        .buttonStyle(.plain)
        .help(tr("حدد حتة من الشاشة (Space = شباك كامل)، وهتتحط هنا وتتنسخ", "Select part of the screen (Space = whole window); it lands here and on the clipboard"))
    }
}

/// اختصار كيبورد مرسوم أزرار صغيرة
struct KeyCaps: View {
    let keys: [String]
    var body: some View {
        HStack(spacing: 2) {
            ForEach(keys, id: \.self) { k in
                Text(k)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(minWidth: 14, minHeight: 14)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.fill))
            }
        }
        .fixedDirection()
    }
}

struct ShelfItem: View {
    let url: URL
    let shelf: ShelfStore

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: ShelfStore.icon(url)).resizable().frame(width: 40, height: 40)
            Text(url.lastPathComponent)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1).truncationMode(.middle)
        }
        .frame(width: 64, height: 70)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
        .contentShape(Rectangle())
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
        .contextMenu {
            Button(tr("افتح", "Open")) { NSWorkspace.shared.open(url) }
            Button(tr("وريهولي في Finder", "Show in Finder")) { ShelfStore.reveal([url]) }
            Button(tr("ابعته AirDrop", "AirDrop it")) { ShelfStore.airDrop([url]) }
            Divider()
            Button(tr("شيله من الرف", "Remove from shelf")) { shelf.remove(url) }
        }
        .help(url.path)
    }
}

/// مكان تسيب فيه الملف وهو بيتسحب
struct DropZone: View {
    let icon: String
    let title: String
    let action: ([URL]) -> Void
    @State private var over = false

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold))
            Text(title).font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(over ? Color.white : Theme.blue)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(over ? Theme.blue : Theme.blue.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.blue.opacity(over ? 0 : 0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .scaleEffect(over ? 1.03 : 1)
        .animation(.spring(response: 0.25), value: over)
        .onDrop(of: [.fileURL], isTargeted: $over) { providers in
            ShelfStore.log("drop على \(title): \(providers.count)")
            ShelfStore.load(providers) { urls in if !urls.isEmpty { action(urls) } }
            return true
        }
    }
}

struct TimerTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack(spacing: 14) {
                HStack(spacing: 8) {
                    Button { m.resetTimer() } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Theme.fill))
                    }
                    Button {
                        m.timerEnd == nil ? m.startTimer() : m.pauseTimer()
                    } label: {
                        Image(systemName: m.timerEnd == nil ? "play.fill" : "pause.fill")
                            .frame(width: 36, height: 36)
                            .background(Circle().fill((m.timerEnd == nil ? Theme.green : Theme.orange).opacity(0.25)))
                            .foregroundStyle(m.timerEnd == nil ? Theme.green : Theme.orange)
                    }
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .buttonStyle(.plain)
                .fixedDirection()

                Text(clock(m.timerLeft))
                    .font(.system(size: 44, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(m.timerEnd == nil ? Theme.secondary : .white)
            }
            HStack(spacing: 6) {
                ForEach([50.0, 25, 15, 5], id: \.self) { min in
                    Button { m.startTimer(minutes: min) } label: {
                        Text(tr("\(Int(min)) د", "\(Int(min)) min"))
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill(m.timerTotal == min * 60 ? Theme.selected : Theme.fill))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(tr("ركّز وأنا هنبهك لما يخلص", "Focus, and I'll tell you when it's done")).font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
        }
    }
}

// MARK: - الشكل

/// كبسولة اختيارات زي الـ segmented control
struct Chips<T: Hashable>: View {
    let items: [T]
    let selected: T
    let title: (T) -> String
    let pick: (T) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.reversed(), id: \.self) { i in
                Button { pick(i) } label: {
                    Text(title(i))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(i == selected ? Color.white : Theme.secondary)
                        .padding(.horizontal, 11).padding(.vertical, 4)
                        .background(Capsule().fill(i == selected ? Theme.selected : .clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.fill))
        .langDirection()
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selected)
    }
}

/// لون دوت وشكل النوتش (في صفحة الشكل وفي الترحيب). دوت نفسه جنبهم هو المعاينة
struct StylePickers: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            line(tr("لون دوت", "Dot's color")) {
                HStack(spacing: 6) {
                    ForEach(Accent.allCases.reversed(), id: \.self) { a in
                        let on = m.accentChoice == a
                        Button {
                            m.accentChoice = a
                            m.flash(.happy, for: 1)
                        } label: {
                            Circle().fill(a.color)
                                .frame(width: on ? 16 : 20, height: on ? 16 : 20)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().strokeBorder(a.color, lineWidth: on ? 2 : 0))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(a.title)
                        .accessibilityLabel(a.title)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: m.accentChoice)
            }
            line(tr("النوتش", "Notch")) {
                Chips(items: Skin.allCases, selected: m.skin, title: \.title) { m.skin = $0 }
            }
        }
    }

    private func line<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 6) {
            content().langDirection()
            Spacer(minLength: 0)
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
        }
    }
}

struct StyleTab: View {
    @ObservedObject var m: NotchModel
    var body: some View { StylePickers(m: m).padding(.top, 14) }
}

// MARK: - الترحيب

/// أول مرة تفتح التطبيق: أربع صفحات بتعرّفك على دوت وتختار لونه وتجهّز الحاجات اللي محتاجة إذن
struct OnboardingView: View {
    @ObservedObject var m: NotchModel
    let page: Int
    static let pages = 4

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Group {
                switch page {
                case 0: welcome
                case 1: features
                case 2: style
                default: setup
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            nav
        }
    }

    private func title(_ t: String, _ sub: String) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text(t).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
            Text(sub).font(.system(size: 11)).foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var welcome: some View {
        VStack(alignment: .trailing, spacing: 10) {
            title(tr("أهلاً، أنا دوت", "Hi, I'm Dot"),
                  tr("بعيش في النوتش بتاعتك. قرّب الماوس فوق وهتفتح، وابعد وهتقفل.",
                     "I live in your notch. Move the mouse up there to open me, move away to close."))
            hint("hand.draw.fill", tr("اسحب بصباعين يمين وشمال عشان تقلّب الصفحات", "Swipe with two fingers to switch pages"))
            hint("tray.and.arrow.down.fill", tr("اسحب أي ملف على النوتش وهيتحط على الرف", "Drag any file onto the notch to shelve it"))
        }
    }

    private var features: some View {
        VStack(alignment: .trailing, spacing: 8) {
            title(tr("بعمل إيه؟", "What I do"), tr("كل حاجة في مكان واحد فوق", "Everything in one place, up top"))
            Grid(horizontalSpacing: 14, verticalSpacing: 7) {
                GridRow {
                    feature("music.note", glow, tr("المزيكا", "Music"))
                    feature("sparkle", claudeOrange, tr("كلود وCodex", "Claude + Codex"))
                }
                GridRow {
                    feature("tray.fill", Theme.blue, tr("الرف و AirDrop", "Shelf & AirDrop"))
                    feature("doc.on.clipboard", Theme.green, tr("كليب بورد ذكي", "Smart clipboard"))
                }
                GridRow {
                    feature("battery.75", Theme.green, tr("البطارية", "Battery"))
                    feature("timer", Theme.orange, tr("بومودورو", "Pomodoro"))
                }
            }
        }
    }

    private var style: some View {
        VStack(alignment: .trailing, spacing: 10) {
            title(tr("اختار لوني", "Pick my color"), tr("تقدر تغيّره بعدين من الإعدادات، صفحة الشكل", "You can change it later in Settings, on the Look page"))
            StylePickers(m: m)
        }
    }

    private var setup: some View {
        VStack(alignment: .trailing, spacing: 8) {
            title(tr("آخر حاجة", "One last thing"), tr("دي الحاجات اللي ممكن تحتاج إذن", "These might need your permission"))
            hint("camera.viewfinder", tr("سكرين شوت على الرف. أول مرة الماك هيطلب إذن Screen Recording",
                                         "Screenshot to the shelf. macOS asks for Screen Recording the first time"),
                 keys: Hotkeys.screenshotKeys)
            hint(m.claude.hooksInstalled && m.claude.codexHooksInstalled ? "checkmark.circle.fill" : "sparkle",
                 setupText,
                 color: m.claude.hooksInstalled && m.claude.codexHooksInstalled ? Theme.green : claudeOrange)
            HStack(spacing: 7) {
                Spacer(minLength: 0)
                Capsule()
                    .fill(m.launchAtLogin ? Theme.green : Theme.track)
                    .frame(width: 30, height: 18)
                    .overlay(alignment: m.launchAtLogin ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 14, height: 14).padding(2)
                    }
                    .fixedDirection()
                    .onTapGesture { withAnimation(.spring(response: 0.25)) { m.launchAtLogin.toggle() } }
                Text(tr("افتح معاك لما الماك يشتغل", "Open me at login")).font(.system(size: 11)).foregroundStyle(.white)
                Image(systemName: "power").font(.system(size: 11, weight: .semibold)).foregroundStyle(glow).frame(width: 16)
            }
        }
    }

    private var setupText: String {
        let claude = m.claude.hooksInstalled
        let codex = m.claude.codexHooksInstalled
        if claude && codex {
            return tr("كلود وCodex متوصلين. لو Codex سألك، وثّق الـ hooks من أمر ‎/hooks", "Claude and Codex are connected. If Codex asks, trust its hooks with /hooks")
        }
        if claude {
            return tr("Claude متوصل. لـ Codex شغّل ./install-codex-hooks.sh ثم /hooks", "Claude is connected. For Codex, run ./install-codex-hooks.sh, then /hooks")
        }
        if codex {
            return tr("Codex hooks متسطبة. فعّلها من /hooks؛ ولـ Claude شغّل ./install-hooks.sh", "Codex hooks are installed. Trust them with /hooks; for Claude, run ./install-hooks.sh")
        }
        return tr("اختياري: شغّل ./install-hooks.sh أو ./install-codex-hooks.sh؛ وثّق Codex من /hooks",
                  "Optional: run ./install-hooks.sh or ./install-codex-hooks.sh; trust Codex with /hooks")
    }

    private func hint(_ icon: String, _ text: String, color: Color = glow, keys: [String]? = nil) -> some View {
        HStack(alignment: .top, spacing: 7) {
            VStack(alignment: .trailing, spacing: 4) {
                Text(text).font(.system(size: 11)).foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                if let keys { KeyCaps(keys: keys) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(color).frame(width: 16)
        }
    }

    private func feature(_ icon: String, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 7) {
            Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
            AppGlyph(icon: icon, color: color, size: 22)
        }
    }

    private var nav: some View {
        let last = page == Self.pages - 1
        return HStack(spacing: 8) {
            if !last {
                Button { m.finishOnboarding() } label: {
                    Text(tr("تخطّي", "Skip")).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.tertiary)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                ForEach(0..<Self.pages, id: \.self) { i in
                    Capsule().fill(i == page ? Color.white : Theme.tertiary)
                        .frame(width: i == page ? 14 : 5, height: 5)
                }
            }
            .fixedDirection()
            .animation(.spring(response: 0.3), value: page)
            Spacer(minLength: 0)
            if page > 0 {
                pill(tr("السابق", "Back"), primary: false) { m.onboarding = page - 1 }
            }
            pill(last ? tr("يلا بينا", "Let's go") : tr("التالي", "Next"), primary: true) {
                if last { m.finishOnboarding() } else { m.onboarding = page + 1 }
            }
        }
    }

    private func pill(_ t: String, primary: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 5)
                .background(Capsule().fill(primary ? Theme.blue : Theme.fill))
        }
        .buttonStyle(.plain)
    }
}
