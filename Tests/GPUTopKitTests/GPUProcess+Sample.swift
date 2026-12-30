@testable import GPUTopKit

extension GPUProcess {
  /// Creates a process for tests, where most properties don't matter.
  static func sample(
    pid: Int32, parentPID: Int32? = nil, isConnected: Bool = true, name: String = "app",
    gpuUsage: Double = 0, gpuTime: Duration = .zero, cpuUsage: Double? = 0,
    memoryFootprint: UInt64? = 0
  ) -> GPUProcess {
    GPUProcess(
      pid: pid, parentPID: parentPID, isConnected: isConnected, userName: "me", name: name,
      commandLine: "/bin/\(name)", gpuUsage: gpuUsage, gpuTime: gpuTime, cpuUsage: cpuUsage,
      memoryFootprint: memoryFootprint, commandQueueCount: 1)
  }
}
