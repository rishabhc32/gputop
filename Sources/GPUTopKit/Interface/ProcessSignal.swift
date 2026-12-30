import Darwin

/// A signal the user can send to a process.
struct ProcessSignal {
  let number: Int32
  let name: String
  let explanation: String

  static let all = [
    ProcessSignal(number: SIGTERM, name: "SIGTERM", explanation: "ask it to quit"),
    ProcessSignal(number: SIGKILL, name: "SIGKILL", explanation: "force quit"),
    ProcessSignal(number: SIGINT, name: "SIGINT", explanation: "interrupt"),
    ProcessSignal(number: SIGHUP, name: "SIGHUP", explanation: "hang up"),
    ProcessSignal(number: SIGSTOP, name: "SIGSTOP", explanation: "pause"),
    ProcessSignal(number: SIGCONT, name: "SIGCONT", explanation: "resume"),
  ]

  var menuTitle: String {
    name.padding(toLength: 9, withPad: " ", startingAt: 0) + explanation
  }

  /// Sends the signal and returns a message about the outcome.
  func send(to process: GPUProcess) -> String {
    let target = "\(process.name) (\(process.pid))"
    guard kill(process.pid, number) != 0 else { return "Sent \(name) to \(target)" }
    let error = errno
    let advice = error == EPERM ? ". Try sudo." : ""
    return "Could not signal \(target): \(String(cString: strerror(error)))\(advice)"
  }
}
