import Testing

@testable import GPUTopKit

struct MonitorAppTests {
  private let app: MonitorApp

  init() {
    let machine = Machine(
      chipName: "Apple M4 Pro", gpuCoreCount: 16, memorySize: 24 << 30, systemVersion: "macOS 27",
      maximumClockSpeed: 1578)
    app = MonitorApp(machine: machine, refreshInterval: 1, showsTree: true)
    app.update(
      with: GPUSnapshot(
        interval: .seconds(1), utilization: 50, power: 3,
        processes: [
          .sample(pid: 1, name: "first", gpuUsage: 9), .sample(pid: 2, name: "second"),
        ]))
  }

  private func screen(width: Int = 100, height: Int = 30) -> String {
    app.draw(width: width, height: height).lines.joined(separator: "\n")
  }

  @Test func drawsAtEverySize() {
    for width in stride(from: 1, through: 220, by: 7) {
      for height in stride(from: 1, through: 60, by: 3) {
        #expect(
          screen(width: width, height: height).contains("gputop") == (width >= 40 && height >= 12))
      }
    }
  }

  @Test func arrowKeysMoveTheSelectionWhileFiltering() {
    app.handle(.function(4))
    app.handle(.down)
    app.handle(.enter)
    #expect(screen().hasSuffix("2/2"))
  }

  @Test func changesTheRefreshIntervalWithinItsLimits() {
    for _ in 0..<30 { app.handle(.character("]")) }
    #expect(app.refreshInterval == 10)
    for _ in 0..<30 { app.handle(.character("[")) }
    #expect(app.refreshInterval == 0.5)
  }

  @Test func clickingAFunctionKeyWorksLikePressingIt() throws {
    let footer = try #require(screen().split(separator: "\n").last)
    let quit = try #require(footer.range(of: "F10"))
    let column = footer.distance(from: footer.startIndex, to: quit.lowerBound)
    app.handle(.click(column: column, row: 29))
    #expect(app.shouldQuit)
  }
}
