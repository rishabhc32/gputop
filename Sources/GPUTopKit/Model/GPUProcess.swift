import Darwin

/// A process that uses the GPU, or the parent of one.
struct GPUProcess: Equatable {
  let pid: pid_t

  /// The process this one belongs under in the tree, or `nil` at the top level.
  let parentPID: pid_t?

  /// Whether the process has an open connection to the GPU.
  ///
  /// Parents often don't. They're only listed to complete the tree.
  var isConnected: Bool

  let userName: String
  let name: String

  /// The command with its arguments, or just the executable's path if macOS doesn't reveal them.
  let commandLine: String

  /// The GPU time used in the last interval, as a percentage of the interval.
  var gpuUsage: Double

  /// The GPU time used by all of the process's open connections since they were opened.
  var gpuTime: Duration

  /// The CPU usage in percent, or `nil` if the process belongs to another user.
  var cpuUsage: Double?

  /// The memory footprint in bytes, or `nil` if the process belongs to another user.
  var memoryFootprint: UInt64?

  var commandQueueCount: Int
}

extension GPUProcess {
  /// Returns whether the name, command line, user or PID match what the user typed.
  func matches(_ query: String) -> Bool {
    let query = query.lowercased()
    return commandLine.lowercased().contains(query)
      || name.lowercased().contains(query)
      || userName.lowercased() == query
      || String(pid) == query
  }

  /// Adds the usage of a descendant, to get the total for a branch of the tree.
  mutating func addUsage(of descendant: GPUProcess) {
    isConnected = isConnected || descendant.isConnected
    gpuUsage += descendant.gpuUsage
    gpuTime += descendant.gpuTime
    commandQueueCount += descendant.commandQueueCount
    if let usage = descendant.cpuUsage {
      cpuUsage = (cpuUsage ?? 0) + usage
    }
    if let footprint = descendant.memoryFootprint {
      memoryFootprint = (memoryFootprint ?? 0) + footprint
    }
  }
}
