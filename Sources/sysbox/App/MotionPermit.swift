import AppKit

/// Whether anything may move at all: not in Low Power Mode, with Reduce Motion on,
/// or while the screen is locked.
@MainActor
final class MotionPermit: NSObject {
    var onChange: (() -> Void)?
    private var isLocked = false

    var isGiven: Bool {
        Self.isGiven(
            isLocked: isLocked, isLowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            reducesMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
    }

    nonisolated static func isGiven(isLocked: Bool, isLowPower: Bool, reducesMotion: Bool) -> Bool { !isLocked && !isLowPower && !reducesMotion }

    override init() {
        super.init()
        let lock = DistributedNotificationCenter.default()
        lock.addObserver(self, selector: #selector(locked), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        lock.addObserver(self, selector: #selector(unlocked), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(changed), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
        // May come on any thread.
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.changed() }
        }
    }

    @objc private func locked() { set(true) }
    @objc private func unlocked() { set(false) }
    @objc private func changed() { onChange?() }

    private func set(_ locked: Bool) {
        isLocked = locked
        onChange?()
    }
}
