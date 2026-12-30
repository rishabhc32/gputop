/// The graphs of the GPU's utilization and power draw over time.
struct GraphsView {
  private static let powerScales: [Double] = [2, 5, 10, 20, 30, 50, 75, 100, 150, 200, 300]

  let layout: ScreenLayout
  let history: UsageHistory

  func draw(on canvas: inout Canvas) {
    guard layout.graphHeight > 0 else { return }
    let showsPower = layout.isWide && !history.power.isEmpty

    let utilizationGraph = Graph(
      title: "GPU %", values: history.utilization, maximum: 100, color: Color.forLoad)
    utilizationGraph.draw(
      on: &canvas, column: 1, row: layout.graphRow,
      width: showsPower ? layout.leftColumnWidth : layout.width - 2, height: layout.graphHeight)

    if showsPower {
      let width = layout.width - 1 - layout.rightColumn
      let peak = history.power.suffix(width).max() ?? 0
      let scale = Self.powerScales.first { $0 >= peak } ?? peak
      let powerGraph = Graph(
        title: "Power, \(Int(scale)) W full scale", values: history.power, maximum: scale,
        color: { _ in .magenta })
      powerGraph.draw(
        on: &canvas, column: layout.rightColumn, row: layout.graphRow, width: width,
        height: layout.graphHeight)
    }
  }
}

/// A filled graph with one value per column and the newest value on the right.
private struct Graph {
  /// Characters that fill one to eight eighths of a cell.
  private static let blocks = ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]

  let title: String
  let values: [Double]

  /// The value that fills the full height.
  let maximum: Double

  /// Returns the color for a height, in percent of the maximum.
  let color: (Double) -> Color

  func draw(on canvas: inout Canvas, column: Int, row: Int, width: Int, height: Int) {
    let titleEnd = canvas.write(title + " ", column: column, row: row, style: .label)
    let line = String(repeating: "─", count: max(0, column + width - titleEnd))
    canvas.write(line, column: titleEnd, row: row, style: .faint)

    let visibleValues = values.suffix(width)
    let firstColumn = column + width - visibleValues.count
    for (offset, value) in visibleValues.enumerated() {
      drawBar(
        for: value, on: &canvas, column: firstColumn + offset, bottomRow: row + height,
        height: height)
    }
  }

  private func drawBar(
    for value: Double, on canvas: inout Canvas, column: Int, bottomRow: Int, height: Int
  ) {
    let totalEighths = height * Self.blocks.count
    let filledEighths = Int((min(1, value / maximum) * Double(totalEighths)).rounded())
    var remainingEighths = max(1, filledEighths)  // Zero still gets a line at the bottom.
    var row = bottomRow
    while remainingEighths > 0 {
      let block = Self.blocks[min(remainingEighths, Self.blocks.count) - 1]
      let middle = (Double(bottomRow - row) + 0.5) / Double(height)
      canvas.write(block, column: column, row: row, style: Style(foreground: color(middle * 100)))
      remainingEighths -= Self.blocks.count
      row -= 1
    }
  }
}
