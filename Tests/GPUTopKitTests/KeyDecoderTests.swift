import Testing

@testable import GPUTopKit

struct KeyDecoderTests {
  @Test(
    arguments: [
      ("a", [.character("a")]),
      ("é", [.character("é")]),
      ("\r", [.enter]),
      ("\u{7F}", [.backspace]),
      ("\u{03}", [.control("c")]),
      ("\u{1A}", [.control("z")]),
      ("\u{1B}", [.escape]),
      ("\u{1B}[A", [.up]),
      ("\u{1B}OB", [.down]),
      ("\u{1B}[5~", [.pageUp]),
      ("\u{1B}OP", [.function(1)]),
      ("\u{1B}[15~", [.function(5)]),
      ("\u{1B}[17~", [.function(6)]),
      ("\u{1B}[21~", [.function(10)]),
      ("\u{1B}[<0;12;3M", [.click(column: 11, row: 2)]),
      ("\u{1B}[<0;12;3m", []),
      ("\u{1B}[<64;1;1M", [.scroll(-1)]),
      ("\u{1B}[99~", []),
      ("j\u{1B}[Bq", [.character("j"), .down, .character("q")]),
    ] as [(String, [Key])])
  func decodes(input: String, keys: [Key]) {
    #expect(KeyDecoder.decode(Array(input.utf8)) == keys)
  }

  @Test func ignoresIncompleteSequence() {
    #expect(KeyDecoder.decode(Array("\u{1B}[1".utf8)).isEmpty)
  }
}
