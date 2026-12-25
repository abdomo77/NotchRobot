import AppKit
import Combine
import CryptoKit
import Security
import SwiftUI

/// Credentials stay in Keychain; only display metadata is persisted in the index.
final class CodexAccounts: ObservableObject {
    struct Account: Codable, Identifiable {
        let id: String
        let email: String
        let workspace: String
    }
    struct QuotaWindow: Decodable {
        let usedPercent: Double
        let windowDurationMins: Int?
        let resetsAt: Double?
    }
    struct ResetCredit: Decodable, Identifiable {
        let id: String
        let expiresAt: Double?
    }
    struct Usage: Decodable {
        var windows: [QuotaWindow]?
        var resetCount: Int?
        var resets: [ResetCredit]?
        var plan: String?
        var accountId: String?
        var error: String?
        var fetchedAt = Date()
        enum CodingKeys: String, CodingKey { case windows, resetCount, resets, plan, accountId, error }
    }
    @Published private(set) var accounts: [Account] = []
    @Published private(set) var current: Account?
    @Published private(set) var signingIn = false
    @Published var notice = ""
    @Published private(set) var usage: [String: Usage] = [:]
    @Published private(set) var loadingUsage: Set<String> = []
    private var usageProcesses: [String: Process] = [:]
    private var usageDirectories: [String: URL] = [:]
    private var usageQueue: [Account] = []
    private var usageTimer: Timer?
    var canSwitch: (() -> Bool)?
    private let service = "com.gendy.notchrobot.codex-accounts"
    private var login: Process?
    private var loginHome: URL?
    private var timeout: DispatchWorkItem?
    private let fm = FileManager.default
    private var home: URL {
        let path = ProcessInfo.processInfo.environment["CODEX_HOME"]
        return path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
    }
    private var index: URL { ClaudeStore.base.appendingPathComponent("codex-accounts.json") }
    private var auth: URL { home.appendingPathComponent("auth.json") }
    private var searchPath: String {
        let home = NSHomeDirectory()
        return ["/opt/homebrew/bin", "/usr/local/bin", home + "/.local/bin", home + "/.npm-global/bin",
                "/usr/bin", "/bin", ProcessInfo.processInfo.environment["PATH"] ?? ""].joined(separator: ":")
    }

    private func executable(_ name: String) -> String? {
        searchPath.split(separator: ":").map { String($0) + "/" + name }.first { fm.isExecutableFile(atPath: $0) }
    }

    init() {
        do {
            if fm.fileExists(atPath: index.path) { accounts = try JSONDecoder().decode([Account].self, from: Data(contentsOf: index)) }
        } catch { notice = tr("تعذر قراءة قائمة الحسابات المحفوظة.", "Could not read saved accounts.") }
        refresh()
    }
    func refresh() { current = (try? Data(contentsOf: auth)).flatMap { try? identity($0) } }
    var visibleAccounts: [Account] {
        if let current, !accounts.contains(where: { $0.id == current.id }) { return [current] + accounts }
        return accounts
    }
    /// بيانات تجريبية لصور المراجعة
    func preview(_ list: [Account], usage u: [String: Usage]) { accounts = list; current = list.first; usage = u }
    func startUsageUpdates() {
        guard !NotchModel.previewing else { return }
        refresh(); refreshUsage()
        usageTimer?.invalidate()
        usageTimer = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { [weak self] _ in self?.refreshUsage() }
    }
    func stopUsageUpdates() { usageTimer?.invalidate(); usageTimer = nil }
    func refreshUsage(force: Bool = false) {
        refresh()
        guard !signingIn, loadingUsage.isEmpty else { return }
        usageQueue = visibleAccounts.filter { force || usage[$0.id] == nil || Date().timeIntervalSince(usage[$0.id]!.fetchedAt) >= 110 }
        loadingUsage = Set(usageQueue.map(\.id))
        startNextUsage()
    }
    private func storedCredentials(_ account: Account) throws -> Data {
        if let data = try? Data(contentsOf: auth), (try? identity(data).id) == account.id { return data }
        var request = query(account.id)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
              try identity(data).id == account.id else { throw failure("signin") }
        return data
    }
    private func startNextUsage() {
        while usageProcesses.count < 2, !usageQueue.isEmpty {
            let account = usageQueue.removeFirst()
            let directory = fm.temporaryDirectory.appendingPathComponent("notchrobot-usage-" + UUID().uuidString, isDirectory: true)
            do {
                guard let node = executable("node"), let cli = executable("codex"),
                      let runtime = Bundle.main.resourceURL?.appendingPathComponent("runtime/codex-usage.mjs") else { throw failure("unavailable") }
                let credentials = try storedCredentials(account)
                try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                let isCurrent = current?.id == account.id
                let usageHome = isCurrent ? home : directory
                let cache = usageHome.appendingPathComponent("auth.json")
                if !isCurrent {
                    try credentials.write(to: cache, options: .atomic)
                    try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: cache.path)
                }
                let process = Process(), output = Pipe()
                process.executableURL = URL(fileURLWithPath: node)
                process.arguments = [runtime.path, cli]
                process.currentDirectoryURL = directory
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = searchPath; env["CODEX_HOME"] = usageHome.path
                for key in ["OPENAI_API_KEY", "CODEX_API_KEY", "CODEX_ACCESS_TOKEN"] { env.removeValue(forKey: key) }
                process.environment = env
                process.standardInput = FileHandle.nullDevice; process.standardOutput = output; process.standardError = FileHandle.nullDevice
                process.terminationHandler = { [weak self] child in
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    DispatchQueue.main.async {
                        guard let self, self.usageProcesses[account.id] === child else { return }
                        defer {
                            self.usageProcesses[account.id] = nil; self.usageDirectories[account.id] = nil
                            self.loadingUsage.remove(account.id); try? self.fm.removeItem(at: directory)
                            self.startNextUsage()
                        }
                        guard self.visibleAccounts.contains(where: { $0.id == account.id }) else { return }
                        var snapshot = (data.count < 64000 ? try? JSONDecoder().decode(Usage.self, from: data) : nil) ?? Usage(error: "unavailable")
                        if let reported = snapshot.accountId, reported != account.workspace { snapshot = Usage(error: "account") }
                        self.usage[account.id] = snapshot
                        // Preserve provider-refreshed inactive credentials without switching the global login.
                        if self.accounts.contains(where: { $0.id == account.id }),
                           let updated = try? Data(contentsOf: cache), updated != credentials,
                           (try? self.identity(updated).id) == account.id {
                            let status = SecItemUpdate(self.query(account.id) as CFDictionary, [kSecValueData as String: updated] as CFDictionary)
                            if status != errSecSuccess { self.notice = tr("تعذر حفظ تحديث تسجيل الدخول في Keychain.", "Could not save refreshed sign-in in Keychain.") }
                        }
                    }
                }
                usageProcesses[account.id] = process; usageDirectories[account.id] = directory
                try process.run()
            } catch {
                usageProcesses[account.id] = nil; usageDirectories[account.id] = nil
                loadingUsage.remove(account.id); usage[account.id] = Usage(error: "unavailable")
                try? fm.removeItem(at: directory)
            }
        }
    }
    private func failure(_ text: String) -> NSError { NSError(domain: "CodexAccounts", code: 1, userInfo: [NSLocalizedDescriptionKey: text]) }
    private func identity(_ data: Data) throws -> Account {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tokens = json["tokens"] as? [String: Any],
              let token = tokens["id_token"] as? String,
              let access = tokens["access_token"] as? String, !access.isEmpty,
              let refresh = tokens["refresh_token"] as? String, !refresh.isEmpty else {
            throw failure(tr("محتاج تسجيل دخول بحساب ChatGPT في Codex.", "Sign in to Codex with a ChatGPT account first."))
        }
        let pieces = token.split(separator: ".")
        guard pieces.count == 3 else { throw failure(tr("بيانات الحساب غير صالحة.", "Invalid account data.")) }
        var payload = String(pieces[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let decoded = Data(base64Encoded: payload),
              let claims = try JSONSerialization.jsonObject(with: decoded) as? [String: Any],
              let email = claims["email"] as? String, !email.isEmpty,
              let workspace = tokens["account_id"] as? String, !workspace.isEmpty else {
            throw failure(tr("تعذر تحديد الحساب ومساحة العمل.", "Could not identify the account and workspace."))
        }
        let id = SHA256.hash(data: Data((email + "\n" + workspace).utf8)).map { String(format: "%02x", $0) }.joined()
        return Account(id: id, email: email, workspace: workspace)
    }
    private func query(_ id: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: id]
    }
    private func save(_ data: Data) throws {
        let account = try identity(data)
        let values: [String: Any] = [kSecValueData as String: data]
        var status = SecItemUpdate(query(account.id) as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            var item = query(account.id)
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw failure(tr("تعذر حفظ الحساب في Keychain.", "Could not save the account in Keychain.")) }
        var updated = accounts
        updated.removeAll { $0.id == account.id }; updated.append(account)
        try fm.createDirectory(at: index.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(updated).write(to: index, options: .atomic)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: index.path)
        accounts = updated
    }
    func saveCurrent() {
        guard !signingIn, loadingUsage.isEmpty else { return }
        do {
            try requireFileStore()
            try save(Data(contentsOf: auth)); refresh()
            notice = tr("الحساب الحالي اتحفظ في Keychain.", "Current account saved in Keychain.")
            refreshUsage(force: true)
        } catch { notice = error.localizedDescription }
    }
    /// Never silently replace credentials when Codex is configured to use a different store.
    private func requireFileStore() throws {
        let config = home.appendingPathComponent("config.toml")
        if fm.fileExists(atPath: config.path) {
            let text = try String(contentsOf: config, encoding: .utf8)
            let pattern = #"(?m)^\s*cli_auth_credentials_store\s*=\s*["']([^"']+)["']"#
            let regex = try NSRegularExpression(pattern: pattern)
            let ns = text as NSString
            if let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)), ns.substring(with: match.range(at: 1)) != "file" {
                throw failure(tr("التبديل محتاج Codex يستخدم تخزين file. إعداد Keychain أو auto الحالي غير مدعوم هنا.", "Switching requires Codex file credential storage. The current keyring/auto setting is not supported here."))
            }
        }
    }
    func activate(_ account: Account) {
        guard !signingIn, loadingUsage.isEmpty else { return }
        guard canSwitch?() == true else {
            notice = tr("استنى مهام Codex الحالية تخلص قبل التبديل.", "Wait for current Codex tasks to finish before switching."); return
        }
        do {
            try requireFileStore()
            refresh()
            if current?.id == account.id {
                try save(Data(contentsOf: auth))
                notice = tr("ده الحساب الحالي بالفعل.", "This account is already active.")
                return
            }
            var request = query(account.id)
            request[kSecReturnData as String] = true
            request[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: CFTypeRef?
            guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
                  try identity(data).id == account.id else {
                throw failure(tr("تعذر قراءة الحساب من Keychain. ضيفه تاني.", "Could not read the account from Keychain. Add it again."))
            }
            // Capture refreshed tokens from the outgoing account before replacing its cache.
            if fm.fileExists(atPath: auth.path) { try save(Data(contentsOf: auth)) }
            try fm.createDirectory(at: home, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try data.write(to: auth, options: [.atomic, .completeFileProtection])
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: auth.path)
            refresh()
            notice = tr("تم التبديل. افتح جلسات Codex من جديد عشان تستخدم الحساب المختار.", "Switched. Reopen your Codex sessions to use the selected account.")
            refreshUsage(force: true)
        } catch { notice = error.localizedDescription }
    }
    func remove(_ account: Account) {
        guard !signingIn, loadingUsage.isEmpty else { return }
        do {
            let updated = accounts.filter { $0.id != account.id }
            try JSONEncoder().encode(updated).write(to: index, options: .atomic)
            let status = SecItemDelete(query(account.id) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                try JSONEncoder().encode(accounts).write(to: index, options: .atomic)
                throw failure(tr("تعذر حذف الحساب من Keychain.", "Could not remove the account from Keychain."))
            }
            accounts = updated
            usage[account.id] = nil
            notice = tr("اتشال من القائمة؛ تسجيل الدخول الحالي زي ما هو.", "Removed from the list; the current login is still active.")
        } catch { notice = error.localizedDescription }
    }
    func addAccount() {
        guard !signingIn, loadingUsage.isEmpty else { return }
        guard let cli = executable("codex") else { notice = tr("ثبّت Codex CLI الأول.", "Install Codex CLI first."); return }
        let directory = fm.temporaryDirectory.appendingPathComponent("notchrobot-login-" + UUID().uuidString, isDirectory: true)
        do {
            try requireFileStore()
            try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let process = Process()
            process.executableURL = URL(fileURLWithPath: cli)
            process.arguments = ["login", "-c", "cli_auth_credentials_store=\"file\""]
            var env = ProcessInfo.processInfo.environment
            env["CODEX_HOME"] = directory.path; env["PATH"] = searchPath
            // Use browser account login even if the launching shell has API credentials.
            for key in ["OPENAI_API_KEY", "CODEX_API_KEY", "CODEX_ACCESS_TOKEN"] { env.removeValue(forKey: key) }
            process.environment = env
            process.standardInput = FileHandle.nullDevice; process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
            process.terminationHandler = { [weak self] child in
                DispatchQueue.main.async {
                    guard let self, self.login === child else { try? FileManager.default.removeItem(at: directory); return }
                    self.timeout?.cancel(); self.timeout = nil
                    defer { self.login = nil; self.loginHome = nil; self.signingIn = false; try? self.fm.removeItem(at: directory) }
                    do {
                        guard child.terminationStatus == 0 else { throw self.failure(tr("تسجيل الدخول متمش. جرّب تاني.", "Sign-in did not complete. Try again.")) }
                        try self.save(Data(contentsOf: directory.appendingPathComponent("auth.json")))
                        self.notice = tr("الحساب اتضاف. اضغط عليه للتبديل.", "Account added. Select it to switch.")
                        DispatchQueue.main.async { self.refreshUsage(force: true) }
                    } catch { self.notice = error.localizedDescription }
                }
            }
            login = process; loginHome = directory; signingIn = true
            try process.run()
            notice = tr("كمّل تسجيل الدخول في المتصفح بالحساب المطلوب.", "Complete sign-in in your browser with the account you want.")
            let deadline = DispatchWorkItem { [weak self] in self?.cancelLogin() }
            timeout = deadline; DispatchQueue.main.asyncAfter(deadline: .now() + 300, execute: deadline)
        } catch {
            login = nil; loginHome = nil; signingIn = false; try? fm.removeItem(at: directory); notice = error.localizedDescription
        }
    }
    func cancelLogin() {
        timeout?.cancel(); timeout = nil
        // The termination handler cleans up only after the child has stopped writing.
        login?.terminate()
        notice = tr("جاري إلغاء تسجيل الدخول…", "Cancelling sign-in…")
    }
    func shutdown() {
        stopUsageUpdates(); usageQueue = []
        for process in usageProcesses.values {
            process.terminationHandler = nil
            if process.isRunning { process.terminate(); process.waitUntilExit() }
        }
        for directory in usageDirectories.values { try? fm.removeItem(at: directory) }
        usageProcesses = [:]; usageDirectories = [:]; loadingUsage = []
        timeout?.cancel()
        login?.terminationHandler = nil
        if let login, login.isRunning { login.terminate(); login.waitUntilExit() }
        if let loginHome { try? fm.removeItem(at: loginHome) }
        login = nil; loginHome = nil
    }
}

struct AccountsTab: View {
    let codex: CodexAccounts

    var body: some View {
        CodexAccountsTab(store: codex)
            // الصفحة دي بتبدأ من .leading، فبتاخد اتجاه اللغة الحقيقي
            .environment(\.layoutDirection, Lang.current == .ar ? .rightToLeft : .leftToRight)
            .buttonStyle(SmallButton())
    }
}

struct CodexAccountsTab: View {
    @ObservedObject var store: CodexAccounts
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(tr("حسابات Codex", "Codex accounts"), systemImage: "person.crop.circle")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button { store.refreshUsage(force: true) } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(.plain)
                    .help(tr("تحديث استخدام كل الحسابات", "Refresh usage for all accounts"))
                    .disabled(!store.loadingUsage.isEmpty || store.signingIn)
            }
            Text(store.current.map { tr("الحالي: ", "Current: ") + $0.email } ?? tr("مفيش حساب Codex بتخزين file", "No Codex account in file storage"))
                .font(.system(size: 10)).foregroundStyle(Theme.secondary).lineLimit(1)
            ScrollView {
                VStack(spacing: 5) {
                    if store.visibleAccounts.isEmpty {
                        Text(tr("احفظ حسابك الحالي أو ضيف حساب من المتصفح.", "Save your current account or add one from your browser."))
                            .font(.system(size: 11)).foregroundStyle(Theme.secondary).padding(.vertical, 12)
                    }
                    ForEach(store.visibleAccounts) { account in
                        VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Button { store.activate(account) } label: {
                                HStack {
                                    Image(systemName: store.current?.id == account.id ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(codexBlue)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(account.email).font(.system(size: 11, weight: .medium)).lineLimit(1)
                                        Text(String(account.workspace.prefix(16))).font(.system(size: 9)).foregroundStyle(Theme.secondary)
                                    }
                                    Spacer()
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .disabled(!store.loadingUsage.isEmpty || store.signingIn)
                            if store.accounts.contains(where: { $0.id == account.id }) {
                            Button { store.remove(account) } label: { Image(systemName: "minus.circle") }
                                .buttonStyle(.plain).foregroundStyle(Theme.secondary)
                                .help(tr("إزالة الحساب المحفوظ", "Remove saved account"))
                                .disabled(!store.loadingUsage.isEmpty || store.signingIn)
                            }
                        }
                        CodexAccountUsageView(usage: store.usage[account.id], loading: store.loadingUsage.contains(account.id))
                        }.padding(12).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                    }
                }
            }.frame(maxHeight: .infinity)
            HStack {
                Button(tr("احفظ الحالي", "Save current")) { store.saveCurrent() }
                    .disabled(store.signingIn || !store.loadingUsage.isEmpty)
                Button(tr("ضيف حساب", "Add account")) { store.addAccount() }
                    .disabled(store.signingIn || !store.loadingUsage.isEmpty)
                if store.signingIn {
                    ProgressView().controlSize(.small)
                    Button(tr("إلغاء", "Cancel")) { store.cancelLogin() }
                }
            }.controlSize(.small)
            Text(store.notice.isEmpty ? tr("التبديل للجلسات الجديدة. الحسابات محفوظة في macOS Keychain.", "Switch applies to new sessions. Accounts are saved in macOS Keychain.") : store.notice)
                .font(.system(size: 10)).foregroundStyle(Theme.secondary).lineLimit(3)
        }.onAppear { store.startUsageUpdates() }
            .onDisappear { store.stopUsageUpdates() }
    }
}


private struct CodexAccountUsageView: View {
    let usage: CodexAccounts.Usage?
    let loading: Bool
    @State private var showResets = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if loading {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    Text(tr("جاري تحديث الاستخدام…", "Refreshing usage…"))
                }.font(.system(size: 9)).foregroundStyle(Theme.secondary)
            }
            if let usage, usage.error == nil {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 5) {
                        quota(usage.windows?.first { $0.windowDurationMins == 300 }, title: tr("٥ ساعات", "5 hours"), now: context.date)
                        quota(usage.windows?.first { $0.windowDurationMins == 10080 }, title: tr("الأسبوع", "Weekly"), now: context.date)
                        ForEach(Array((usage.windows ?? []).enumerated()), id: \.offset) { _, window in
                            if window.windowDurationMins != 300 && window.windowDurationMins != 10080 {
                                quota(window, title: window.windowDurationMins.map { tr("\($0) دقيقة", "\($0) min") } ?? tr("حد إضافي", "Additional limit"), now: context.date)
                            }
                        }
                        HStack {
                            Button { showResets.toggle() } label: {
                                Label(usage.resetCount.map { tr("ريست بانك: \($0)", "Reset bank: \($0)") } ?? tr("ريست بانك: غير متاح", "Reset bank: unavailable"), systemImage: "arrow.counterclockwise.circle")
                            }.buttonStyle(.plain).foregroundStyle(codexBlue)
                            Spacer()
                            if let plan = usage.plan { Text(plan.capitalized).foregroundStyle(Theme.secondary) }
                        }.font(.system(size: 10))
                        if let expiry = usage.resets?.compactMap(\.expiresAt).min() {
                            Text(tr("أقرب انتهاء: ", "Next expiry: ") + dateText(expiry) + " · " + remaining(expiry, now: context.date))
                                .font(.system(size: 9)).foregroundStyle(Theme.secondary).lineLimit(2)
                        }
                        if showResets { resetDetails(usage, now: context.date) }
                        Text(tr("آخر تحديث: ", "Updated: ") + usage.fetchedAt.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 8)).foregroundStyle(Theme.secondary)
                    }
                }
            } else if !loading {
                Text(usage?.error == "signin" ? tr("تعذر جلب الاستخدام؛ جرّب تسجيل دخول الحساب من جديد.", "Could not fetch usage; try signing in again.") : tr("الاستخدام غير متاح. اضغط تحديث للمحاولة.", "Usage unavailable. Refresh to retry."))
                    .font(.system(size: 10)).foregroundStyle(Theme.secondary)
            }
        }
    }
    private func dateText(_ timestamp: Double) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: Lang.current == .ar ? "ar_EG" : "en_US")
        formatter.dateStyle = .short; formatter.timeStyle = .short
        return formatter.string(from: Date(timeIntervalSince1970: timestamp))
    }
    private func remaining(_ timestamp: Double, now: Date) -> String {
        let seconds = timestamp - now.timeIntervalSince1970
        guard seconds > 0 else { return tr("الموعد عدى؛ حدّث البيانات", "Time reached; refresh usage") }
        let minutes = max(1, Int(ceil(seconds / 60)))
        let days = minutes / 1440, hours = (minutes % 1440) / 60, mins = minutes % 60
        if days > 0 { return tr("باقي \(days) يوم و\(hours) ساعة", "\(days)d \(hours)h left") }
        if hours > 0 { return tr("باقي \(hours) ساعة و\(mins) دقيقة", "\(hours)h \(mins)m left") }
        return tr("باقي \(minutes) دقيقة", "\(minutes)m left")
    }
    private func quota(_ window: CodexAccounts.QuotaWindow?, title: String, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(window.map { tr("\(Int($0.usedPercent.rounded()))٪ مستخدم", "\(Int($0.usedPercent.rounded()))% used") } ?? tr("غير متاح", "Unavailable"))
            }.font(.system(size: 10))
            if let window {
                ProgressView(value: min(100, max(0, window.usedPercent)), total: 100)
                    .tint(window.usedPercent >= 90 ? .orange : codexBlue)
                if let reset = window.resetsAt {
                    Text(tr("يتجدد: ", "Resets: ") + dateText(reset) + " · " + remaining(reset, now: now))
                        .font(.system(size: 9)).foregroundStyle(Theme.secondary).lineLimit(2)
                } else {
                    Text(tr("معاد التجديد غير متاح", "Reset time unavailable")).font(.system(size: 9)).foregroundStyle(Theme.secondary)
                }
            }
        }
    }
    private func resetDetails(_ usage: CodexAccounts.Usage, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(usage.resetCount.map { tr("ريست بانك: \($0) متاح", "Reset bank: \($0) available") } ?? tr("ريست بانك: غير متاح", "Reset bank unavailable"))
                .font(.system(size: 13, weight: .semibold))
            if let credits = usage.resets, !credits.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(credits.enumerated()), id: \.element.id) { index, credit in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(tr("ريست \(index + 1)", "Reset \(index + 1)")).font(.system(size: 11, weight: .medium))
                                Text(credit.expiresAt.map { tr("ينتهي: ", "Expires: ") + dateText($0) + " · " + remaining($0, now: now) } ?? tr("بدون تاريخ انتهاء", "No expiry date"))
                                    .font(.system(size: 10)).foregroundStyle(Theme.secondary)
                            }
                        }
                    }
                }.frame(maxHeight: 220)
                if credits.count < (usage.resetCount ?? 0) {
                    Text(tr("Codex رجّع تفاصيل جزء من الريستات بس؛ العدد الإجمالي فوق.", "Codex returned details for only some resets; the total is shown above."))
                        .font(.system(size: 10)).foregroundStyle(Theme.secondary)
                }
            } else {
                Text(usage.resetCount == 0 ? tr("مفيش ريستات متاحة.", "No resets available.") : tr("تفاصيل الصلاحية غير متاحة من Codex.", "Expiry details are unavailable from Codex."))
                    .font(.system(size: 11)).foregroundStyle(Theme.secondary)
            }
        }.padding(16).frame(width: 310)
            .environment(\.colorScheme, .dark)
            .environment(\.layoutDirection, Lang.current == .ar ? .rightToLeft : .leftToRight)
    }
}
