import Foundation

/// The output of `gputop --json`.
struct SnapshotReport: Encodable {
  /// A number with up to two decimals, or `null` if there's no value.
  struct Number: Encodable {
    let value: Double?

    init(_ value: Double?) {
      self.value = value
    }

    func encode(to encoder: any Encoder) throws {
      var container = encoder.singleValueContainer()
      if let value {
        try container.encode((value * 100).rounded() / 100)
      } else {
        try container.encodeNil()
      }
    }
  }

  struct Process: Encodable {
    let pid: Int32
    let user: String
    let name: String
    let gpuUsage: Number
    let gpuTime: Number
    let cpuUsage: Number
    let memory: Number

    enum CodingKeys: String, CodingKey {
      case pid
      case user
      case name
      case gpuUsage = "gpu_pct"
      case gpuTime = "gpu_time_s"
      case cpuUsage = "cpu_pct"
      case memory = "memory_bytes"
    }
  }

  let chip: String
  let gpuCoreCount: Int?
  let interval: Number
  let utilization: Number
  let rendererUtilization: Number
  let tilerUtilization: Number
  let clockSpeed: Number
  let maximumClockSpeed: Number
  let power: Number
  let averageTemperature: Number
  let highestTemperature: Number
  let fanSpeeds: [Number]
  let memoryInUse: UInt64
  let memoryAllocated: UInt64
  let memorySize: UInt64
  let processes: [Process]

  enum CodingKeys: String, CodingKey {
    case chip
    case gpuCoreCount = "gpu_cores"
    case interval = "interval_s"
    case utilization = "utilization_pct"
    case rendererUtilization = "renderer_pct"
    case tilerUtilization = "tiler_pct"
    case clockSpeed = "frequency_mhz"
    case maximumClockSpeed = "max_frequency_mhz"
    case power = "power_w"
    case averageTemperature = "temperature_c"
    case highestTemperature = "temperature_max_c"
    case fanSpeeds = "fans_rpm"
    case memoryInUse = "memory_used_bytes"
    case memoryAllocated = "memory_allocated_bytes"
    case memorySize = "memory_total_bytes"
    case processes
  }

  init(machine: Machine, snapshot: GPUSnapshot) {
    chip = machine.chipName
    gpuCoreCount = machine.gpuCoreCount
    interval = Number(snapshot.interval / .seconds(1))
    utilization = Number(snapshot.utilization)
    rendererUtilization = Number(snapshot.rendererUtilization)
    tilerUtilization = Number(snapshot.tilerUtilization)
    clockSpeed = Number(snapshot.clockSpeed)
    maximumClockSpeed = Number(machine.maximumClockSpeed)
    power = Number(snapshot.power)
    averageTemperature = Number(snapshot.averageTemperature)
    highestTemperature = Number(snapshot.highestTemperature)
    fanSpeeds = snapshot.fanSpeeds.map { Number($0) }
    memoryInUse = snapshot.memoryInUse
    memoryAllocated = snapshot.memoryAllocated
    memorySize = machine.memorySize
    processes = snapshot.processes
      .sorted(by: ProcessSortOrder(key: .gpuUsage).areInOrder)
      .map(Process.init)
  }

  func json() throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    return String(decoding: try encoder.encode(self), as: UTF8.self)
  }
}

extension SnapshotReport.Process {
  fileprivate init(_ process: GPUProcess) {
    self.init(
      pid: process.pid,
      user: process.userName,
      name: process.name,
      gpuUsage: .init(process.gpuUsage),
      gpuTime: .init(process.gpuTime / .seconds(1)),
      cpuUsage: .init(process.cpuUsage),
      memory: .init(process.memoryFootprint.map { Double($0) }))
  }
}
