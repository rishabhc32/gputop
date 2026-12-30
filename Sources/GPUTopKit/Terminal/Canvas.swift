/// A grid of styled characters that becomes one frame on the terminal.
struct Canvas {
  private struct Cell: Equatable {
    /// The character, or `nil` if the wide character to the left covers this cell too.
    var character: Character? = " "
    var style = Style.plain
  }

  let width: Int
  let height: Int
  private var rows: [[Cell]]

  init(width: Int, height: Int) {
    self.width = width
    self.height = height
    rows = Array(repeating: Array(repeating: Cell(), count: width), count: height)
  }

  /// Writes text, cutting off what doesn't fit.
  ///
  /// Process names come from other programs, so characters that could control the terminal are
  /// replaced by question marks.
  ///
  /// - Returns: The column after the text.
  @discardableResult
  mutating func write(
    _ text: String, column: Int, row: Int, style: Style = .plain, maxWidth: Int? = nil
  ) -> Int {
    guard rows.indices.contains(row) else { return column }
    let endColumn = min(width, maxWidth.map { column + $0 } ?? width)
    var column = column
    for character in text {
      let character = character.isUnsafeForTerminal ? "?" : character
      let columnCount = character.columnCount
      guard column + columnCount <= endColumn else { break }
      if column >= 0 {
        rows[row][column] = Cell(character: character, style: style)
        if columnCount == 2 {
          rows[row][column + 1] = Cell(character: nil, style: style)
        }
      }
      column += columnCount
    }
    return column
  }

  /// Writes text so that it ends just before a column.
  mutating func write(_ text: String, endingAt column: Int, row: Int, style: Style = .plain) {
    write(text, column: column - text.count, row: row, style: style)
  }

  /// Fills part of a row, or all of it, with a style.
  mutating func fill(row: Int, column: Int = 0, width: Int? = nil, style: Style) {
    let blank = String(repeating: " ", count: max(0, width ?? self.width - column))
    write(blank, column: column, row: row, style: style)
  }

  /// Returns the escape sequences and text that turn the previous frame into this one.
  ///
  /// - Parameter redrawsAllRows: Whether to include rows that didn't change, in case the terminal
  ///   has lost them.
  func render(replacing previous: Canvas?, redrawsAllRows: Bool = false) -> String {
    let previousRows = previous?.width == width ? previous?.rows : nil
    let canReuse = previousRows?.count == height

    // Terminals that support synchronized updates show the frame all at once. Others ignore this.
    var output = "\u{1B}[?2026h"
    if !canReuse {
      output += "\u{1B}[0m\u{1B}[2J"
    }
    for (index, row) in rows.enumerated() {
      if redrawsAllRows || !canReuse || row != previousRows?[index] {
        output += "\u{1B}[\(index + 1);1H" + render(row)
      }
    }
    return output + "\u{1B}[0m\u{1B}[?2026l"
  }

  private func render(_ row: [Cell]) -> String {
    var output = ""
    var currentStyle: Style?
    for cell in row {
      guard let character = cell.character else { continue }
      if cell.style != currentStyle {
        output += cell.style.escapeSequence
        currentStyle = cell.style
      }
      output.append(character)
    }
    return output
  }

  /// The text of each row, without styles and trailing spaces.
  var lines: [String] {
    rows.map { row in
      let text = String(row.compactMap(\.character))
      return String(text.reversed().drop { $0 == " " }.reversed())
    }
  }
}
