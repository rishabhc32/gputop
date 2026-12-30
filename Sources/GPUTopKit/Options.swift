/// The command-line options.
struct Options: Equatable {
  static let usage = """
    gputop: htop for the Apple Silicon GPU

    Usage: gputop [-l] [-d SECONDS] [--json]

      -d SECONDS   refresh interval, 0.5 to 10 (default 1)
      -l, --list   start with a flat list instead of the tree
      --json       measure for one interval, print a JSON snapshot and exit
      -h, --help   show this help

    Press F1 or h inside the program for the keys.
    """

  var refreshInterval = 1.0
  var showsTree = true
  var printsJSON = false
  var showsHelp = false

  init() {}

  /// Parses the arguments that follow the program's name.
  init(parsing arguments: some Sequence<String>) throws(UsageError) {
    var iterator = arguments.makeIterator()
    while let argument = iterator.next() {
      switch argument {
      case "-h", "--help":
        showsHelp = true
      case "--json":
        printsJSON = true
      case "-l", "--list":
        showsTree = false
      case "-t", "--tree":
        showsTree = true
      case "-d":
        guard
          let interval = iterator.next().flatMap(Double.init),
          MonitorApp.refreshIntervals.contains(interval)
        else { throw UsageError(message: "-d needs a number from 0.5 to 10") }
        refreshInterval = interval
      default:
        throw UsageError(message: "unknown option \(argument)\n\n\(Self.usage)")
      }
    }
  }
}

struct UsageError: Error, Equatable {
  let message: String
}
