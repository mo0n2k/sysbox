/// The one place where modules are registered, in display order.
@MainActor
enum ModuleRegistry {
    static func makeAll() -> [any StatModule] {
        [
            CPUModule(),
            GPUModule(),
            RAMModule(),
            TemperatureModule(),
            BatteryModule(),
            NetworkModule(),
            StorageModule(),
            PowerModule(),
            SystemModule(),
            ProcessesModule(),
        ]
    }
}
