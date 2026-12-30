/// The table of processes.
struct ProcessTableView {
  /// Shown for values that don't exist or that macOS doesn't reveal.
  private static let missingValue = "-"

  let layout: ScreenLayout
  let list: ProcessList
  let showsCommandLines: Bool

  func draw(on canvas: inout Canvas) {
    drawHeader(on: &canvas)
    if list.rows.isEmpty {
      drawPlaceholder(on: &canvas)
    }
    let visibleIndices = (list.firstVisibleIndex..<list.rows.count).prefix(layout.visibleRowCount)
    for (offset, index) in visibleIndices.enumerated() {
      drawRow(
        list.rows[index], isSelected: index == list.selectedIndex, on: &canvas,
        screenRow: layout.firstTableRow + offset)
    }
  }

  private func drawHeader(on canvas: inout Canvas) {
    canvas.fill(row: layout.tableHeaderRow, style: .tableHeader)
    for column in layout.tableColumns {
      let isSorted = column.sortKey == list.sortOrder.key
      let arrow = isSorted ? (list.sortOrder.isDescending ? "▼" : "▲") : ""
      canvas.write(
        column.title + arrow, in: column, row: layout.tableHeaderRow,
        style: isSorted ? .selection : .tableHeader)
    }
  }

  private func drawPlaceholder(on canvas: inout Canvas) {
    let text =
      list.filter.isEmpty
      ? "No GPU activity in this interval." : "No process matches \"\(list.filter)\"."
    canvas.write(text, column: 1, row: layout.firstTableRow, style: .faint)
  }

  private func drawRow(
    _ row: ProcessRow, isSelected: Bool, on canvas: inout Canvas, screenRow: Int
  ) {
    let style: Style = isSelected ? .selection : row.process.gpuUsage > 0 ? .plain : .faint
    if isSelected {
      canvas.fill(row: screenRow, style: style)
    }
    for column in layout.tableColumns {
      switch column.content {
      case .property(.command):
        let linesEnd = canvas.write(
          row.treeLines, column: column.column, row: screenRow, style: isSelected ? style : .label,
          maxWidth: column.width)
        canvas.write(
          showsCommandLines ? row.process.commandLine : row.process.name,
          column: linesEnd, row: screenRow, style: style, maxWidth: column.endColumn - linesEnd)
      case .property(.gpuUsage) where !isSelected && row.process.gpuUsage >= 1:
        let color = Color.forLoad(row.process.gpuUsage)
        canvas.write(
          text(for: column.content, of: row.process), in: column, row: screenRow,
          style: Style(foreground: color, isBold: true))
      default:
        canvas.write(
          text(for: column.content, of: row.process), in: column, row: screenRow, style: style)
      }
    }
  }

  private func text(for content: TableColumn.Content, of process: GPUProcess) -> String {
    switch content {
    case .property(.pid):
      String(process.pid)
    case .property(.user):
      process.userName
    case .property(.gpuUsage):
      process.isConnected ? Format.decimal(process.gpuUsage) : Self.missingValue
    case .property(.gpuTime):
      process.isConnected ? Format.duration(process.gpuTime) : Self.missingValue
    case .property(.cpuUsage):
      process.cpuUsage.map { Format.decimal($0) } ?? Self.missingValue
    case .property(.memory):
      process.memoryFootprint.map(Format.byteCount) ?? Self.missingValue
    case .property(.command):
      process.name
    case .commandQueueCount:
      process.isConnected ? String(process.commandQueueCount) : Self.missingValue
    }
  }
}

extension Canvas {
  fileprivate mutating func write(_ text: String, in column: TableColumn, row: Int, style: Style) {
    switch column.alignment {
    case .leading:
      write(text, column: column.column, row: row, style: style, maxWidth: column.width)
    case .trailing:
      write(text, endingAt: column.endColumn, row: row, style: style)
    }
  }
}
