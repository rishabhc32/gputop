import CPrivateAPIs
import Darwin

/// Looks up details of running processes.
final class ProcessInspector {
  struct Identity {
    let parentPID: pid_t?
    let userName: String
  }

  struct ResourceUsage {
    let cpuTime: Duration
    let memoryFootprint: UInt64
  }

  private static let launchdPID: pid_t = 1

  private let nanosecondsPerTick: Double
  private var userNames: [uid_t: String] = [:]

  init() {
    var timebase = mach_timebase_info_data_t()
    mach_timebase_info(&timebase)
    nanosecondsPerTick = Double(timebase.numer) / Double(timebase.denom)
  }

  func identity(of pid: pid_t) -> Identity? {
    var info = proc_bsdshortinfo()
    let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
    guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size else { return nil }
    return Identity(
      parentPID: owner(of: pid, launchedBy: pid_t(info.pbsi_ppid)),
      userName: userName(for: info.pbsi_uid))
  }

  func executablePath(of pid: pid_t) -> String? {
    var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
    let length = proc_pidpath(pid, &path, UInt32(path.count))
    return length > 0 ? String(decoding: path.prefix(Int(length)), as: UTF8.self) : nil
  }

  /// Returns the command with its arguments, or `nil` if the process belongs to another user.
  func commandLine(of pid: pid_t) -> String? {
    guard let buffer = argumentBuffer(of: pid) else { return nil }
    // The buffer holds the argument count, the executable's path, padding, and the arguments. All
    // strings end with a zero byte.
    let countSize = MemoryLayout<Int32>.size
    let argumentCount = buffer.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
    let arguments = buffer.dropFirst(countSize)
      .drop { $0 != 0 }
      .drop { $0 == 0 }
      .split(separator: 0, maxSplits: Int(max(0, argumentCount)), omittingEmptySubsequences: false)
      .prefix(Int(max(0, argumentCount)))
      .map { String(decoding: $0, as: UTF8.self) }
    let commandLine = arguments.joined(separator: " ")
    return commandLine.allSatisfy(\.isWhitespace) ? nil : commandLine
  }

  /// Returns the CPU time and memory, or `nil` if the process belongs to another user.
  func resourceUsage(of pid: pid_t) -> ResourceUsage? {
    var info = rusage_info_v4()
    let result = withUnsafeMutablePointer(to: &info) { pointer in
      pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
        proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
      }
    }
    guard result == 0 else { return nil }
    let ticks = Double(info.ri_user_time + info.ri_system_time)
    return ResourceUsage(
      cpuTime: .nanoseconds(Int64(ticks * nanosecondsPerTick)),
      memoryFootprint: info.ri_phys_footprint)
  }

  /// Returns the process that `pid` belongs under.
  ///
  /// That's usually its parent. But launchd starts helpers on behalf of apps, so for its children
  /// this is the app that macOS holds responsible.
  private func owner(of pid: pid_t, launchedBy parentPID: pid_t) -> pid_t? {
    if parentPID > Self.launchdPID {
      return parentPID
    }
    let responsiblePID = responsibility_get_pid_responsible_for_pid(pid)
    return responsiblePID > Self.launchdPID && responsiblePID != pid ? responsiblePID : nil
  }

  private func userName(for uid: uid_t) -> String {
    if let userName = userNames[uid] {
      return userName
    }
    let userName = getpwuid(uid).map { String(cString: $0.pointee.pw_name) } ?? String(uid)
    userNames[uid] = userName
    return userName
  }

  private func argumentBuffer(of pid: pid_t) -> [UInt8]? {
    var name = [CTL_KERN, KERN_PROCARGS2, pid]
    let nameLength = UInt32(name.count)
    var size = 0
    guard sysctl(&name, nameLength, nil, &size, nil, 0) == 0 else { return nil }
    var buffer = [UInt8](repeating: 0, count: size)
    guard
      sysctl(&name, nameLength, &buffer, &size, nil, 0) == 0,
      size > MemoryLayout<Int32>.size
    else { return nil }
    return Array(buffer.prefix(size))
  }
}
