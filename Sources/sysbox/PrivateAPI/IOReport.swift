import CoreFoundation
import Foundation

// How to use IOReport, and which channels matter, was learned from macmon by
// vladkens (MIT) and Stats by exelban (MIT). See THIRD_PARTY.md.

/// How long a core or GPU spent in each of its performance states.
struct StateResidency: Equatable {
    struct State: Equatable {
        var name: String
        var time: Int64
    }

    var channel: String
    var states: [State]
}

/// Reads time-in-state counters through Apple's private IOReport library.
final class IOReportReader {
    private typealias Channel = CFDictionary

    private struct Library {
        typealias CopyChannels = @convention(c) (CFString, CFString, UInt64, UInt64, UInt64) -> Unmanaged<CFMutableDictionary>?
        typealias Subscribe = @convention(c) (
            UnsafeRawPointer?, CFMutableDictionary, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>, UInt64, CFTypeRef?
        ) -> Unmanaged<AnyObject>?
        typealias CreateSamples = @convention(c) (AnyObject, CFMutableDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
        typealias CreateDelta = @convention(c) (CFDictionary, CFDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
        typealias ChannelName = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
        typealias StateCount = @convention(c) (CFDictionary) -> Int32
        typealias StateName = @convention(c) (CFDictionary, Int32) -> Unmanaged<CFString>?
        typealias StateTime = @convention(c) (CFDictionary, Int32) -> Int64

        let copyChannels: CopyChannels
        let subscribe: Subscribe
        let createSamples: CreateSamples
        let createDelta: CreateDelta
        let channelName: ChannelName
        let stateCount: StateCount
        let stateName: StateName
        let stateTime: StateTime

        /// `nil` if a macOS update removed the library or any function sysbox needs.
        init?() {
            guard let library = dlopen("/usr/lib/libIOReport.dylib", RTLD_LAZY) else { return nil }
            func load<T>(_ name: String, as type: T.Type) -> T? {
                dlsym(library, "IOReport" + name).map { unsafeBitCast($0, to: type) }
            }
            guard let copyChannels = load("CopyChannelsInGroup", as: CopyChannels.self),
                  let subscribe = load("CreateSubscription", as: Subscribe.self),
                  let createSamples = load("CreateSamples", as: CreateSamples.self),
                  let createDelta = load("CreateSamplesDelta", as: CreateDelta.self),
                  let channelName = load("ChannelGetChannelName", as: ChannelName.self),
                  let stateCount = load("StateGetCount", as: StateCount.self),
                  let stateName = load("StateGetNameForIndex", as: StateName.self),
                  let stateTime = load("StateGetResidency", as: StateTime.self) else { return nil }
            self.copyChannels = copyChannels
            self.subscribe = subscribe
            self.createSamples = createSamples
            self.createDelta = createDelta
            self.channelName = channelName
            self.stateCount = stateCount
            self.stateName = stateName
            self.stateTime = stateTime
        }
    }

    private let library: Library
    private let subscription: AnyObject
    private let channels: CFMutableDictionary
    private var last: CFDictionary?

    init?(group: String, subgroup: String) {
        guard let library = Library(),
              let wanted = library.copyChannels(group as CFString, subgroup as CFString, 0, 0, 0)?.takeRetainedValue()
        else { return nil }
        var subscribed: Unmanaged<CFMutableDictionary>?
        let subscription = library.subscribe(nil, wanted, &subscribed, 0, nil)?.takeRetainedValue()
        guard let channels = subscribed?.takeRetainedValue(), let subscription else { return nil }
        self.library = library
        self.subscription = subscription
        self.channels = channels
    }

    /// Time in each state since the previous call. `nil` on the first call or on failure.
    /// Asking for one channel saves going through the others.
    func read(only wanted: String? = nil) -> [StateResidency]? {
        guard let sample = library.createSamples(subscription, channels, nil)?.takeRetainedValue() else {
            last = nil
            return nil
        }
        defer { last = sample }
        guard let last, let delta = library.createDelta(last, sample, nil)?.takeRetainedValue(),
              let items = (delta as NSDictionary)["IOReportChannels"] as? [CFDictionary] else { return nil }
        return items.compactMap { item in
            guard let name = library.channelName(item)?.takeUnretainedValue() as String?,
                  wanted == nil || name == wanted else { return nil }
            let states = (0..<max(library.stateCount(item), 0)).map { index in
                StateResidency.State(
                    name: library.stateName(item, index)?.takeUnretainedValue() as String? ?? "",
                    time: library.stateTime(item, index)
                )
            }
            return StateResidency(channel: name, states: states)
        }
    }

    func reset() { last = nil }
}
