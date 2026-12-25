import Foundation
import AppKit
import AVFoundation

/// أصوات دوت وحركاته وتفاعلاته اللطيفة
enum BotSoundEffect: String, CaseIterable, Identifiable {
    case giggle = "bot_giggle"
    case chuckle = "bot_chuckle"
    case poke = "bot_poke"
    case fidget = "bot_fidget"
    case glance = "bot_glance"
    case wake = "bot_wake"
    case sleep = "bot_sleep"
    case happy = "bot_happy"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .giggle: return tr("ضحكة خفيفة", "Light giggle")
        case .chuckle: return tr("كركرة لطيفة", "Cute chuckle")
        case .poke: return tr("لمس ونغزة", "Poke & tap")
        case .fidget: return tr("حركة صغيرة", "Micro-fidget")
        case .glance: return tr("لفتة ونظرة", "Curious glance")
        case .wake: return tr("صحيان ونشاط", "Waking up")
        case .sleep: return tr("نعاس ونوم", "Falling asleep")
        case .happy: return tr("فرحة واحتفال", "Happy cheer")
        }
    }

    var icon: String {
        switch self {
        case .giggle, .chuckle: return "face.smiling.inverse"
        case .poke: return "hand.tap.fill"
        case .fidget: return "figure.walk.motion"
        case .glance: return "eye.fill"
        case .wake: return "sun.max.fill"
        case .sleep: return "moon.zzz.fill"
        case .happy: return "sparkles"
        }
    }
}

final class BotSoundPlayer: NSObject, AVAudioPlayerDelegate {
    static let shared = BotSoundPlayer()

    var volume: Float = (UserDefaults.standard.object(forKey: "botSoundVolume") as? Float) ?? 0.75
    private var activePlayers: [AVAudioPlayer] = []
    private var dataCache: [BotSoundEffect: Data] = [:]
    private var lastPlayed: [BotSoundEffect: Date] = [:]
    private let queue = DispatchQueue(label: "com.gendy.notchrobot.botsound", qos: .userInteractive)

    private override init() {
        super.init()
    }

    /// تشغيل صوت الشخصية مع إمكانية تحديد حد أدنى بين التكرار وتغيير طفيف في النبرة
    func play(_ effect: BotSoundEffect, rateLimit: TimeInterval = 0, pitchVariation: Bool = true) {
        let now = Date()
        if rateLimit > 0, let last = lastPlayed[effect], now.timeIntervalSince(last) < rateLimit {
            return
        }
        lastPlayed[effect] = now

        queue.async { [weak self] in
            guard let self = self else { return }
            let data = self.data(for: effect)
            guard !data.isEmpty else { return }

            DispatchQueue.main.async {
                do {
                    let player = try AVAudioPlayer(data: data)
                    player.delegate = self
                    player.volume = max(0.0, min(1.0, self.volume))
                    if pitchVariation {
                        player.enableRate = true
                        player.rate = Float.random(in: 0.96...1.04)
                    }
                    player.prepareToPlay()
                    player.play()
                    self.activePlayers.append(player)
                } catch {
                    // fallback to NSSound if AVAudioPlayer has any issue
                    NSSound(data: data)?.play()
                }
            }
        }
    }

    /// تجربة الصوت مباشرة (لصفحة الإعدادات)
    func preview(_ effect: BotSoundEffect) {
        play(effect, rateLimit: 0, pitchVariation: false)
    }

    /// ضحكة عشوائية (ضحكة خفيفة أو كركرة)
    func playRandomChuckle() {
        play(Bool.random() ? .giggle : .chuckle, pitchVariation: true)
    }

    /// حركة ميكرو عشوائية (حركة أو لفتة)
    func playMicroMovement(rateLimit: TimeInterval = 8) {
        play(Bool.random() ? .fidget : .glance, rateLimit: rateLimit, pitchVariation: true)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        activePlayers.removeAll { $0 === player }
    }

    // MARK: - تحميل وتوليد الصوت

    private func data(for effect: BotSoundEffect) -> Data {
        if let cached = dataCache[effect] { return cached }

        // 1. البحث في الحزمة (Resources/sounds)
        if let bundleUrl = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav", subdirectory: "sounds") ??
                           Bundle.main.url(forResource: effect.rawValue, withExtension: "wav"),
           let d = try? Data(contentsOf: bundleUrl) {
            dataCache[effect] = d
            return d
        }

        // 2. البحث في مسار المشروع المحلي
        let localPaths = [
            "sounds/\(effect.rawValue).wav",
            "../sounds/\(effect.rawValue).wav",
            Bundle.main.bundlePath + "/Contents/Resources/sounds/\(effect.rawValue).wav"
        ]
        for path in localPaths {
            if let d = try? Data(contentsOf: URL(fileURLWithPath: path)) {
                dataCache[effect] = d
                return d
            }
        }

        // 3. Fallback: توليد الصوت إجرائيًا في الذاكرة لحظيًا
        let synthData = synthesizeSound(effect)
        dataCache[effect] = synthData
        return synthData
    }

    private func synthesizeSound(_ effect: BotSoundEffect) -> Data {
        switch effect {
        case .giggle:
            return makeWav(duration: 0.42) { t in
                let bursts: [(start: Double, dur: Double, baseF: Double, amp: Double)] = [
                    (0.00, 0.075, 760, 0.40),
                    (0.09, 0.080, 880, 0.45),
                    (0.19, 0.085, 1020, 0.50),
                    (0.29, 0.095, 960, 0.42),
                ]
                var val = 0.0
                for b in bursts where t >= b.start && t < b.start + b.dur {
                    let ct = t - b.start
                    let p = ct / b.dur
                    let env = pow(sin(p * .pi), 1.6) * (1.0 - 0.2 * p)
                    let f = b.baseF + 70.0 * sin(p * .pi) + 15.0 * sin(ct * 60.0)
                    let s = 0.72 * sin(2 * .pi * f * ct) + 0.22 * sin(4 * .pi * f * ct) + 0.06 * sin(6 * .pi * f * ct)
                    val += s * env * b.amp
                }
                return val
            }

        case .chuckle:
            return makeWav(duration: 0.24) { t in
                let bursts: [(start: Double, dur: Double, baseF: Double, amp: Double)] = [
                    (0.00, 0.085, 720, 0.38),
                    (0.11, 0.090, 860, 0.42),
                ]
                var val = 0.0
                for b in bursts where t >= b.start && t < b.start + b.dur {
                    let ct = t - b.start
                    let p = ct / b.dur
                    let env = pow(sin(p * .pi), 1.8)
                    let f = b.baseF + 50.0 * sin(p * .pi)
                    let s = 0.75 * sin(2 * .pi * f * ct) + 0.20 * sin(4 * .pi * f * ct) + 0.05 * sin(6 * .pi * f * ct)
                    val += s * env * b.amp
                }
                return val
            }

        case .poke:
            return makeWav(duration: 0.16) { t in
                let dur = 0.15
                guard t < dur else { return 0.0 }
                let p = t / dur
                let env = pow(1.0 - p, 1.3) * sin(min(1.0, p * 4.0) * .pi * 0.5)
                let f = 320.0 + 550.0 * (1.0 - exp(-p * 15.0)) - 80.0 * sin(p * .pi * 4.0)
                let s = 0.80 * sin(2 * .pi * f * t) + 0.15 * sin(4 * .pi * f * t) + 0.05 * sin(6 * .pi * f * t)
                return s * env * 0.46
            }

        case .fidget:
            return makeWav(duration: 0.07) { t in
                let dur = 0.055
                guard t < dur else { return 0.0 }
                let p = t / dur
                let env = pow(sin(p * .pi), 2.2)
                let f = 580.0 + 160.0 * sin(p * .pi)
                let s = 0.85 * sin(2 * .pi * f * t) + 0.15 * sin(4 * .pi * f * t)
                return s * env * 0.22
            }

        case .glance:
            return makeWav(duration: 0.10) { t in
                let pulses: [(start: Double, baseF: Double)] = [(0.00, 680), (0.045, 840)]
                var val = 0.0
                let dur = 0.038
                for pulse in pulses where t >= pulse.start && t < pulse.start + dur {
                    let ct = t - pulse.start
                    let p = ct / dur
                    let env = pow(sin(p * .pi), 2.0)
                    let f = pulse.baseF + 60.0 * p
                    let s = 0.88 * sin(2 * .pi * f * ct) + 0.12 * sin(4 * .pi * f * ct)
                    val += s * env * 0.20
                }
                return val
            }

        case .wake:
            return makeWav(duration: 0.38) { t in
                var val = 0.0
                if t < 0.22 {
                    let p = t / 0.22
                    let env = pow(sin(p * .pi), 1.3)
                    let f = 420.0 + 200.0 * p + 10.0 * sin(p * .pi * 6.0)
                    let s = 0.82 * sin(2 * .pi * f * t) + 0.18 * sin(4 * .pi * f * t)
                    val += s * env * 0.35
                }
                if t >= 0.23 && t < 0.36 {
                    let ct = t - 0.23
                    let dur = 0.13
                    let p = ct / dur
                    let env = pow(1.0 - p, 1.2) * sin(min(1.0, p * 5.0) * .pi * 0.5)
                    let f = 780.0 + 220.0 * (1.0 - p)
                    let s = 0.80 * sin(2 * .pi * f * ct) + 0.20 * sin(4 * .pi * f * ct)
                    val += s * env * 0.42
                }
                return val
            }

        case .sleep:
            return makeWav(duration: 0.45) { t in
                let dur = 0.42
                guard t < dur else { return 0.0 }
                let p = t / dur
                let env = pow(sin(p * .pi), 1.3) * (1.0 - p * 0.3)
                let f = 540.0 - 240.0 * pow(p, 0.85) + 6.0 * sin(p * .pi * 5.0)
                let s = 0.88 * sin(2 * .pi * f * t) + 0.12 * sin(4 * .pi * f * t)
                return s * env * 0.30
            }

        case .happy:
            return makeWav(duration: 0.42) { t in
                let notes: [(start: Double, freq: Double, dur: Double)] = [
                    (0.00, 1046.50, 0.08),
                    (0.07, 1318.51, 0.08),
                    (0.14, 1567.98, 0.09),
                    (0.22, 2093.00, 0.18),
                ]
                var val = 0.0
                for n in notes where t >= n.start && t < n.start + n.dur {
                    let ct = t - n.start
                    let p = ct / n.dur
                    let env = pow(1.0 - p, 1.4) * sin(min(1.0, p * 8.0) * .pi * 0.5)
                    let f = n.freq + 6.0 * sin(ct * 30.0)
                    let s = 0.72 * sin(2 * .pi * f * ct) + 0.22 * sin(4 * .pi * f * ct) + 0.06 * sin(6 * .pi * f * ct)
                    val += s * env * 0.38
                }
                return val
            }
        }
    }

    private func makeWav(duration: Double, sampleRate: Int = 44100, generator: (Double) -> Double) -> Data {
        let numSamples = Int(duration * Double(sampleRate))
        let byteRate = sampleRate * 2
        let dataSize = numSamples * 2
        var data = Data(capacity: 44 + dataSize)

        // RIFF header
        data.append(contentsOf: "RIFF".utf8)
        var chunkSize = UInt32(36 + dataSize)
        data.append(Data(bytes: &chunkSize, count: 4))
        data.append(contentsOf: "WAVE".utf8)

        // fmt chunk
        data.append(contentsOf: "fmt ".utf8)
        var subchunk1Size = UInt32(16)
        data.append(Data(bytes: &subchunk1Size, count: 4))
        var audioFormat = UInt16(1) // PCM
        data.append(Data(bytes: &audioFormat, count: 2))
        var numChannels = UInt16(1)
        data.append(Data(bytes: &numChannels, count: 2))
        var sRate = UInt32(sampleRate)
        data.append(Data(bytes: &sRate, count: 4))
        var bRate = UInt32(byteRate)
        data.append(Data(bytes: &bRate, count: 4))
        var blockAlign = UInt16(2)
        data.append(Data(bytes: &blockAlign, count: 2))
        var bitsPerSample = UInt16(16)
        data.append(Data(bytes: &bitsPerSample, count: 2))

        // data chunk
        data.append(contentsOf: "data".utf8)
        var dSize = UInt32(dataSize)
        data.append(Data(bytes: &dSize, count: 4))

        for i in 0..<numSamples {
            let t = Double(i) / Double(sampleRate)
            let rawSample = generator(t)
            let clamped = max(-0.95, min(0.95, rawSample))
            var val = Int16(clamped * 32767)
            data.append(Data(bytes: &val, count: 2))
        }
        return data
    }
}
