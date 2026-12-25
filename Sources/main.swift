import AppKit
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class ClickThroughHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = NotchModel()
    var panel: NotchPanel!
    var lastMouse = NSPoint.zero
    var lastMove = Date()
    var leftAt: Date?
    var nextBlink = Date().addingTimeInterval(2)
    var nextGlance = Date()
    let margin: CGFloat = 30

    var screen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    func applicationDidFinishLaunching(_ n: Notification) {
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.ignoresMouseEvents = true
        panel.contentView = ClickThroughHost(rootView: NotchView(m: model))

        layout()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.layout() }

        DistributedNotificationCenter.default().addObserver(forName: .init("com.gendy.notchrobot.demo"),
                                                            object: nil, queue: .main) { [weak self] n in
            self?.demo(n.object as? String ?? "")
        }

        NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            self?.handleSwipe(e)
            return e
        }

        model.refreshBattery()
        model.watchBattery()
        model.hotkeys.register()
        model.media.start()
        model.claude.watch()
        model.voice.watch()
        model.fathy.start()
        model.live.start()
        model.claude.poll()
        model.updates.start()

        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.model.refreshBattery() }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.model.tickSecond() }
        // الأحداث بتوصل من الـ watcher؛ ده احتياطي وبيشيل الجلسات اللي اتقفلت
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.model.claude.poll() }
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.model.clipboard.poll() }
        // الدخول والخروج من الـ fullscreen بيوصلوا من الإشعارات اللي تحت؛ ده احتياطي بس
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.checkFullscreen() }
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // التحويل لـ fullscreen بياخد ثانية أنيميشن
                self?.checkFullscreen()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self?.checkFullscreen() }
            }
        }
        startMouseMonitors()
        scheduleTick()

        // أول مرة خالص: صفحات الترحيب. اللي كان مسطّبه قبل كده منزعجوش بيها
        if UserDefaults.standard.object(forKey: "onboarded") == nil {
            if firstRun {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.model.startOnboarding() }
            } else {
                UserDefaults.standard.set(true, forKey: "onboarded")
            }
        }

        // NOTCHROBOT_DUMP=<file.png>: يصوّر النوتش الحقيقي (بالـ layers) ويقفل — للمراجعة
        if let out = ProcessInfo.processInfo.environment["NOTCHROBOT_DUMP"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                guard let self, let view = self.panel.contentView, let layer = view.layer else { exit(1) }
                let scale: CGFloat = 2
                let size = view.bounds.size
                guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                          bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
                ctx.setFillColor(NSColor(white: 0.85, alpha: 1).cgColor)
                ctx.fill(CGRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale))
                ctx.scaleBy(x: scale, y: scale)
                layer.render(in: ctx)
                if let img = ctx.makeImage() {
                    try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
                        .write(to: URL(fileURLWithPath: out))
                }
                exit(0)
            }
        }
    }

    private var tickTimer: Timer?
    private var lastMouseEvent = Date.distantPast

    /// أي حركة ماوس في أي حتة بتصحّي الـ tick لو كان نايم
    func startMouseMonitors() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp]
        NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in self?.mouseActivity() }
        NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] e in self?.mouseActivity(); return e }
    }

    private func mouseActivity() {
        lastMouseEvent = Date()
        if let t = tickTimer, t.fireDate.timeIntervalSinceNow > 1.0 / 8 { scheduleTick() }
    }

    /// قريب من النوتش أو مفتوح: 30 مرة في الثانية. الماوس بيتحرك بعيد: 8.
    /// واقف: بنصحى بس عشان الرمشة أو النظرة الجاية (مرة في الثانية على الأكتر)
    func scheduleTick() {
        tickTimer?.invalidate()
        tick()
        let now = Date()
        let near = notchRect(model.size).insetBy(dx: -250, dy: -200).contains(NSEvent.mouseLocation)
        let interval: TimeInterval
        if model.expanded || near || model.dragging || leftAt != nil {
            interval = 1.0 / 30
        } else if now.timeIntervalSince(lastMouseEvent) < 0.5 {
            interval = 1.0 / 8
        } else {
            let next = model.mood == .thinking ? min(nextBlink, nextGlance) : nextBlink
            interval = min(1, max(1.0 / 8, next.timeIntervalSince(now)))
        }
        let t = Timer(timeInterval: interval, repeats: false) { [weak self] _ in self?.scheduleTick() }
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        tickTimer = t
    }

    func applicationWillTerminate(_ n: Notification) {
        model.accounts.shutdown()
        model.live.stop()
        model.media.stop()
        model.keepAwake.stop()
    }

    /// فتحته تاني من Launchpad أو Spotlight وهو شغّال: نوريك إنه موجود
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.flash(.happy, for: 2)
        model.show(Banner(icon: "hand.wave.fill", text: tr("دوت شغّال فوق، قرّب الماوس من النوتش", "Dot is up top, move your mouse to the notch"), color: glow), seconds: 3)
        return false
    }

    /// لو الماك فيه نوتش حقيقي نغطيه، لو مفيش نعمل واحد افتراضي
    func layout() {
        let s = screen
        let menuBar = s.frame.maxY - s.visibleFrame.maxY
        if s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            model.hasNotch = true
            model.baseSize = CGSize(width: s.frame.width - l.width - r.width + 24, height: s.safeAreaInsets.top)
        } else {
            model.hasNotch = false
            model.baseSize = CGSize(width: 190, height: max(menuBar, 24) + 6)
        }
        let w = NotchModel.maxSize.width + margin * 2
        let h = NotchModel.maxSize.height + margin
        panel.setFrame(NSRect(x: s.frame.midX - w / 2, y: s.frame.maxY - h, width: w, height: h), display: true)
    }

    /// أوامر scripts/demo.sh لتصوير فيديو. بتلمس بس الطلبات اللي جلستها بتبدأ بـ demo-
    private func demo(_ cmd: String) {
        let parts = cmd.split(separator: ":", maxSplits: 1).map(String.init)
        let arg = parts.count > 1 ? parts[1] : ""
        switch parts.first ?? "" {
        case "hold": model.demoHold = true
        case "release": model.demoHold = false
        case "expand": model.banner = nil; model.expanded = true
        case "collapse": model.expanded = false
        case "tab": if let t = Tab.allCases.first(where: { "\($0)" == arg }) { model.tab = t }
        case "poll": model.claude.poll(); model.claude.readUsage()
        case "allow":
            if let a = model.claude.asks.first(where: { $0.sessionId.hasPrefix("demo-") }) { model.claude.answer(a, .allow) }
        case "pick", "send": NotificationCenter.default.post(name: .demoQuestion, object: cmd)
        default: break
        }
    }

    private var swipeX: CGFloat = 0
    private var swiped = false

    /// سحب بصباعين يمين أو شمال والنوتش مفتوح = تقليب التبويبات، تبويب واحد في كل سحبة
    private func handleSwipe(_ e: NSEvent) {
        guard e.window === panel, model.expanded, e.hasPreciseScrollingDeltas, e.momentumPhase.isEmpty else { return }
        if e.phase.contains(.began) { swipeX = 0; swiped = false }
        if e.phase.contains(.ended) || e.phase.contains(.cancelled) { swipeX = 0; swiped = false; return }
        guard !swiped, abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) else { return }
        // اتجاه الصوابع نفسها، أياً كان إعداد natural scrolling
        swipeX += e.isDirectionInvertedFromDevice ? e.scrollingDeltaX : -e.scrollingDeltaX
        guard abs(swipeX) > 40 else { return }
        swiped = true
        // زي تقليب الصفحات: في الإنجليزي الصوابع شمال = اللي بعده، وفي العربي العكس
        model.swipeTab((swipeX < 0) == (Lang.current == .en) ? 1 : -1)
    }

    func notchRect(_ size: CGSize) -> NSRect {
        let s = screen.frame
        return NSRect(x: s.midX - size.width / 2, y: s.maxY - size.height, width: size.width, height: size.height)
    }

    func tick() {
        let mouse = NSEvent.mouseLocation
        let now = Date()
        let mood = model.mood

        // العين بتتابع الماوس، ولما كلود شغال بيبص حواليه كأنه بيفكر
        var look = model.eyes.look
        if mood == .listening {
            // بيبصلك وانت بتتكلم
            look = CGPoint(x: 0, y: 0.4)
        } else if mood == .thinking {
            if now >= nextGlance {
                look = CGPoint(x: .random(in: -0.9...0.9), y: .random(in: -0.8...0))
                nextGlance = now.addingTimeInterval(.random(in: 0.8...1.8))
                if Double.random(in: 0...1) < 0.20 {
                    model.playBotSound(.glance, rateLimit: 8)
                }
            }
        } else {
            let c = notchRect(model.size)
            look = CGPoint(x: max(-1, min(1, (mouse.x - c.midX) / 500)),
                           y: max(-1, min(1, -(mouse.y - c.midY) / 300)))
        }
        let eyes = model.eyes
        if abs(look.x - eyes.look.x) > 0.02 || abs(look.y - eyes.look.y) > 0.02 { eyes.look = look }

        // نوم وصحيان
        if mouse != lastMouse {
            if model.sleepy {
                model.sleepy = false
                model.flash(.surprised, for: 0.9)
                model.playBotSound(.wake)
            } else {
                let near = notchRect(model.size).insetBy(dx: -80, dy: -60).contains(mouse)
                if near && Double.random(in: 0...1) < 0.12 {
                    model.playBotSound(.fidget, rateLimit: 12)
                }
            }
            lastMouse = mouse
            lastMove = now
        } else if !model.sleepy, mood == .idle, !model.media.isPlaying, now.timeIntervalSince(lastMove) > 45 {
            model.sleepy = true
            model.playBotSound(.sleep)
        }

        // رمش
        if now >= nextBlink {
            model.eyes.blinking = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in self?.model.eyes.blinking = false }
            nextBlink = now.addingTimeInterval(Double.random(in: 2.5...6))
        }

        applyAlpha()

        // مستخبي في الـ fullscreen: ولا hover ولا كليكات
        if model.fullscreenHidden && !model.needsAttention {
            if !panel.ignoresMouseEvents { panel.ignoresMouseEvents = true }
            if model.expanded { model.expanded = false }
            return
        }

        // فتح وقفل بالـ hover
        let collapsed = notchRect(model.collapsedSize).insetBy(dx: -4, dy: -4)
        let expanded = notchRect(model.expandedSize)
        if model.demoHold || model.onboarding != nil {
            // سكريبت الـ demo أو صفحات الترحيب: النوتش يفضل مفتوح لحد ما يخلصوا
        } else if model.live.confirm != nil, model.expanded, !model.dragging {
            // دوت مستني موافقتك: نقفل النوتش عشان الكارت يبان وتعرف تدوس عليه
            model.expanded = false
            leftAt = nil
        } else if !model.expanded {
            // كارت الإذن ظاهر: منفتحش النوتش فوقه
            if collapsed.contains(mouse), model.claude.asks.isEmpty, model.live.confirm == nil {
                model.expanded = true
                model.banner = nil
                model.activity = nil
                leftAt = nil
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        } else if expanded.contains(mouse) {
            leftAt = nil
        } else if let t = leftAt {
            if now.timeIntervalSince(t) > 0.35 { model.expanded = false; leftAt = nil }
        } else {
            leftAt = now
        }

        trackDrag(mouse, over: model.expanded ? expanded : collapsed)

        let active = model.expanded ? expanded : collapsed
        let ignore = !active.contains(mouse)
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }

    private var lastDragCount = NSPasteboard(name: .drag).changeCount
    private var dragReleasedAt: Date?

    /// ملف بيتسحب فوق النوتش → افتح الرف وورّي أماكن الإسقاط
    private func trackDrag(_ mouse: NSPoint, over rect: NSRect) {
        let pressed = NSEvent.pressedMouseButtons & 1 != 0
        let pb = NSPasteboard(name: .drag)
        if !pressed {
            lastDragCount = pb.changeCount
            // الإسقاط نفسه بيوصل بعد ما الزرار يتساب بشوية، فلو شلنا أماكن الإسقاط على طول الملف بيقع في الفاضي
            if model.dragging, dragReleasedAt == nil { dragReleasedAt = Date() }
            if let t = dragReleasedAt, Date().timeIntervalSince(t) > 0.8 {
                model.dragging = false
                dragReleasedAt = nil
            }
            return
        }
        dragReleasedAt = nil
        guard !model.dragging, pb.changeCount != lastDragCount, rect.contains(mouse),
              pb.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        else { return }
        model.dragging = true
        model.tab = .shelf
        if !model.expanded { model.expanded = true; model.banner = nil; leftAt = nil }
    }

    /// فيه تطبيق مالي الشاشة كلها (فيلم، يوتيوب fullscreen، Keynote…)؟ نستخبى، إلا لو فيه تنبيه
    func checkFullscreen() {
        let full = frontmostIsFullscreen()
        if full != model.fullscreenHidden { model.fullscreenHidden = full }
        applyAlpha()
    }

    private var targetAlpha: CGFloat = 1

    /// بيتنادي من الـ tick كمان عشان التنبيهات تبان على طول حتى في الـ fullscreen
    func applyAlpha() {
        let alpha: CGFloat = model.fullscreenHidden && !model.needsAttention ? 0 : 1
        if targetAlpha != alpha {
            targetAlpha = alpha
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.25
                panel.animator().alphaValue = alpha
            }
        }
    }

    private func frontmostIsFullscreen() -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != getpid(),
              front.bundleIdentifier != "com.apple.finder",
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                   kCGNullWindowID) as? [[String: Any]] else { return false }
        let size = screen.frame.size
        return list.contains { w in
            guard (w[kCGWindowOwnerPID as String] as? Int32) == front.processIdentifier,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
            return (b["X"] ?? 1) == 0 && (b["Y"] ?? 1) == 0
                && (b["Width"] ?? 0) >= size.width && (b["Height"] ?? 0) >= size.height
        }
    }
}

/// --snapshot <dir>: يرسم كل حالات النوتش كصور PNG (للمراجعة من غير screen recording)
@MainActor func snapshot(to dir: String) {
    // Design exports must not change the user's saved theme or accent.
    let keys = ["skin", "accent"]
    let preferences = keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
    defer {
        for (key, value) in preferences {
            if let value { UserDefaults.standard.set(value, forKey: key) }
            else { UserDefaults.standard.removeObject(forKey: key) }
        }
        UserDefaults.standard.synchronize()
    }
    if let i = CommandLine.arguments.firstIndex(of: "--lang"), i + 1 < CommandLine.arguments.count,
       let l = Lang(rawValue: CommandLine.arguments[i + 1]) { Lang.current = l }
    NotchModel.previewing = true
    let m = NotchModel()
    m.battery = 76
    let tasks: [ClaudeSession.TaskItem] = [
        .init(id: "1", title: tr("أقرا الكود", "Read the code"), status: "completed"),
        .init(id: "2", title: tr("أضيف شريط الاستهلاك", "Add the usage meter"), status: "completed"),
        .init(id: "3", title: tr("أترجم الواجهة", "Translate the UI"), status: "in_progress"),
        .init(id: "4", title: tr("أجرّب البيلد", "Test the build"), status: "pending"),
    ]
    m.claude.preview([ClaudeSession(id: "demo", cwd: "/NotchRobot", state: .working, tool: "Edit · Views.swift",
                                    pid: 0, updated: Date(), tasks: tasks)], usage: (23, 41))
    // شباك حقيقي مش ظاهر: الـ ScrollView وحركات Core Animation مبيترسموش بـ ImageRenderer
    func save(_ name: String) {
        m.dot.reset(m.mood, expanded: m.expanded)
        let size = CGSize(width: NotchModel.maxSize.width + 40, height: m.size.height + 24)
        let v = NotchView(m: m).frame(width: size.width, height: size.height).background(Color(white: 0.85))
        var image: CGImage?
        do {
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
            let host = NSHostingView(rootView: v)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            host.displayIfNeeded()
            guard let layer = host.layer,
                  let ctx = CGContext(data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            // الـ hosting view مقلوب (الصفر فوق)
            ctx.translateBy(x: 0, y: size.height * 2)
            ctx.scaleBy(x: 2, y: -2)
            layer.render(in: ctx)
            window.contentView = nil
            image = ctx.makeImage()
        }
        guard let image, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }
    filmstrips(to: dir)
    m.accounts.preview([.init(id: "a", email: "one@example.com", workspace: "workspace-1234567"),
                        .init(id: "b", email: "two@example.com", workspace: "workspace-7654321")],
                       usage: ["a": .init(windows: [.init(usedPercent: 34, windowDurationMins: 300, resetsAt: Date().timeIntervalSince1970 + 7000),
                                                    .init(usedPercent: 92, windowDurationMins: 10080, resetsAt: Date().timeIntervalSince1970 + 300000)],
                                          resetCount: 1, plan: "plus")])
    m.activity = nil
    m.accentChoice = .orange
    save("collapsed")
    m.timerEnd = Date().addingTimeInterval(754)
    m.banner = Banner(icon: "checkmark.circle.fill", text: tr("كلود خلص في NotchRobot ✨", "Claude finished in NotchRobot ✨"), color: .green)
    save("collapsed-banner")
    m.banner = nil
    m.expanded = true
    for t in Tab.allCases { m.tab = t; save("tab-\(t)") }
    m.expanded = false
    let perm = PermissionAsk(id: "p", sessionId: "demo", project: "NotchRobot", tool: "Bash",
                             detail: "swiftc -O Sources/*.swift -o NotchRobot", hookPid: 0)
    m.claude.preview(m.claude.sessions, asks: [perm])
    save("card-permission")
    var q = PermissionAsk(id: "q", sessionId: "demo", project: "NotchRobot", tool: "AskUserQuestion",
                          detail: "", hookPid: 0)
    q.questions = [AskQuestion(text: tr("نضيف أنهي مميزات؟", "Which features should we add?"), header: tr("مميزات", "Features"),
                               multi: true, options: [
                                   .init(label: tr("استهلاك الحساب", "Account usage"), detail: tr("5 ساعات وأسبوع", "5-hour and weekly limits")),
                                   .init(label: tr("تقدم المهام", "Task progress"), detail: tr("3/7 جنب الجلسة", "3/7 next to the session")),
                                   .init(label: tr("تحديثات", "Updates"), detail: tr("يقولك لما ينزل إصدار جديد", "Tells you when a new version is out")),
                               ]),
                   AskQuestion(text: "?", header: "", multi: false, options: [.init(label: "a", detail: "")])]
    m.claude.preview(m.claude.sessions, asks: [q])
    save("card-question")
    m.claude.preview(m.claude.sessions)

    // كل اللي على الجناب مرة واحدة: أوسع حالة
    m.battery = 8
    m.charging = false
    save("collapsed-busy-wings")
    m.banner = Banner(icon: "bolt.fill", text: tr("بيشحن — 64%", "Charging — 64%"), color: Theme.green, battery: 64)
    save("banner-charging")
    m.banner = Banner(icon: "battery.25", text: tr("البطارية قربت تخلص — 18%", "Battery low — 18%"), color: Theme.red,
                      detail: tr("وصّل الشاحن 🔌", "Plug in the charger 🔌"), battery: 18)
    save("banner-low")
    m.banner = nil
    m.timerEnd = nil
    m.activity = Activity(icon: "sparkle", title: tr("أترجم الواجهة", "Translate the UI"), subtitle: "NotchRobot · 2/4",
                          color: claudeOrange, progress: 0.5)
    save("activity-task")
    m.activity = nil

    m.clipboard.preview(["https://github.com/abdomo77/NotchRobot", "#FF6B35", "{\"name\":\"robo\",\"v\":2}",
                         "hello@example.com", "482913"], pins: ["git push origin main"])
    m.expanded = true
    m.tab = .clipboard
    save("tab-clipboard-smart")

    m.tab = .style
    for sk in Skin.allCases { m.skin = sk; save("style-\(sk)") }
    m.skin = .dark
    for a in Accent.allCases { m.accentChoice = a; save("accent-\(a)") }
    m.accentChoice = .orange
    m.expanded = false
    m.claude.preview([])
    m.activity = nil
    for a in Accent.allCases { m.accentChoice = a; save("rest-\(a)") }
    m.accentChoice = .orange
    m.expanded = true
    m.tab = .claude; save("tab-claude-empty")
    // الصفحات وهي مليانة على الآخر
    let states: [ClaudeSession.State] = [.working, .waiting, .done, .idle]
    m.claude.preview(states.enumerated().map { i, st in
        ClaudeSession(id: "s\(i)", cwd: "/project-\(i)", state: st, tool: "Edit · Views.swift", pid: 0, updated: Date(), tasks: tasks)
    })
    save("full-claude")
    m.claude.preview([])
    m.media.preview(NowPlaying(title: tr("أغنية اسمها طويل شوية عشان نشوف القص بيبقى فين", "A song with quite a long title to see where it cuts off"),
                               artist: tr("المغني", "Artist"), bundle: nil, duration: 215, elapsed: 80, timestamp: Date(), rate: 1, playing: true), accent: .pink)
    m.activity = nil; m.expanded = true
    m.tab = .music; save("full-music")
    m.tab = .home; save("full-home")
    m.expanded = false; save("full-collapsed-music"); m.expanded = true
    m.media.preview(nil, accent: nil)
    m.activity = nil
    m.shelf.preview(["Applications", "Library", "System", "Users", "bin", "usr"].map { URL(fileURLWithPath: "/" + $0) })
    m.tab = .shelf; save("full-shelf")
    m.dragging = true; save("full-shelf-drop"); m.dragging = false
    // شاشة فيها كاميرا حقيقية
    m.hasNotch = true
    m.baseSize = CGSize(width: 209, height: 32)
    m.tab = .home; save("notch-home")
    m.expanded = false; m.timerEnd = Date().addingTimeInterval(754); save("notch-collapsed")
    m.timerEnd = nil
    m.hasNotch = false
    m.expanded = true
    for p in 0..<OnboardingView.pages { m.onboarding = p; save("onboarding-\(p)") }
}

/// شريط فريمات لكل حركة، بزمن ثابت: الصورة الواقفة مبتبيّنش الأنيميشن
@MainActor func filmstrips(to dir: String) {
    func strip(_ name: String, from: Mood, large: Bool = true, every: Double = 1.0 / 20, frames: Int = 16,
               _ act: @escaping (DotRig) -> Void) {
        let rig = DotRig()
        rig.reset(from, expanded: large)
        for _ in 0..<60 { rig.step(1.0 / 60) }
        act(rig)
        var poses: [DotPose] = []
        for _ in 0..<frames { poses.append(rig.pose); rig.step(every) }
        let v = HStack(spacing: 0) {
            ForEach(0..<frames, id: \.self) { i in
                Canvas { ctx, size in DotArt.draw(poses[i], color: Accent.orange.color, in: ctx, size: size) }
                    .frame(width: 84, height: 84)
            }
        }
        .background(Color.black)
        let renderer = ImageRenderer(content: v); renderer.scale = 1.4
        guard let cg = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("film-\(name).png"))
    }
    strip("01-blink", from: .idle, every: 1.0 / 50) { $0.play(.blink) }
    strip("02-happy", from: .idle) { $0.set(.happy) }
    strip("03-sleep", from: .idle, every: 0.09) { $0.set(.sleepy) }
    strip("04-wake", from: .sleepy, every: 0.08) { $0.set(.surprised) }
    strip("05-think", from: .idle) { $0.set(.thinking); $0.look = CGPoint(x: 0.8, y: -0.6) }
    strip("06-alert", from: .thinking) { $0.set(.alert) }
    strip("07-listen", from: .idle) { $0.set(.listening); $0.level = 0.8 }
    strip("08-talk", from: .listening) { $0.set(.talking); $0.level = 0.7 }
    strip("09-dance", from: .idle, every: 0.06) { $0.dancing = true }
    strip("10-travel", from: .idle) { $0.play(.travel) }
}

/// --motion <dir>: بيشغّل النوتش في شباك صغير من غير أي خدمات، يقيس استهلاك المعالج في كل حالة
/// ويصوّر دوت وهو بينتقل من المقفول للمفتوح
@MainActor func motionCheck(to dir: String) {
    NotchModel.previewing = true
    let m = NotchModel()
    let size = CGSize(width: NotchModel.maxSize.width + 40, height: NotchModel.maxSize.height)
    let window = NSPanel(contentRect: CGRect(origin: CGPoint(x: 20, y: 20), size: size),
                         styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    window.level = .floating
    window.isOpaque = false
    window.backgroundColor = .clear
    window.ignoresMouseEvents = true
    let host = NSHostingView(rootView: NotchView(m: m))
    window.contentView = host
    window.orderFrontRegardless()
    func spin(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
    func cpu() -> Double {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }
    func measure(_ name: String, _ t: Double = 3) {
        spin(1.5)
        let c = cpu(), d = Date()
        spin(t)
        print(String(format: "%@: %.1f%% CPU, resting=%@", name, (cpu() - c) / Date().timeIntervalSince(d) * 100, "\(m.dot.resting)"))
    }
    // مع Reduce Motion كل مود لازم يغيّر الوش على طول
    let still = DotRig()
    still.reduceMotion = true
    var frames = 0
    still.onFrame = { frames += 1 }
    for mood in [Mood.happy, .sleepy, .idle, .alert, .thinking, .surprised, .listening, .talking, .sleepy, .alert] {
        let before = (still.pose.v, frames)
        still.set(mood)
        print("reduce motion → \(mood): \(still.pose.v != before.0 && frames > before.1 && still.resting ? "ok" : "FAILED")")
    }
    measure("collapsed idle")
    m.transient = .thinking; measure("collapsed thinking")
    m.transient = .sleepy; measure("collapsed sleepy")
    m.transient = nil; m.dot.dancing = true; measure("collapsed dancing"); m.dot.dancing = false
    spin(1.5)
    for (name, open) in [("open", true), ("close", false)] {
        m.expanded = open
        for i in 0..<12 {
            spin(0.05)
            guard let layer = host.layer?.presentation() ?? host.layer,
                  let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            ctx.setFillColor(gray: 0.85, alpha: 1); ctx.fill(CGRect(origin: .zero, size: size))
            ctx.translateBy(x: 0, y: size.height); ctx.scaleBy(x: 1, y: -1)
            layer.render(in: ctx)
            if let cg = ctx.makeImage() {
                try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "%@-%02d.png", name, i)))
            }
        }
        if open { measure("expanded idle") }
    }
    measure("collapsed again")
}

/// لازم تتحسب قبل أي حاجة تقرا Lang.current (هي اللي بتكتب "lang" أول مرة)
let firstRun = UserDefaults.standard.object(forKey: "lang") == nil
    && UserDefaults.standard.object(forKey: "soundsOn") == nil
    && !FileManager.default.fileExists(atPath: ClaudeStore.base.appendingPathComponent("sessions.json").path)

if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    MainActor.assumeIsolated { snapshot(to: CommandLine.arguments[i + 1]) }
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--motion"), i + 1 < CommandLine.arguments.count {
    MainActor.assumeIsolated { motionCheck(to: CommandLine.arguments[i + 1]) }
    exit(0)
}

// تجهيز قراية النص من الصور (التطبيق بيشغّل نفسه كده في الخلفية)
if CommandLine.arguments.contains("--warm-ocr") { exit(TextInImage.warmed() ? 0 : 1) }

// نسخة تانية شغّالة (مثلاً واحدة من /Applications وواحدة من فولدر المشروع): نصحّيها ونقفل
if let other = NSRunningApplication.runningApplications(withBundleIdentifier: "com.gendy.notchrobot")
    .first(where: { $0.processIdentifier != getpid() }), let url = other.bundleURL {
    NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    Thread.sleep(forTimeInterval: 0.3)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
