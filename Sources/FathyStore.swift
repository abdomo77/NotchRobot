import AppKit
import SwiftUI

/// فتحي: الجسر الصوتي لـ Instinct على الواتساب (مشروع fathy).
/// الزرار بيشغّل/يقفل الجسر والميكروفون مع بعض عن طريق scripts/fathyctl.sh،
/// فلما يتقفل الميكروفون بيتساب خالص (مفيش حد بيسمعك).
final class FathyStore: ObservableObject {
    enum Phase: Equatable { case off, starting, on, stopping, partial, missing }

    @Published private(set) var phase: Phase = .off {
        didSet { if phase == .off { waDown = false; inCall = false; activity = .idle } }
    }

    /// إيه اللي بيحصل مع Instinct دلوقتي (الميكروفون بيبعته على com.gendy.fathy)
    enum Activity: Equatable { case idle, waiting, replying }
    @Published private(set) var activity: Activity = .idle
    /// رد Instinct كنص (الفويس بيتحوّل نص على الماك)
    var onReply: ((String) -> Void)?

    /// الواتساب فاصل (كلامك مش هيوصل)، أو انت في مكالمة/ميتنج (فتحي مش سامع)
    @Published private(set) var waDown = false
    @Published private(set) var inCall = false
    private(set) var callApp = ""
    enum Alert { case waDown, waBack, call(String) }
    var onAlert: ((Alert) -> Void)?
    /// المايك فاتح طول الوقت لـ «يا فتحي»؟ لو لأ: فتحي شغّال برضه (ردود Instinct + Right Command مطوّل)، بس المايك مقفول
    @Published private(set) var listening = true
    private var listenFile: String { (root as NSString).appendingPathComponent("data/listen") }

    func setListening(_ on: Bool) {
        listening = on
        try? (on ? "on" : "off").write(toFile: listenFile, atomically: true, encoding: .utf8)  // الميكروفون بيقراه كل نص ثانية
    }

    private func readListening() {
        let v = (try? String(contentsOfFile: listenFile, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
        let on = v != "off"
        if on != listening { listening = on }
    }

    var showsBadge: Bool { activity != .idle || (isOn && (waDown || inCall)) }
    private var activitySince = Date()

    /// فولدر مشروع fathy (يتغيّر من: defaults write com.gendy.notchrobot fathyPath /path/to/fathy)
    private var root: String {
        UserDefaults.standard.string(forKey: "fathyPath")
            ?? (NSHomeDirectory() as NSString).appendingPathComponent("Desktop/Projects/fathy")
    }
    private var script: String { (root as NSString).appendingPathComponent("scripts/fathyctl.sh") }

    /// اختيارك متحفظ: لو سايبه شغّال، دوت بيشغّله تاني لما الماك يفتح
    private var wanted: Bool {
        get { UserDefaults.standard.bool(forKey: "fathyOn") }
        set { UserDefaults.standard.set(newValue, forKey: "fathyOn") }
    }

    var isOn: Bool { phase == .on || phase == .starting || phase == .partial }
    var installed: Bool { FileManager.default.isExecutableFile(atPath: script) }

    func start() {
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.gendy.fathy"), object: nil, queue: .main
        ) { [weak self] n in self?.handle(n.userInfo ?? [:]) }
        // لو الرد اتأخر قوي أو الميكروفون وقع، منفضلش مستنيين على طول
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, self.activity != .idle else { return }
            if Date().timeIntervalSince(self.activitySince) > 150 { self.setActivity(.idle) }
        }
        refresh { [weak self] in
            guard let self else { return }
            if self.wanted, self.phase == .off { self.run("start", while: .starting) }
        }
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, self.phase != .starting, self.phase != .stopping else { return }
            self.refresh()
        }
    }

    func toggle() {
        guard installed else { phase = .missing; return }
        switch phase {
        case .starting, .stopping: return
        case .on, .partial:
            wanted = false
            setActivity(.idle)
            run("stop", while: .stopping)
        case .off, .missing:
            wanted = true
            run("start", while: .starting)
        }
    }

    private func handle(_ info: [AnyHashable: Any]) {
        switch info["state"] as? String {
        case "listen":
            listening = (info["on"] as? Bool) ?? true
        case "wa":
            let ok = (info["connected"] as? Bool) ?? true
            if ok == !waDown { return }
            waDown = !ok
            onAlert?(ok ? .waBack : .waDown)
        case "call":
            let on = (info["on"] as? Bool) ?? false
            callApp = info["app"] as? String ?? ""
            if on == inCall { return }
            inCall = on
            if on { onAlert?(.call(callApp)) }
        case "sent": setActivity(.waiting)
        case "replying": setActivity(.replying)
        case "reply":
            setActivity(.idle)
            if let t = info["text"] as? String, !t.isEmpty { onReply?(t) }
        default: setActivity(.idle)
        }
    }

    private func setActivity(_ a: Activity) {
        activitySince = Date()
        if activity != a { activity = a }
    }

    /// أمر شغّال دلوقتي؟ (منبعتش status جديد فوق واحد لسه مخلصش — كانوا بيتكوّموا)
    private var inFlight = false

    private func refresh(then done: (() -> Void)? = nil) {
        guard installed else { phase = .missing; done?(); return }
        readListening()
        guard !inFlight else { done?(); return }
        exec("status", timeout: 10) { [weak self] out in
            self?.phase = Self.parse(out)
            done?()
        }
    }

    private func run(_ cmd: String, while busy: Phase) {
        phase = busy
        exec(cmd, timeout: 60) { [weak self] out in self?.phase = Self.parse(out) }
    }

    private static func parse(_ out: String) -> Phase {
        switch out.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").last {
        case "on": return .on
        case "partial": return .partial
        default: return .off
        }
    }

    /// لو الأمر علّق (مثلاً macOS مستني تسمح بفولدر Desktop) بيتقفل بعد timeout
    private func exec(_ cmd: String, timeout: TimeInterval, done: @escaping (String) -> Void) {
        let script = self.script
        inFlight = true
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/zsh")
            p.arguments = [script, cmd]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = FileHandle.nullDevice
            var out = ""
            do {
                try p.run()
                let kill = DispatchWorkItem { if p.isRunning { p.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: kill)
                out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                p.waitUntilExit()
                kill.cancel()
            } catch {}
            DispatchQueue.main.async { [weak self] in
                self?.inFlight = false
                done(out)
            }
        }
    }
}

/// في النوتش المقفول: فتحي بعت لـ Instinct ومستني (نقط)، أو Instinct بيرد (موجة)
struct FathyBadge: View {
    @ObservedObject var f: FathyStore

    var body: some View {
        AnimatedSymbol(name: symbol, color: f.waDown ? Theme.red : glow, motion: .pulse)
            .frame(width: 30)
            .help(hint)
    }

    private var symbol: String {
        if f.waDown { return "wifi.exclamationmark" }
        if f.activity == .replying { return "waveform" }
        if f.activity == .waiting { return "ellipsis.bubble.fill" }
        return "phone.fill"
    }

    private var hint: String {
        if f.waDown { return tr("الواتساب فاصل: كلامك مش هيوصل لـ Instinct", "WhatsApp is disconnected: Instinct won't get your messages") }
        if f.activity == .replying { return tr("Instinct بيرد", "Instinct is replying") }
        if f.activity == .waiting { return tr("فتحي مستني رد Instinct", "Fathy is waiting for Instinct") }
        return tr("انت في مكالمة: فتحي مش سامع", "You're on a call: Fathy isn't listening")
    }
}
