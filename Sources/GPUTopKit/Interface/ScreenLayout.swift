/// Where everything goes on a screen of a certain size.
struct ScreenLayout {
  static let minimumWidth = 40
  static let minimumHeight = 12

  let width: Int
  let height: Int

  /// Whether there's room for two columns above the table.
  let isWide: Bool

  let metersRow = 2
  let graphRow: Int
  let graphHeight: Int
  let tableHeaderRow: Int
  let tableColumns: [TableColumn]

  /// Returns `nil` if the screen is too small.
  init?(width: Int, height: Int) {
    guard width >= Self.minimumWidth, height >= Self.minimumHeight else { return nil }
    self.width = width
    self.height = height
    isWide = width >= 84

    let metersHeight = isWide ? 4 : 5
    graphRow = metersRow + metersHeight + 1
    graphHeight =
      switch height {
      case 34...: 6
      case 26...: 4
      case 21...: 2
      default: 0
      }
    // A graph also has a title and a blank row below it.
    tableHeaderRow = graphRow + (graphHeight > 0 ? graphHeight + 2 : 0)
    tableColumns = TableColumn.columns(forWidth: width)
  }

  /// The width of the left column, or of the only one.
  var leftColumnWidth: Int {
    (isWide ? width / 2 : width) - 2
  }

  var rightColumn: Int {
    width / 2 + 2
  }

  var footerRow: Int {
    height - 1
  }

  var firstTableRow: Int {
    tableHeaderRow + 1
  }

  var visibleRowCount: Int {
    max(1, footerRow - firstTableRow)
  }

  /// Returns the position of a screen row among the visible table rows.
  func tableRowOffset(at row: Int) -> Int? {
    let offset = row - firstTableRow
    return (0..<visibleRowCount).contains(offset) ? offset : nil
  }

  func sortKey(atColumn column: Int) -> ProcessSortKey? {
    tableColumns.first { ($0.column...$0.endColumn).contains(column) }?.sortKey
  }
}
