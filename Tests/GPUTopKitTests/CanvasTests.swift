import Testing

@testable import GPUTopKit

struct CanvasTests {
  @Test func cutsOffTextAtTheEdge() {
    var canvas = Canvas(width: 5, height: 1)
    let end = canvas.write("abcdef", column: 2, row: 0)
    #expect(canvas.lines == ["  abc"])
    #expect(end == 5)
  }

  @Test func alignsTextToTheRight() {
    var canvas = Canvas(width: 6, height: 1)
    canvas.write("42", endingAt: 5, row: 0)
    #expect(canvas.lines == ["   42"])
  }

  @Test func countsWideCharactersAsTwoColumns() {
    var canvas = Canvas(width: 5, height: 1)
    #expect(canvas.write("日本語", column: 0, row: 0) == 4)
    #expect(canvas.lines == ["日本"])
  }

  @Test func replacesCharactersThatControlTheTerminal() {
    var canvas = Canvas(width: 10, height: 1)
    canvas.write("a\u{1B}[2Jb\n\u{202E}", column: 0, row: 0)
    #expect(canvas.lines == ["a?[2Jb??"])
  }

  @Test func redrawsOnlyRowsThatChanged() {
    var first = Canvas(width: 3, height: 2)
    first.write("one", column: 0, row: 0)
    var second = first
    second.write("two", column: 0, row: 1)

    let output = second.render(replacing: first)
    #expect(output.contains("two"))
    #expect(!output.contains("one"))
    #expect(second.render(replacing: Canvas(width: 4, height: 2)).contains("one"))
  }

  @Test func redrawsAllRowsWithoutClearingTheScreen() {
    var canvas = Canvas(width: 3, height: 1)
    canvas.write("one", column: 0, row: 0)

    let output = canvas.render(replacing: canvas, redrawsAllRows: true)
    #expect(output.contains("one"))
    #expect(!output.contains("\u{1B}[2J"))
  }
}
