import AVFoundation
import Speech

/// كلمة النداء: «Jarvis» أو «Dot». السمع كله على الجهاز نفسه (العربي مش متاح على الجهاز، فبنسمع بالإنجليزي)،
/// ومفيش ولا حرف بيتبعت لحد قبل ما تنده. بيقف وهو بيكلمك عشان المايك ميتخانقش مع الجلسة.
final class WakeWord: ObservableObject {
    enum Status: Equatable { case off, listening, unavailable(String) }
    @Published private(set) var status: Status = .off
    var onWake: ((LivePersona) -> Void)?

    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "wakeWord") }
        set { UserDefaults.standard.set(newValue, forKey: "wakeWord") }
    }

    /// عزل الصدى وقت النداء: اختياري لأنه بيفضل شغّال طول ما بنستنى النداء
    static var echoCancel: Bool {
        get { UserDefaults.standard.bool(forKey: "wakeEchoCancel") }
        set { UserDefaults.standard.set(newValue, forKey: "wakeEchoCancel") }
    }

    func setEchoCancel(_ on: Bool) {
        Self.echoCancel = on
        cancelFailed = false
        objectWillChange.send()
        if status == .listening { listen() }
    }

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var engine: AVAudioEngine?
    /// الـ engine بعزل الصدى بيفضل شغّال والطلب بس اللي بيتجدد، عشان صوت الفيديو ميقطّعش كل دقيقة
    private var cancelledFeed: RequestFeed?
    /// فشل مرة: منجرّبش كل دقيقة، لحد ما الاختيار يتقفل ويتفتح
    private var cancelFailed = false
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var restartTimer: Timer?
    private var paused = false
    private var seen = 0
    private var startedAt = Date()

    func setEnabled(_ on: Bool) {
        Self.enabled = on
        on ? resume() : stop()
    }

    /// الجلسة شغالة: نسيب المايك
    func pause() {
        paused = true
        stopListening()
    }

    func resume() {
        paused = false
        guard Self.enabled else { return }
        guard let r = recognizer, r.supportsOnDeviceRecognition else {
            status = .unavailable(tr("السمع على الجهاز مش متاح", "On-device speech isn't available"))
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self, Self.enabled, !self.paused else { return }
                guard auth == .authorized else {
                    self.status = .unavailable(tr("اسمح بـ Speech Recognition من System Settings ← Privacy", "Allow Speech Recognition in System Settings → Privacy"))
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { ok in
                    DispatchQueue.main.async {
                        guard Self.enabled, !self.paused else { return }
                        ok ? self.listen() : (self.status = .unavailable(tr("المايك مقفول", "Microphone is blocked")))
                    }
                }
            }
        }
    }

    func stop() {
        stopListening()
        status = .off
    }

    private func stopListening(keepEngine: Bool = false) {
        restartTimer?.invalidate(); restartTimer = nil
        task?.cancel(); task = nil
        request?.endAudio(); request = nil
        if keepEngine { return }
        cancelledFeed = nil
        if let e = engine {
            e.inputNode.removeTap(onBus: 0)
            e.stop()
        }
        engine = nil
        if status == .listening { status = .off }
    }

    private func listen() {
        let reuse = Self.echoCancel && cancelledFeed != nil && engine?.isRunning == true
        stopListening(keepEngine: reuse)
        guard let recognizer else { return }
        var e = reuse ? engine! : AVAudioEngine()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true
        req.contextualStrings = ["Jarvis", "hey Jarvis", "hey Dot", "ya Dot"]
        var started = reuse
        if reuse { cancelledFeed?.set(req) }
        if !reuse, Self.echoCancel, !cancelFailed, #available(macOS 14.0, *) {
            let feed = RequestFeed()
            feed.set(req)
            started = Self.startCancelled(e, feed)
            if started { cancelledFeed = feed }
            LiveLog.write("النداء · عزل الصدى \(started ? "شغّال" : "مشتغلش، بسمع عادي")")
            if !started { cancelFailed = true; e = AVAudioEngine() }
        }
        if !started {
            let input = e.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { status = .unavailable(tr("مفيش مايك", "No microphone")); return }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak req] b, _ in req?.append(b) }
            do { try e.start() } catch {
                status = .unavailable(tr("المايك مشتغلش", "Mic didn't start"))
                return
            }
        }
        engine = e
        request = req
        seen = 0
        startedAt = Date()
        status = .listening
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.request === req else { return }
                if let text = result?.bestTranscription.formattedString { self.check(text) }
                // الطلب الواحد ليه حد زمني؛ نبدأ واحد جديد
                if error != nil || result?.isFinal == true {
                    // لو بيقع على طول نستنى شوية بدل ما نلف
                    let quick = Date().timeIntervalSince(self.startedAt) < 3
                    DispatchQueue.main.asyncAfter(deadline: .now() + (quick ? 5 : 0.2)) {
                        if Self.enabled, !self.paused, self.request === req { self.listen() }
                    }
                }
            }
        }
        // كل دقيقة تقريبًا نبدأ من جديد عشان الطلب ميخلصش ويقف
        restartTimer = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { [weak self] _ in
            guard let self, Self.enabled, !self.paused else { return }
            self.listen()
        }
    }

    /// نفس ترتيب LiveAudio: الـ format بيتقرا بعد التفعيل، وبناخد أول قناة بس
    @available(macOS 14.0, *)
    private static func startCancelled(_ e: AVAudioEngine, _ feed: RequestFeed) -> Bool {
        let input = e.inputNode
        guard (try? input.setVoiceProcessingEnabled(true)) != nil else { return false }
        input.voiceProcessingOtherAudioDuckingConfiguration = .init(enableAdvancedDucking: false, duckingLevel: .min)
        let f = input.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0,
              let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: f.sampleRate, channels: 1, interleaved: false) else { return false }
        input.installTap(onBus: 0, bufferSize: 1024, format: f) { b, _ in
            guard let src = b.floatChannelData, b.frameLength > 0,
                  let one = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: b.frameLength), let dst = one.floatChannelData else { return }
            one.frameLength = b.frameLength
            let step = b.format.isInterleaved ? Int(b.format.channelCount) : 1
            for i in 0..<Int(b.frameLength) { dst[0][i] = src[0][i * step] }
            feed.append(one)
        }
        e.connect(e.mainMixerNode, to: e.outputNode, format: AVAudioFormat(standardFormatWithSampleRate: f.sampleRate, channels: 2))
        e.prepare()
        do { try e.start(); return true } catch {
            input.removeTap(onBus: 0)
            return false
        }
    }

    private func check(_ text: String) {
        let words = text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        defer { seen = words.count }
        // الكلمات الجديدة بس، عشان كلام قديم ميرنّش تاني
        let fresh = words.dropFirst(max(0, min(seen, words.count) - 1))
        let persona: LivePersona?
        if fresh.contains(where: { ["jarvis", "jarvis's", "javis", "jervis"].contains($0) }) { persona = .jarvis }
        // «Dot» لوحدها بتيجي في كلام كتير (dot com)، فلازم «hey/ya» قبلها
        else if zip(fresh, fresh.dropFirst()).contains(where: {
            ["hey", "ya", "yeah", "yo", "hi", "hay"].contains($0.0) && ["dot", "dots", "dott", "dart"].contains($0.1)
        }) { persona = .dot }
        else { persona = nil }
        guard let persona else { return }
        LiveLog.write("سمعت النداء «\(text.suffix(40))»")
        pause()
        onWake?(persona)
    }
}

/// الـ tap بيكتب من thread الصوت، والطلب بيتبدّل من الـ main
private final class RequestFeed {
    private let lock = NSLock()
    private weak var request: SFSpeechAudioBufferRecognitionRequest?

    func set(_ r: SFSpeechAudioBufferRecognitionRequest) { lock.lock(); request = r; lock.unlock() }
    func append(_ b: AVAudioPCMBuffer) {
        lock.lock(); let r = request; lock.unlock()
        r?.append(b)
    }
}
