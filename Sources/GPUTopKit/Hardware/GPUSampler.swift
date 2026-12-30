import Foundation

/// Takes snapshots of the GPU and the processes that use it.
final class GPUSampler {
  let machine: Machine

  private let accelerator: RegistryEntry
  private let clockTable: GPUClockTable
  private let performanceReport = GPUPerformanceReport()
  private let processSampler: GPUProcessSampler
  private let thermalSensors = ThermalSensors()

  /// Stands still while the Mac sleeps, like the GPU.
  private let clock = SuspendingClock()
  private var previousSampleTime: SuspendingClock.Instant?

  /// Creates a sampler, or returns `nil` if the Mac has no Apple Silicon GPU.
  init?() {
    guard let accelerator = RegistryEntry.service(ofClass: "AGXAccelerator") else { return nil }
    self.accelerator = accelerator
    clockTable = GPUClockTable()
    processSampler = GPUProcessSampler(accelerator: accelerator)
    machine = Machine(
      chipName: accelerator.property("model") ?? "Apple GPU",
      gpuCoreCount: accelerator.property("gpu-core-count"),
      memorySize: ProcessInfo.processInfo.physicalMemory,
      systemVersion: Self.systemVersion,
      maximumClockSpeed: clockTable.maximum)
    _ = sample()  // Most counters only ever grow, so the first snapshot needs a starting point.
  }

  /// Measures what happened since the previous call.
  func sample() -> GPUSnapshot {
    let now = clock.now
    let elapsedTime = previousSampleTime.map { now - $0 }
    previousSampleTime = now

    var snapshot = GPUSnapshot()
    snapshot.interval = elapsedTime ?? .zero
    addDriverStatistics(to: &snapshot)
    addPerformance(to: &snapshot)
    addTemperatures(to: &snapshot)
    (snapshot.processes, snapshot.unconnectedParents) = processSampler.sample(
      elapsedTime: elapsedTime)
    return snapshot
  }

  private func addDriverStatistics(to snapshot: inout GPUSnapshot) {
    let statistics: [String: Any] = accelerator.property("PerformanceStatistics") ?? [:]
    snapshot.utilization = statistics["Device Utilization %"] as? Double ?? 0
    snapshot.rendererUtilization = statistics["Renderer Utilization %"] as? Double
    snapshot.tilerUtilization = statistics["Tiler Utilization %"] as? Double
    snapshot.memoryInUse = statistics["In use system memory"] as? UInt64 ?? 0
    snapshot.memoryAllocated = statistics["Alloc system memory"] as? UInt64 ?? 0
  }

  private func addPerformance(to snapshot: inout GPUSnapshot) {
    guard let measurement = performanceReport?.measure() else { return }
    let residencies = measurement.residencies
    let totalTicks = residencies.reduce(0) { $0 + $1.ticks }
    if totalTicks > 0 {
      // This covers the whole interval. The driver's own figure only covers its last moments.
      let idleTicks = residencies.filter { $0.stateName == "OFF" }.reduce(0) { $0 + $1.ticks }
      snapshot.utilization = Double(totalTicks - idleTicks) / Double(totalTicks) * 100
      snapshot.clockSpeed = clockTable.averageClockSpeed(during: residencies)
    }
    if let energy = measurement.energy, snapshot.interval > .zero {
      snapshot.power = energy / (snapshot.interval / .seconds(1))
    }
  }

  private func addTemperatures(to snapshot: inout GPUSnapshot) {
    guard let thermalSensors else { return }
    let temperatures = thermalSensors.gpuTemperatures()
    if !temperatures.isEmpty {
      snapshot.averageTemperature = temperatures.reduce(0, +) / Double(temperatures.count)
      snapshot.highestTemperature = temperatures.max()
    }
    snapshot.fanSpeeds = thermalSensors.fanSpeeds()
  }

  private static var systemVersion: String {
    let version = ProcessInfo.processInfo.operatingSystemVersion
    let patch = version.patchVersion > 0 ? ".\(version.patchVersion)" : ""
    return "macOS \(version.majorVersion).\(version.minorVersion)\(patch)"
  }
}
