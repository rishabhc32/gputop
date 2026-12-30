/// A column of the process table.
struct TableColumn {
  enum Content {
    case property(ProcessSortKey)
    case commandQueueCount
  }

  enum Alignment {
    case leading
    case trailing
  }

  let content: Content
  let column: Int
  let width: Int

  var endColumn: Int {
    column + width
  }

  var title: String {
    switch content {
    case .property(let key): key.title
    case .commandQueueCount: "QUEUES"
    }
  }

  /// What the table is sorted by when the user clicks the title.
  var sortKey: ProcessSortKey? {
    switch content {
    case .property(let key): key
    case .commandQueueCount: nil
    }
  }

  var alignment: Alignment {
    switch content {
    case .property(.user), .property(.command): .leading
    default: .trailing
    }
  }

  /// Returns the columns that fit, giving the command all the remaining space.
  static func columns(forWidth totalWidth: Int) -> [TableColumn] {
    var contents: [(content: Content, width: Int)] = [(.property(.pid), 6)]
    if totalWidth >= 76 {
      contents.append((.property(.user), 13))
    }
    contents.append((.property(.gpuUsage), 6))
    contents.append((.property(.gpuTime), 10))
    if totalWidth >= 60 {
      contents.append((.property(.cpuUsage), 6))
      contents.append((.property(.memory), 6))
    }
    if totalWidth >= 90 {
      contents.append((.commandQueueCount, 6))
    }

    var columns: [TableColumn] = []
    var nextColumn = 0
    for (content, width) in contents {
      columns.append(TableColumn(content: content, column: nextColumn, width: width))
      nextColumn += width + 1
    }
    let commandWidth = max(0, totalWidth - nextColumn - 1)
    columns.append(
      TableColumn(content: .property(.command), column: nextColumn, width: commandWidth))
    return columns
  }
}
