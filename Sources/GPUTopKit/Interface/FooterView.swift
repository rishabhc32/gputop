/// The bottom row: the function keys, a text prompt, or a notice.
struct FooterView {
  enum Content {
    case functionKeys
    case notice(String)
    case prompt(label: String, text: String, hint: String)
  }

  private struct Item {
    let functionKey: Int
    let title: String

    var keyLabel: String { "F\(functionKey)" }
    var width: Int { keyLabel.count + title.count + 1 }
  }

  let content: Content
  let list: ProcessList

  func draw(on canvas: inout Canvas) {
    let row = canvas.height - 1
    switch content {
    case .functionKeys:
      drawFunctionKeys(on: &canvas, row: row)
    case .notice(let text):
      canvas.fill(row: row, style: .notice)
      canvas.write(text, column: 1, row: row, style: .notice)
    case .prompt(let label, let text, let hint):
      canvas.fill(row: row, style: .selection)
      let textEnd = canvas.write("\(label): \(text)", column: 0, row: row, style: .selection)
      canvas.write("_", column: textEnd, row: row, style: .selection)
      if textEnd + hint.count + 2 < canvas.width {
        canvas.write(hint, endingAt: canvas.width - 1, row: row, style: .selection)
      }
    }
  }

  /// Returns the function key shown at a column.
  func key(atColumn column: Int) -> Key? {
    guard case .functionKeys = content else { return nil }
    var itemEnd = 0
    for item in items {
      itemEnd += item.width
      if column < itemEnd {
        return .function(item.functionKey)
      }
    }
    return nil
  }

  private var items: [Item] {
    [
      Item(functionKey: 1, title: "Help"),
      Item(functionKey: 3, title: "Search"),
      Item(functionKey: 4, title: list.filter.isEmpty ? "Filter" : "FILTER"),
      Item(functionKey: 5, title: list.isTree ? "List" : "Tree"),
      Item(functionKey: 6, title: "SortBy"),
      Item(functionKey: 7, title: list.hidesIdleProcesses ? "ShowIdle" : "HideIdle"),
      Item(functionKey: 9, title: "Kill"),
      Item(functionKey: 10, title: "Quit"),
    ]
  }

  private func drawFunctionKeys(on canvas: inout Canvas, row: Int) {
    var column = 0
    for item in items {
      column = canvas.write(item.keyLabel, column: column, row: row)
      column = canvas.write(item.title + " ", column: column, row: row, style: .selection)
    }
    let position = list.rows.isEmpty ? "" : "\(list.selectedIndex + 1)/\(list.rows.count)"
    if column + position.count + 1 < canvas.width {
      canvas.write(position, endingAt: canvas.width - 1, row: row, style: .faint)
    }
  }
}
