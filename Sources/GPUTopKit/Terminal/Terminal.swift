import Darwin

/// The terminal the app runs in.
///
/// There's only one, and signal handlers have to restore it, so its state is static. Everything
/// apart from the signal handlers runs on the main thread.
enum Terminal {
  private static let enterSequence = "\u{1B}[?1049h\u{1B}[?25l\u{1B}[?1000h\u{1B}[?1006h"
  private static let leaveSequence: StaticString =
    "\u{1B}[?1006l\u{1B}[?1000l\u{1B}[?25h\u{1B}[0m\u{1B}[?1049l"

  nonisolated(unsafe) private static var originalAttributes = termios()
  nonisolated(unsafe) private static var isActive = false
  nonisolated(unsafe) private static var sizeChanged: sig_atomic_t = 0

  static var isInteractive: Bool {
    isatty(STDIN_FILENO) == 1 && isatty(STDOUT_FILENO) == 1
  }

  static var size: (width: Int, height: Int) {
    var size = winsize()
    guard ioctl(STDOUT_FILENO, TIOCGWINSZ, &size) == 0, size.ws_col > 0, size.ws_row > 0 else {
      return (80, 24)
    }
    return (Int(size.ws_col), Int(size.ws_row))
  }

  /// Switches to full-screen mode until the process ends, however it ends.
  static func start() {
    tcgetattr(STDIN_FILENO, &originalAttributes)
    enter()
    atexit { Terminal.leave() }
    signal(SIGWINCH) { _ in Terminal.sizeChanged = 1 }
    for number in [SIGHUP, SIGINT, SIGQUIT, SIGTERM] {
      signal(number) { number in
        Terminal.leave()
        _exit(128 + number)
      }
    }
  }

  /// Returns to the shell until the user brings the app back to the foreground.
  static func suspend() {
    leave()
    kill(getpid(), SIGSTOP)
    enter()
    sizeChanged = 1
  }

  /// Returns whether the size changed since the previous call.
  static func consumeSizeChange() -> Bool {
    defer { sizeChanged = 0 }
    return sizeChanged != 0
  }

  static func write(_ text: String) {
    var remaining = Array(text.utf8)[...]
    while !remaining.isEmpty {
      let count = remaining.withUnsafeBytes {
        Darwin.write(STDOUT_FILENO, $0.baseAddress, $0.count)
      }
      if count > 0 {
        remaining = remaining.dropFirst(count)
      } else if errno != EINTR && errno != EAGAIN {
        return
      }
    }
  }

  /// Waits for input.
  ///
  /// - Returns: The keys pressed, or `nil` if the terminal closed. It's empty after the timeout.
  static func readKeys(timeout: Duration) -> [Key]? {
    var descriptor = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
    let milliseconds = max(0, timeout / .milliseconds(1)).rounded(.up)
    guard poll(&descriptor, 1, Int32(milliseconds)) > 0 else { return [] }

    var buffer = [UInt8](repeating: 0, count: 1024)
    let count = read(STDIN_FILENO, &buffer, buffer.count)
    if count < 0 && (errno == EINTR || errno == EAGAIN) {
      return []
    }
    return count > 0 ? KeyDecoder.decode(Array(buffer.prefix(count))) : nil
  }

  private static func enter() {
    var attributes = originalAttributes
    cfmakeraw(&attributes)
    tcsetattr(STDIN_FILENO, TCSAFLUSH, &attributes)
    isActive = true
    write(enterSequence)
  }

  /// Restores the terminal. Signal handlers call this, so it may only use async-signal-safe calls.
  private static func leave() {
    guard isActive else { return }
    isActive = false
    _ = Darwin.write(STDOUT_FILENO, leaveSequence.utf8Start, leaveSequence.utf8CodeUnitCount)
    tcsetattr(STDIN_FILENO, TCSANOW, &originalAttributes)
  }
}
