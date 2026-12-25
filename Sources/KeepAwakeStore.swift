import Combine
import Foundation
import IOKit.pwr_mgt

/// Prevents idle sleep and automatic display sleep while an agent is working.
final class KeepAwakeStore: ObservableObject {
    @Published var enabled = UserDefaults.standard.bool(forKey: "keepAwakeWhileWorking") {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "keepAwakeWhileWorking")
            reconcile()
        }
    }
    @Published private(set) var active = false
    @Published private(set) var failed = false

    private var working = false
    private var assertions: [IOPMAssertionID] = []
    private var activityAssertion: IOPMAssertionID = 0
    private var activityTimer: Timer?

    func update(working: Bool) {
        self.working = working
        reconcile()
    }

    private func reconcile() {
        guard enabled && working else { stop(); return }
        guard assertions.isEmpty else { return }

        let types = [
            kIOPMAssertionTypePreventUserIdleSystemSleep,
            kIOPMAssertionTypePreventUserIdleDisplaySleep
        ]
        var created: [IOPMAssertionID] = []

        for type in types {
            var id: IOPMAssertionID = 0
            let result = IOPMAssertionCreateWithName(
                type as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "NotchRobot: active Claude or Codex work" as CFString,
                &id)
            guard result == kIOReturnSuccess else {
                created.forEach { IOPMAssertionRelease($0) }
                failed = true
                active = false
                return
            }
            created.append(id)
        }

        assertions = created
        active = true
        failed = !declareUserActivity()
        activityTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.declareUserActivity() { self.failed = false }
            else { self.failed = true }
        }
    }

    /// Keeps the system's idle and automatic-lock timers reset while agent work is active.
    private func declareUserActivity() -> Bool {
        var id = activityAssertion
        let result = IOPMAssertionDeclareUserActivity(
            "NotchRobot: active Claude or Codex work" as CFString,
            kIOPMUserActiveLocal,
            &id)
        guard result == kIOReturnSuccess else { return false }
        activityAssertion = id
        return true
    }

    func stop() {
        activityTimer?.invalidate()
        activityTimer = nil
        if activityAssertion != 0 { IOPMAssertionRelease(activityAssertion) }
        activityAssertion = 0
        assertions.forEach { IOPMAssertionRelease($0) }
        assertions.removeAll()
        active = false
        failed = false
    }

    deinit {
        activityTimer?.invalidate()
        if activityAssertion != 0 { IOPMAssertionRelease(activityAssertion) }
        assertions.forEach { IOPMAssertionRelease($0) }
    }
}
