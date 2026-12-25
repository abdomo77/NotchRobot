import SwiftUI

// صفحات الإعدادات: كل صفحة مجموعات، وكل سطر اسمه من ناحية القراية والتحكم في الناحية التانية

struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .trailing, spacing: 10) { content() }.padding(.bottom, 4)
        }
    }
}

struct SettingsGroup<Content: View>: View {
    var title: String? = nil
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            if let title {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondary).padding(.horizontal, 12)
            }
            VStack(spacing: 0) { content() }
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
        }
    }
}

struct SettingRow<Control: View>: View {
    let title: String
    var note: String? = nil
    var bad = false
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(spacing: 12) {
            control()
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                if let note {
                    Text(note).font(.system(size: 10.5)).foregroundStyle(bad ? Theme.red : Theme.secondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .frame(minHeight: 34)
    }
}

/// سويتش iOS
struct Switch: View {
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            Capsule()
                .fill(isOn ? Theme.green : Theme.track)
                .frame(width: 34, height: 20)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white).frame(width: 16, height: 16).padding(2)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedDirection()
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isOn)
        .accessibilityValue(isOn ? tr("شغّال", "On") : tr("مقفول", "Off"))
    }
}

/// الزرار الصغير الموحد في الإعدادات والحسابات
struct SmallButton: ButtonStyle {
    var tint: Color = .white
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(enabled ? tint : Theme.tertiary)
            .lineLimit(1)
            .padding(.horizontal, 11).frame(height: 24)
            .background(Capsule().fill(configuration.isPressed ? Theme.selected : Theme.fill))
            .contentShape(Capsule())
    }
}

// MARK: - عام

struct GeneralTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        SettingsPage {
            SettingsGroup {
                SettingRow(title: tr("يفتح مع تشغيل الماك", "Open at login")) {
                    Switch(isOn: Binding(get: { m.launchAtLogin }, set: { m.launchAtLogin = $0 }))
                }
                SettingRow(title: tr("الماك يفضل صاحي والمساعد شغال", "Keep the Mac awake while assistants work"),
                           note: awakeNote, bad: m.keepAwake.failed) {
                    Switch(isOn: Binding(get: { m.keepAwake.enabled }, set: { m.keepAwake.enabled = $0 }))
                }
                .help(tr("بيمنع نوم الجهاز والشاشة والقفل التلقائي أثناء شغل جلسات Claude أو Codex. بيرجع السلوك الطبيعي لما الشغل يخلص أو يستنى ردك.",
                         "Prevents idle system and display sleep and automatic locking while a Claude or Codex session is working. Normal behavior resumes when work finishes or waits for input."))
                SettingRow(title: tr("اللغة", "Language")) {
                    Chips(items: [Lang.en, .ar], selected: m.lang, title: { $0 == .en ? "English" : "العربي" }) { m.lang = $0 }
                }
            }
            SettingsGroup(title: tr("متابعة المساعدين", "Assistants to follow")) {
                integration("Claude Code", enabled: m.claude.claudeEnabled, installed: m.claude.hooksInstalled,
                            setup: tr("شغّل ./install-hooks.sh الأول", "Run ./install-hooks.sh first")) { m.claude.setClaudeEnabled($0) }
                integration("Codex", enabled: m.claude.codexEnabled, installed: m.claude.codexHooksInstalled,
                            setup: tr("شغّل ./install-codex-hooks.sh ووثّق الـ hooks من /hooks", "Run ./install-codex-hooks.sh, then trust its hooks with /hooks")) { m.claude.setCodexEnabled($0) }
            }
            SettingsGroup(title: tr("التحديثات", "Updates")) {
                SettingRow(title: tr("يحدّث نفسه لوحده", "Update automatically")) {
                    Switch(isOn: Binding(get: { m.updates.auto }, set: { m.updates.auto = $0 }))
                }
                SettingRow(title: tr("الإصدار \(UpdateStore.current)", "Version \(UpdateStore.current)")) {
                    if let v = m.updates.latest { updateButton(v) }
                }
            }
            HStack(spacing: 8) {
                Button(tr("قفل دوت", "Quit Dot")) { NSApp.terminate(nil) }.buttonStyle(SmallButton(tint: Theme.red))
                Spacer(minLength: 0)
                Button(tr("اعرض الترحيب تاني", "Show the welcome again")) { m.startOnboarding() }.buttonStyle(SmallButton())
            }
        }
    }

    private var awakeNote: String? {
        guard m.keepAwake.enabled else { return nil }
        if m.keepAwake.failed { return tr("تعذّر منع النوم. اقفل الاختيار وافتحه تاني", "Could not keep the Mac awake. Turn this off and on to retry") }
        return m.keepAwake.active ? tr("الجهاز صاحي طول ما الجلسة شغالة", "Awake while a session is working")
                                  : tr("مستني جلسة شغالة، والنوم الطبيعي متاح", "Waiting for a working session; normal sleep is allowed")
    }

    private func integration(_ title: String, enabled: Bool, installed: Bool, setup: String,
                             set: @escaping (Bool) -> Void) -> some View {
        SettingRow(title: title, note: installed ? nil : setup) {
            Switch(isOn: Binding(get: { installed && enabled }, set: set))
                .disabled(!installed).opacity(installed ? 1 : 0.4)
        }
    }

    @ViewBuilder private func updateButton(_ v: String) -> some View {
        switch m.updates.phase {
        case let .downloading(f):
            HStack(spacing: 5) {
                ProgressRing(progress: f, color: Theme.blue)
                Text(tr("بينزّل v\(v)", "Downloading v\(v)"))
            }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.blue)
        case .ready:
            Text(tr("بيتسطّب…", "Installing…")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.blue)
        case .idle, .failed:
            Button(tr("حدّث لـ v\(v)", "Update to v\(v)")) { m.updates.install() }
                .buttonStyle(SmallButton(tint: Theme.blue))
                .help(tr("بينزّله من GitHub ويركّبه مكان النسخة دي ويفتحه تاني", "Downloads it from GitHub, replaces this copy, and reopens"))
        }
    }
}

// MARK: - الصوت والنداء

struct VoiceTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        SettingsPage {
            live
            fathy
        }
    }

    /// المحادثة الصوتية (Gemini Live): المفتاح بيتلصق بزرار لأن النوتش مبياخدش كيبورد
    private var live: some View {
        let l = m.live
        return SettingsGroup(title: tr("كلّم دوت (Gemini Live)", "Talk to Dot (Gemini Live)")) {
            SettingRow(title: tr("المحادثة", "Conversation"),
                       note: tr("صوتك بيروح لـ Google والجلسة شغالة", "Your voice goes to Google while it's on")) {
                Switch(isOn: Binding(get: { l.active }, set: { _ in l.toggle() }))
                KeyCaps(keys: Hotkeys.liveKeys)
            }
            SettingRow(title: tr("سكّته وهو بيتكلم", "Cut Dot off"),
                       note: tr("أو اتكلم عادي وهو هيسكت", "Or just start talking")) {
                KeyCaps(keys: Hotkeys.hushKeys)
            }
            SettingRow(title: tr("وقّف الفيديو والأغاني وإحنا بنتكلم", "Pause media while we talk"),
                       note: tr("بيكمّل لوحده لما المحادثة تقفل", "Resumes when the conversation ends")) {
                Switch(isOn: Binding(get: { MediaStore.pausesForLive }, set: { MediaStore.pausesForLive = $0; l.objectWillChange.send() }))
            }
            if l.active {
                SettingRow(title: tr("يشوف الشاشة معاك طول الوقت", "Watch the screen continuously"),
                           note: tr("صورة كل ثانية لـ Google، بتاكل الحصة المجانية بسرعة", "One picture per second to Google; uses the free quota fast")) {
                    Switch(isOn: Binding(get: { l.sharing }, set: { l.setSharing($0) }))
                }
            }
            SettingRow(title: tr("ناديه بصوتك", "Wake by voice"), note: wakeNote.text, bad: wakeNote.bad) {
                Switch(isOn: Binding(get: { WakeWord.enabled }, set: { m.wake.setEnabled($0) }))
            }
            .help(tr("المايك بيسمع كلمة النداء بس، على الجهاز نفسه، ومفيش حاجة بتتبعت لحد قبلها. اللمبة البرتقاني بتاعة المايك هتفضل منوّرة",
                     "The mic listens for the wake word only, on this Mac; nothing is sent anywhere before it. The orange mic light stays on"))
            if WakeWord.enabled, #available(macOS 14.0, *) {
                SettingRow(title: tr("يسمع النداء والفيديو شغّال (تجريبي)", "Hear me over video (experimental)"),
                           note: tr("ممكن يغيّر صوت الفيديو شوية", "May change how the video sounds")) {
                    Switch(isOn: Binding(get: { WakeWord.echoCancel }, set: { m.wake.setEchoCancel($0) }))
                }
            }
            SettingRow(title: tr("أسلوب الكلام", "Speaking style"),
                       note: l.active ? tr("بيتغير من الجلسة الجاية، أو قوله «حوّل لجارفيس»", "Applies next session, or say «switch to Jarvis»")
                                      : tr("تقدر تقوله «حوّل لجارفيس» وهو شغال", "You can say «switch to Jarvis» mid-session")) {
                Chips(items: LivePersona.allCases, selected: LivePersona.current,
                      title: { $0 == .dot ? tr("دوت المصري", "Egyptian Dot") : tr("جارفيس الرسمي", "Formal Jarvis") }) {
                    LivePersona.current = $0
                    l.objectWillChange.send()
                }
            }
            SettingRow(title: tr("مفتاح Gemini", "Gemini key"),
                       note: l.hasKey ? tr("محفوظ في Keychain", "Saved in Keychain") : tr("انسخ المفتاح وبعدين الصقه من هنا", "Copy your key, then paste it here")) {
                Button(l.hasKey ? tr("امسح المفتاح", "Remove key") : tr("الصق المفتاح", "Paste key")) {
                    l.hasKey ? l.forgetKey() : m.pasteLiveKey()
                }
                .buttonStyle(SmallButton(tint: l.hasKey ? .white : Theme.blue))
            }
            if !LiveStore.memory.isEmpty || !LiveHistory.entries.isEmpty {
                SettingRow(title: tr("الذاكرة", "Memory"),
                           note: tr("\(LiveStore.memory.count) معلومة، وآخر كلام بينكم لمدة 12 ساعة", "\(LiveStore.memory.count) facts, plus your recent conversation for 12 hours")) {
                    Button(tr("امسح الذاكرة", "Clear memory")) {
                        LiveStore.memory = []; LiveHistory.clear(); l.objectWillChange.send()
                    }
                    .buttonStyle(SmallButton())
                }
                .help(LiveStore.memory.joined(separator: "\n"))
            }
            if !LiveWatches.shared.list.isEmpty {
                SettingRow(title: tr("بيراقبلك", "Watching for you"),
                           note: LiveWatches.shared.list.map(\.describe).joined(separator: "\n")) { EmptyView() }
            }
        }
    }

    private var wakeNote: (text: String, bad: Bool) {
        if case .unavailable(let why) = m.wake.status, WakeWord.enabled { return (why, true) }
        return (tr("قول «Jarvis» أو «Dot»", "Say «Jarvis» or «Dot»"), false)
    }

    /// فتحي (الجسر الصوتي لـ Instinct): مقفول = الميكروفون متساب خالص
    private var fathy: some View {
        let f = m.fathy
        return SettingsGroup(title: tr("فتحي (Instinct)", "Fathy (Instinct)")) {
            SettingRow(title: tr("شغّل فتحي", "Run Fathy"), note: fathyNote, bad: f.phase == .partial || f.phase == .missing) {
                Switch(isOn: Binding(get: { f.isOn }, set: { _ in f.toggle() }))
            }
            .help(tr("بيشغّل فتحي: ردود Instinct بتشتغل على طول، وRight Command مطوّل بيبعت فويس لـ Instinct. القفل بيوقف كله",
                     "Runs Fathy: Instinct's replies play right away and holding Right Command sends a voice note. Off stops everything"))
            if f.isOn {
                SettingRow(title: tr("المايك يسمعني «يا فتحي»", "Mic listens for «يا فتحي»")) {
                    Switch(isOn: Binding(get: { f.listening }, set: { f.setListening($0) }))
                }
                .help(tr("مقفول = المايك مش شغّال خالص، بس ردود Instinct وRight Command مطوّل لسه شغّالين",
                         "Off = the mic is fully closed; Instinct's replies and holding Right Command still work"))
            }
        }
    }

    private var fathyNote: String {
        let f = m.fathy
        switch f.phase {
        case .starting: return tr("بيشغّل الجسر والميكروفون…", "Starting the bridge and microphone…")
        case .stopping: return tr("بيقفل…", "Stopping…")
        case .on: return f.listening
            ? tr("قول «يا فتحي» أو اضغط Right Command مطوّل", "Say «يا فتحي» or hold Right Command")
            : tr("المايك مقفول. Right Command مطوّل بيبعت، وردود Instinct بتشتغل", "Mic off. Hold Right Command to send; Instinct's replies still play")
        case .partial: return tr("جزء بس شغّال (شوف fathy/data/logs). دوس تاني للقفل", "Only partly running (see fathy/data/logs). Tap to stop")
        case .missing: return tr("مش لاقي fathy/scripts/fathyctl.sh", "fathy/scripts/fathyctl.sh not found")
        case .off: return tr("ردود Instinct بصوت، وRight Command مطوّل بيبعتله", "Plays Instinct's replies; hold Right Command to send")
        }
    }
}

// MARK: - التنبيهات

struct SoundsTab: View {
    @ObservedObject var m: NotchModel

    var body: some View {
        SettingsPage {
            SettingsGroup {
                SettingRow(title: tr("الأصوات", "Sounds")) { Switch(isOn: $m.soundsOn) }
            }
            if m.soundsOn {
                SettingsGroup(title: tr("تنبيهات المساعدين", "Assistant alerts")) {
                    ForEach(SoundEvent.allCases, id: \.self) { e in
                        SettingRow(title: e.title) { picker(e) }
                    }
                }
                SettingsGroup(title: tr("صوت دوت", "Dot's voice")) {
                    SettingRow(title: tr("ضحكته وحركاته", "Giggles and movement")) { Switch(isOn: $m.botSoundsOn) }
                    if m.botSoundsOn {
                        SettingRow(title: tr("اسمعه", "Listen")) {
                            Button(tr("الحركة", "Movement")) { BotSoundPlayer.shared.playMicroMovement(rateLimit: 0) }
                                .buttonStyle(SmallButton())
                            Button(tr("الضحكة", "Giggle")) { BotSoundPlayer.shared.playRandomChuckle() }
                                .buttonStyle(SmallButton())
                        }
                    }
                }
            }
        }
    }

    /// دوسة = الصوت اللي بعده (وبيشغّله عشان تسمعه)
    private func picker(_ e: SoundEvent) -> some View {
        let cur = m.sound(e)
        return Button {
            let all = SoundEvent.choices
            m.setSound(e, all[((all.firstIndex(of: cur) ?? -1) + 1) % all.count])
        } label: {
            HStack(spacing: 5) {
                Image(systemName: cur.isEmpty ? "speaker.slash.fill" : "speaker.wave.2.fill")
                Text(cur.isEmpty ? tr("من غير", "None") : cur)
            }
        }
        .buttonStyle(SmallButton(tint: cur.isEmpty ? Theme.secondary : .white))
        .help(tr("دوس عشان تغيّر الصوت", "Click to change the sound"))
    }
}
