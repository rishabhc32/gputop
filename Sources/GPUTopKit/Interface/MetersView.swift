/// The utilization bars, and the readings that don't have a natural maximum.
struct MetersView {
  private struct Reading {
    let name: String
    let value: String
    var detail = ""
  }

  let layout: ScreenLayout
  let machine: Machine
  let snapshot: GPUSnapshot
  let history: UsageHistory

  func draw(on canvas: inout Canvas) {
    drawMeters(on: &canvas)
    if layout.isWide {
      drawReadingsAsColumn(on: &canvas)
    } else {
      drawReadingsAsRow(on: &canvas)
    }
  }

  // MARK: - Meters

  private func drawMeters(on canvas: inout Canvas) {
    let memoryUsage = Double(snapshot.memoryInUse) / Double(machine.memorySize) * 100
    let memoryLabel =
      "\(Format.byteCount(snapshot.memoryInUse))/\(Format.byteCount(machine.memorySize))"

    let meters = [
      percentageMeter("GPU", snapshot.utilization),
      percentageMeter("Ren", snapshot.rendererUtilization),
      percentageMeter("Til", snapshot.tilerUtilization),
      Meter(name: "Mem", percentage: memoryUsage, label: memoryLabel),
    ]
    for (index, meter) in meters.enumerated() {
      meter.draw(
        on: &canvas, column: 1, row: layout.metersRow + index, width: layout.leftColumnWidth)
    }
  }

  private func percentageMeter(_ name: String, _ percentage: Double?) -> Meter {
    Meter(
      name: name, percentage: percentage ?? 0, label: percentage.map(Format.percentage) ?? "n/a")
  }

  // MARK: - Readings

  private var clockReading: Reading {
    Reading(
      name: "Clock",
      value: snapshot.clockSpeed.map { "\(Format.integer($0)) MHz" } ?? "idle",
      detail: machine.maximumClockSpeed.map { "max \(Format.integer($0)) MHz" } ?? "")
  }

  private var powerReading: Reading {
    guard let power = snapshot.power else { return Reading(name: "Power", value: "n/a") }
    let average = Format.decimal(history.averagePower)
    let peak = Format.decimal(history.peakPower)
    return Reading(
      name: "Power",
      value: "\(Format.decimal(power)) W",
      detail: "avg \(average) W, peak \(peak) W")
  }

  private var temperatureReading: Reading {
    var details: [String] = []
    if let temperature = snapshot.highestTemperature {
      details.append("hottest sensor \(Format.integer(temperature))°C")
    }
    if !snapshot.fanSpeeds.isEmpty {
      let speeds = snapshot.fanSpeeds.map { $0 < 1 ? "off" : Format.integer($0) }
      let unit = snapshot.fanSpeeds.contains { $0 >= 1 } ? " rpm" : ""
      details.append("fans \(speeds.joined(separator: "/"))\(unit)")
    }
    return Reading(
      name: "Temp",
      value: snapshot.averageTemperature.map { "\(Format.integer($0))°C" } ?? "n/a",
      detail: details.joined(separator: ", "))
  }

  private var tasksReading: Reading {
    let activeCount = snapshot.processes.count { $0.gpuUsage > 0 }
    let allocated = Format.byteCount(snapshot.memoryAllocated)
    return Reading(
      name: "Tasks",
      value: "\(activeCount) active",
      detail: "\(snapshot.processes.count) connected, \(allocated) allocated")
  }

  private func drawReadingsAsColumn(on canvas: inout Canvas) {
    let readings = [clockReading, powerReading, temperatureReading, tasksReading]
    for (index, reading) in readings.enumerated() {
      let row = layout.metersRow + index
      let valueEnd = draw(reading, on: &canvas, column: layout.rightColumn, row: row)
      canvas.write(reading.detail, column: valueEnd + 2, row: row, style: .faint)
    }
  }

  private func drawReadingsAsRow(on canvas: inout Canvas) {
    var column = 1
    for reading in [clockReading, powerReading, temperatureReading] {
      column = draw(reading, on: &canvas, column: column, row: layout.metersRow + 4) + 2
    }
  }

  /// Draws the name and value, and returns the column after them.
  private func draw(
    _ reading: Reading, on canvas: inout Canvas, column: Int, row: Int
  ) -> Int {
    canvas.write(reading.name, column: column, row: row, style: .label)
    return canvas.write(reading.value, column: column + 7, row: row, style: .strong)
  }
}

/// A bar like htop's: `GPU[|||||     45.7%]`.
private struct Meter {
  let name: String
  let percentage: Double
  let label: String

  func draw(on canvas: inout Canvas, column: Int, row: Int, width: Int) {
    let barColumn = column + name.count + 1
    let barWidth = width - name.count - 2
    canvas.write(name, column: column, row: row, style: .label)
    canvas.write("[", column: barColumn - 1, row: row, style: .strong)
    canvas.write("]", column: barColumn + barWidth, row: row, style: .strong)

    let labelOffset = barWidth - label.count
    let filledWidth = Int((min(max(0, percentage), 100) / 100 * Double(barWidth)).rounded())
    for offset in 0..<max(0, min(filledWidth, labelOffset)) {
      let color = Color.forLoad(Double(offset) / Double(barWidth) * 100)
      canvas.write("|", column: barColumn + offset, row: row, style: Style(foreground: color))
    }
    canvas.write(
      label, column: barColumn + labelOffset, row: row, style: percentage > 0 ? .strong : .faint)
  }
}
