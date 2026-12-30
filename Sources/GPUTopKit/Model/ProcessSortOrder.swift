/// A property the user can sort processes by.
enum ProcessSortKey: CaseIterable {
  case gpuUsage
  case gpuTime
  case cpuUsage
  case memory
  case pid
  case user
  case command

  var title: String {
    switch self {
    case .gpuUsage: "GPU%"
    case .gpuTime: "GPU TIME"
    case .cpuUsage: "CPU%"
    case .memory: "MEM"
    case .pid: "PID"
    case .user: "USER"
    case .command: "COMMAND"
    }
  }

  /// Whether the user probably wants to see the largest values first.
  var isDescendingByDefault: Bool {
    switch self {
    case .gpuUsage, .gpuTime, .cpuUsage, .memory: true
    case .pid, .user, .command: false
    }
  }
}

struct ProcessSortOrder: Equatable {
  var key: ProcessSortKey
  var isDescending: Bool

  init(key: ProcessSortKey) {
    self.key = key
    isDescending = key.isDescendingByDefault
  }

  /// Returns whether the first process belongs before the second.
  func areInOrder(_ first: GPUProcess, _ second: GPUProcess) -> Bool {
    let isAscending: Bool? =
      switch key {
      case .gpuUsage: Self.isAscending(first.gpuUsage, second.gpuUsage)
      case .gpuTime: Self.isAscending(first.gpuTime, second.gpuTime)
      case .cpuUsage: Self.isAscending(first.cpuUsage ?? -1, second.cpuUsage ?? -1)
      case .memory: Self.isAscending(first.memoryFootprint ?? 0, second.memoryFootprint ?? 0)
      case .pid: Self.isAscending(first.pid, second.pid)
      case .user: Self.isAscending(first.userName, second.userName)
      case .command: Self.isAscending(first.name.lowercased(), second.name.lowercased())
      }
    if let isAscending {
      return isAscending != isDescending
    }
    // Most processes are idle, so ties are common. Put those that used the GPU the most first.
    return first.gpuTime == second.gpuTime
      ? first.pid < second.pid
      : first.gpuTime > second.gpuTime
  }

  /// Returns whether two values are in ascending order, or `nil` if they're equal.
  private static func isAscending<Value: Comparable>(_ first: Value, _ second: Value) -> Bool? {
    first == second ? nil : first < second
  }
}
