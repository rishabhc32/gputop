import Darwin

/// Measures how much each process uses the GPU.
final class GPUProcessSampler {
  /// The combined usage of a process's connections to the GPU.
  private struct ConnectionUsage {
    var processName = ""
    var totalTime = Duration.zero
    var recentTime = Duration.zero
    var commandQueueCount = 0
  }

  private let accelerator: RegistryEntry
  private let inspector = ProcessInspector()
  private var previousGPUTimes: [RegistryEntryID: Duration] = [:]
  private var previousCPUTimes: [pid_t: Duration] = [:]

  private typealias RegistryEntryID = UInt64

  init(accelerator: RegistryEntry) {
    self.accelerator = accelerator
  }

  /// Returns the processes connected to the GPU, and those of their parents that aren't.
  ///
  /// - Parameter elapsedTime: The time since the previous call, or `nil` if this is the first.
  func sample(
    elapsedTime: Duration?
  ) -> (processes: [GPUProcess], unconnectedParents: [GPUProcess]) {
    let usages = connectionUsages(isFirstSample: elapsedTime == nil)
    var cpuTimes: [pid_t: Duration] = [:]
    defer { previousCPUTimes = cpuTimes }

    let processes = usages.map { pid, usage in
      makeProcess(pid: pid, usage: usage, elapsedTime: elapsedTime, cpuTimes: &cpuTimes)
    }

    var parents: [pid_t: GPUProcess] = [:]
    for process in processes {
      var nextPID = process.parentPID
      while let pid = nextPID, usages[pid] == nil, parents[pid] == nil {
        let parent = makeProcess(
          pid: pid, usage: nil, elapsedTime: elapsedTime, cpuTimes: &cpuTimes)
        guard !parent.name.isEmpty else { break }  // It has exited in the meantime.
        parents[pid] = parent
        nextPID = parent.parentPID
      }
    }
    return (processes, Array(parents.values))
  }

  /// Reads the GPU time of every connection. The driver lists them as children of the accelerator.
  private func connectionUsages(isFirstSample: Bool) -> [pid_t: ConnectionUsage] {
    var usages: [pid_t: ConnectionUsage] = [:]
    var gpuTimes: [RegistryEntryID: Duration] = [:]
    for connection in accelerator.children {
      guard let creator = Self.creator(of: connection) else { continue }
      let queues = connection.property("AppUsage", as: [[String: Any]].self) ?? []
      let gpuTime = queues.reduce(Duration.zero) { sum, queue in
        sum + .nanoseconds(queue["accumulatedGPUTime"] as? Int64 ?? 0)
      }
      let id = connection.id
      gpuTimes[id] = gpuTime

      var usage = usages[creator.pid] ?? ConnectionUsage()
      if usage.processName.isEmpty {
        usage.processName = creator.name
      }
      usage.totalTime += gpuTime
      usage.commandQueueCount += queues.count
      if !isFirstSample {
        // A new connection did all of its work in this interval. The time of an existing one drops
        // when it closes a queue. What it did in that interval is unknown, so count nothing.
        usage.recentTime += max(.zero, gpuTime - (previousGPUTimes[id] ?? .zero))
      }
      usages[creator.pid] = usage
    }
    previousGPUTimes = gpuTimes
    return usages
  }

  /// Parses the creator of a connection, which looks like `pid 846, WindowServer`.
  private static func creator(of connection: RegistryEntry) -> (pid: pid_t, name: String)? {
    let prefix = "pid "
    guard
      let creator = connection.property("IOUserClientCreator", as: String.self),
      creator.hasPrefix(prefix)
    else { return nil }
    let parts = creator.dropFirst(prefix.count).split(separator: ", ", maxSplits: 1)
    guard let pid = parts.first.flatMap({ pid_t($0) }) else { return nil }
    return (pid, parts.count > 1 ? String(parts[1]) : "")
  }

  private func makeProcess(
    pid: pid_t, usage: ConnectionUsage?, elapsedTime: Duration?,
    cpuTimes: inout [pid_t: Duration]
  ) -> GPUProcess {
    let identity = inspector.identity(of: pid)
    let path = inspector.executablePath(of: pid)
    let resources = inspector.resourceUsage(of: pid)
    cpuTimes[pid] = resources?.cpuTime

    // The driver cuts names off, so prefer the name of the executable.
    let name = path?.split(separator: "/").last.map(String.init) ?? usage?.processName ?? ""
    let gpuTime = usage?.recentTime ?? .zero
    let cpuTime = resources.map { resources in
      max(.zero, resources.cpuTime - (previousCPUTimes[pid] ?? resources.cpuTime))
    }
    return GPUProcess(
      pid: pid,
      parentPID: identity?.parentPID,
      isConnected: usage != nil,
      userName: identity?.userName ?? "?",
      name: name,
      commandLine: inspector.commandLine(of: pid) ?? path ?? name,
      gpuUsage: elapsedTime.map { gpuTime / $0 * 100 } ?? 0,
      gpuTime: usage?.totalTime ?? .zero,
      cpuUsage: cpuTime.map { time in elapsedTime.map { time / $0 * 100 } ?? 0 },
      memoryFootprint: resources?.memoryFootprint,
      commandQueueCount: usage?.commandQueueCount ?? 0)
  }
}
