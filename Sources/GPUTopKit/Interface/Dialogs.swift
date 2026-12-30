/// A list of choices in the middle of the screen.
struct MenuDialog {
  let title: String
  let items: [String]
  let selectedIndex: Int
  let hint: String

  func draw(on canvas: inout Canvas) {
    let longestItem = items.map(\.count).max() ?? 0
    let contentWidth = max(longestItem, title.count + 2, hint.count)
    let (column, row) = canvas.drawBox(
      title: title, contentWidth: contentWidth, contentHeight: items.count + 2)
    for (index, item) in items.enumerated() {
      let isSelected = index == selectedIndex
      if isSelected {
        canvas.fill(row: row + index, column: column, width: contentWidth, style: .selection)
      }
      canvas.write(
        item, column: column, row: row + index, style: isSelected ? .selection : .plain)
    }
    canvas.write(hint, column: column, row: row + items.count + 1, style: .faint)
  }
}

/// The list of keys and what the abbreviations mean.
struct HelpDialog {
  private static let entries = [
    ("Up/Down j k", "select a process; the cursor follows it"),
    ("Home / Esc", "stop following"),
    ("F3 /", "search"),
    ("F4 \\", "filter by name, user or pid"),
    ("F5 t", "tree view: helpers under the app they belong to"),
    ("+ - BkSp *", "in the tree: expand, collapse, collapse parent, all"),
    ("F6 >", "choose the sort column"),
    ("F7 i", "hide idle processes"),
    ("G T P M N", "sort by GPU, GPU time, CPU, memory, pid"),
    ("I", "reverse the order"),
    ("p", "show full command lines"),
    ("F9 x", "send a signal (kill)"),
    ("[ ]", "faster / slower refresh"),
    ("Z", "pause"),
    ("F10 q", "quit"),
    ("", ""),
    ("GPU", "share of time the GPU was powered and active"),
    ("Ren / Til", "drawing and geometry only; compute shows up in GPU"),
    ("Mem", "unified memory the GPU has in use"),
    ("GPU%", "GPU time per process; overlapping work can pass 100"),
    ("-", "not available (for CPU% and MEM, try sudo)"),
  ]
  private static let keyWidth = 12
  private static let explanationWidth = 51

  func draw(on canvas: inout Canvas) {
    let (column, row) = canvas.drawBox(
      title: "gputop help, any key closes",
      contentWidth: Self.keyWidth + 1 + Self.explanationWidth,
      contentHeight: Self.entries.count)
    let availableHeight = canvas.height - 1 - row
    for (index, (key, explanation)) in Self.entries.prefix(availableHeight).enumerated() {
      canvas.write(key, column: column, row: row + index, style: .label, maxWidth: Self.keyWidth)
      canvas.write(
        explanation, column: column + Self.keyWidth + 1, row: row + index,
        maxWidth: Self.explanationWidth)
    }
  }
}

extension Canvas {
  /// Draws an empty box in the middle, and returns where its content starts.
  fileprivate mutating func drawBox(
    title: String, contentWidth: Int, contentHeight: Int
  ) -> (column: Int, row: Int) {
    let boxWidth = min(contentWidth + 4, width)
    let boxHeight = min(contentHeight + 2, height)
    let column = (width - boxWidth) / 2
    let row = (height - boxHeight) / 2

    let line = String(repeating: "─", count: boxWidth - 2)
    let blank = String(repeating: " ", count: boxWidth - 2)
    write("┌\(line)┐", column: column, row: row)
    for contentRow in (row + 1)..<(row + boxHeight - 1) {
      write("│\(blank)│", column: column, row: contentRow)
    }
    write("└\(line)┘", column: column, row: row + boxHeight - 1)
    write(" \(title) ", column: column + 2, row: row, style: .strong, maxWidth: boxWidth - 4)
    return (column + 2, row + 1)
  }
}
