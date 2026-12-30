import Foundation

/// The top row, which describes the machine and shows the time.
struct TitleView {
  let machine: Machine
  let date: Date
  let isPaused: Bool

  func draw(on canvas: inout Canvas) {
    let status = isPaused ? "PAUSED" : Format.time(date)
    let statusStyle = isPaused ? Style(foreground: .yellow, isBold: true) : .faint
    canvas.write(status, endingAt: canvas.width - 1, row: 0, style: statusStyle)

    let nameEnd = canvas.write(
      "gputop", column: 1, row: 0, style: Style(foreground: .green, isBold: true))
    let availableWidth = canvas.width - nameEnd - status.count - 5
    canvas.write(
      description(maxWidth: availableWidth), column: nameEnd + 2, row: 0, style: .strong,
      maxWidth: availableWidth)
  }

  /// Returns as many details as fit, starting with the most important one.
  private func description(maxWidth: Int) -> String {
    var details = [machine.chipName]
    if let gpuCoreCount = machine.gpuCoreCount {
      details.append("\(gpuCoreCount)-core GPU")
    }
    details.append("\(Format.byteCount(machine.memorySize)) unified")
    details.append(machine.systemVersion)
    while details.count > 1, details.joined(separator: " · ").count > maxWidth {
      details.removeLast()
    }
    return details.joined(separator: " · ")
  }
}
