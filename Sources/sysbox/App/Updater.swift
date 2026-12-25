import AppKit
import Sparkle

/// Looks for new releases about once a day and installs them when the user says so.
/// Sparkle checks each update against the public key in Info.plist before it touches it.
@MainActor
final class Updater: NSObject, @preconcurrency SPUStandardUserDriverDelegate {
    private var controller: SPUStandardUpdaterController?
    /// The version that waits for the user, found by an automatic check.
    private(set) var waitingVersion: String? {
        didSet { if waitingVersion != oldValue { onChange?() } }
    }
    var onChange: (() -> Void)?

    /// `nil` when this isn't the packaged app, such as in tests.
    init?(bundle: Bundle = .main) {
        guard bundle.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: !AppLocation.isTemporary, updaterDelegate: nil, userDriverDelegate: self)
    }

    var checksAutomatically: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    var canCheck: Bool { controller?.updater.canCheckForUpdates ?? false }

    /// Also brings forward an update that was found earlier.
    func check() { controller?.checkForUpdates(nil) }

    // MARK: No window pops up by itself; the menu bar icon and the menu show the update.

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { waitingVersion = update.displayVersionString }
    }

    func standardUserDriverWillFinishUpdateSession() { waitingVersion = nil }
}
