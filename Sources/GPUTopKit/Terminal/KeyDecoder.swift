/// Turns the bytes a terminal sends into keys.
struct KeyDecoder {
  private static let escape: UInt8 = 0x1B

  private var input: ArraySlice<UInt8>

  static func decode(_ bytes: [UInt8]) -> [Key] {
    var decoder = KeyDecoder(input: bytes[...])
    var keys: [Key] = []
    while !decoder.input.isEmpty {
      if let key = decoder.nextKey() {
        keys.append(key)
      }
    }
    return keys
  }

  /// Consumes one key. Returns `nil` if the bytes don't stand for a key the app knows.
  private mutating func nextKey() -> Key? {
    guard let byte = input.popFirst() else { return nil }
    switch byte {
    case Self.escape:
      return keyAfterEscape()
    case 0x0A, 0x0D:
      return .enter
    case 0x08, 0x7F:
      return .backspace
    case 0x01...0x1A:
      return .control(Character(UnicodeScalar(byte + 0x60)))  // Control-A is 1.
    case 0x20..<0x7F:
      return .character(Character(UnicodeScalar(byte)))
    case 0xC2...0xF4:
      return unicodeCharacter(startingWith: byte)
    default:
      return nil
    }
  }

  private mutating func unicodeCharacter(startingWith firstByte: UInt8) -> Key? {
    let continuationCount = firstByte < 0xE0 ? 1 : firstByte < 0xF0 ? 2 : 3
    let bytes = [firstByte] + input.prefix(continuationCount)
    input = input.dropFirst(continuationCount)
    return String(decoding: bytes, as: UTF8.self).first.map(Key.character)
  }

  private mutating func keyAfterEscape() -> Key? {
    switch input.first {
    case UInt8(ascii: "O") where input.count >= 2:
      input.removeFirst()
      return input.popFirst().flatMap(Self.singleShiftKey)
    case UInt8(ascii: "["):
      input.removeFirst()
      return controlSequenceKey()
    default:
      return .escape
    }
  }

  /// Decodes `ESC O`, which terminals send for F1 to F4 and sometimes for arrows.
  private static func singleShiftKey(_ byte: UInt8) -> Key? {
    switch byte {
    case UInt8(ascii: "P")...UInt8(ascii: "S"): .function(Int(byte - UInt8(ascii: "P")) + 1)
    default: navigationKey(byte)
    }
  }

  /// Decodes `ESC [`, followed by parameters and a final byte.
  private mutating func controlSequenceKey() -> Key? {
    let parameterBytes = input.prefix { !(0x40...0x7E).contains($0) }
    input = input.dropFirst(parameterBytes.count)
    guard let finalByte = input.popFirst() else { return nil }

    let parameters = String(decoding: parameterBytes, as: UTF8.self)
    if parameters.hasPrefix("<") {
      return Self.mouseKey(
        parameters: parameters.dropFirst(), isPress: finalByte == UInt8(ascii: "M"))
    }
    guard finalByte == UInt8(ascii: "~") else { return Self.navigationKey(finalByte) }
    return parameters.split(separator: ";").first.flatMap { Int($0) }.flatMap(Self.numberedKey)
  }

  private static func navigationKey(_ byte: UInt8) -> Key? {
    switch UnicodeScalar(byte) {
    case "A": .up
    case "B": .down
    case "C": .right
    case "D": .left
    case "H": .home
    case "F": .end
    default: nil
    }
  }

  private static func numberedKey(_ number: Int) -> Key? {
    switch number {
    case 1, 7: .home
    case 4, 8: .end
    case 5: .pageUp
    case 6: .pageDown
    case 11...15: .function(number - 10)
    case 17...21: .function(number - 11)
    default: nil
    }
  }

  /// Decodes mouse parameters, which are the button, the column and the row, counted from 1.
  private static func mouseKey(parameters: Substring, isPress: Bool) -> Key? {
    let numbers = parameters.split(separator: ";").compactMap { Int($0) }
    guard isPress, numbers.count == 3 else { return nil }
    switch numbers[0] {
    case 0: return .click(column: numbers[1] - 1, row: numbers[2] - 1)
    case 64: return .scroll(-1)
    case 65: return .scroll(1)
    default: return nil
    }
  }
}
