/// The standard terminal colors. Their exact shades come from the user's terminal theme.
enum Color: Int {
  case black, red, green, yellow, blue, magenta, cyan, white

  /// Returns the color for a load in percent: green, then yellow, then red.
  static func forLoad(_ percentage: Double) -> Color {
    switch percentage {
    case ..<60: .green
    case ..<85: .yellow
    default: .red
    }
  }
}

/// How text looks on the terminal.
struct Style: Equatable {
  var foreground: Color?
  var background: Color?
  var isBold = false
  var isDim = false

  static let plain = Style()
  static let strong = Style(isBold: true)
  static let faint = Style(isDim: true)
  static let label = Style(foreground: .cyan)
  static let tableHeader = Style(foreground: .black, background: .green)
  static let selection = Style(foreground: .black, background: .cyan)
  static let notice = Style(foreground: .black, background: .yellow)

  /// The escape sequence that switches the terminal to this style.
  var escapeSequence: String {
    var codes = ["0"]
    if isBold { codes.append("1") }
    if isDim { codes.append("2") }
    if let foreground { codes.append("\(30 + foreground.rawValue)") }
    if let background { codes.append("\(40 + background.rawValue)") }
    return "\u{1B}[\(codes.joined(separator: ";"))m"
  }
}
