import Darwin

extension Character {
  /// Whether the C library knows characters outside ASCII, which it only does after setting a
  /// locale. Static properties are initialized once, so this is safe to use from several threads.
  private static let hasUnicodeLocale = setlocale(LC_CTYPE, "UTF-8") != nil

  /// The number of terminal columns the character takes up: two for most emoji and CJK characters.
  var columnCount: Int {
    if isASCII { return 1 }
    let isEmojiSequence = unicodeScalars.count > 1 && unicodeScalars.contains("\u{FE0F}")
    if isEmojiSequence { return 2 }
    guard Self.hasUnicodeLocale, let scalar = unicodeScalars.first else { return 1 }
    return max(1, Int(wcwidth(wchar_t(bitPattern: scalar.value))))
  }

  /// Whether the character could control the terminal, or make text look different from what it is.
  var isUnsafeForTerminal: Bool {
    unicodeScalars.contains { scalar in
      switch scalar.properties.generalCategory {
      case .control: true
      case .format: scalar != "\u{200D}"  // The joiner that emoji sequences need.
      default: false
      }
    }
  }
}
