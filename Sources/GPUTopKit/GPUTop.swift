import Foundation

/// The command-line tool.
public enum GPUTop {
  /// The length of the first interval, which is short so that the first frame appears quickly.
  private static let firstInterval = 0.25

  /// How often to draw all rows, even those that didn't change.
  ///
  /// Some apps restore a hidden terminal by replaying its latest output. Labels never change, so
  /// they'd be missing from it if they were only drawn once.
  private static let fullRedrawInterval = Duration.seconds(5)

  public static func main() {
    do {
      try run(Options(parsing: CommandLine.arguments.dropFirst()))
    } catch let error as UsageError {
      fail(error.message)
    } catch {
      fail(error.localizedDescription)
    }
  }

  private static func run(_ options: Options) throws {
    if options.showsHelp {
      print(Options.usage)
      return
    }
    guard let sampler = GPUSampler() else {
      fail("no Apple Silicon GPU found")
    }
    if options.printsJSON {
      Thread.sleep(forTimeInterval: options.refreshInterval)
      let report = SnapshotReport(machine: sampler.machine, snapshot: sampler.sample())
      print(try report.json())
      return
    }
    guard Terminal.isInteractive else {
      fail("needs a terminal; use --json for scripts")
    }
    runMonitor(sampler: sampler, options: options)
  }

  private static func runMonitor(sampler: GPUSampler, options: Options) {
    let app = MonitorApp(
      machine: sampler.machine, refreshInterval: options.refreshInterval,
      showsTree: options.showsTree)
    Thread.sleep(forTimeInterval: firstInterval)
    app.update(with: sampler.sample())

    Terminal.start()
    let clock = SuspendingClock()
    var nextSampleTime = clock.now + .seconds(app.refreshInterval)
    var previousFrame: Canvas?
    var nextFullRedrawTime = clock.now + fullRedrawInterval
    while !app.shouldQuit {
      // Without a run loop, nothing else releases what the system frameworks autorelease.
      autoreleasepool {
        if Terminal.consumeSizeChange() {
          previousFrame = nil
        }
        let size = Terminal.size
        let frame = app.draw(width: size.width, height: size.height)
        let redrawsAllRows = clock.now >= nextFullRedrawTime
        if redrawsAllRows {
          nextFullRedrawTime = clock.now + fullRedrawInterval
        }
        Terminal.write(frame.render(replacing: previousFrame, redrawsAllRows: redrawsAllRows))
        previousFrame = frame

        let previousInterval = app.refreshInterval
        guard let keys = Terminal.readKeys(timeout: nextSampleTime - clock.now) else {
          exit(EXIT_SUCCESS)  // The terminal window was closed.
        }
        for key in keys {
          switch key {
          case .control("z"): Terminal.suspend()
          case .control("l"): previousFrame = nil
          default: app.handle(key)
          }
        }

        let now = clock.now
        if app.refreshInterval != previousInterval {
          nextSampleTime = now + .seconds(app.refreshInterval)
        }
        if now >= nextSampleTime {
          if !app.isPaused {
            app.update(with: sampler.sample())
          }
          nextSampleTime = now + .seconds(app.refreshInterval)
        }
      }
    }
  }

  private static func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("gputop: \(message)\n".utf8))
    exit(EXIT_FAILURE)
  }
}
