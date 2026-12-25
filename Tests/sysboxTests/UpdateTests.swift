import ServiceManagement
import Sparkle
import Testing
@testable import sysbox

/// The whole way of an update is tested by scripts/test-update.py.
@Suite struct UpdateTests {
    @Test(arguments: [("1.0.0", "1.0.1"), ("1.0.9", "1.0.10"), ("1.9.0", "1.10.0"), ("1.2.3", "2.0.0")])
    func laterVersionsCountAsNewer(old: String, new: String) {
        let compare = SUStandardVersionComparator.default.compareVersion
        #expect(compare(old, new) == .orderedAscending)
        #expect(compare(new, old) == .orderedDescending)
        #expect(compare(new, new) == .orderedSame)
    }

    @MainActor
    @Test func thereIsNoUpdaterOutsideTheApp() { #expect(Updater() == nil) }

    @MainActor
    @Test func theLoginItemShowsTheRealState() {
        #expect(LoginItem.State(.enabled) == .on)
        #expect(LoginItem.State(.requiresApproval) == .needsApproval)
        #expect(LoginItem.State(.notRegistered) == .off)
        #expect(LoginItem.State(.notFound) == .off)
    }
}
