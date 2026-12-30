import Foundation

/// Formats values for the screen.
enum Format {
  static func decimal(_ value: Double, fractionDigits: Int = 1) -> String {
    String(format: "%.\(fractionDigits)f", value)
  }

  static func integer(_ value: Double) -> String {
    decimal(value.rounded(), fractionDigits: 0)
  }

  static func percentage(_ value: Double) -> String {
    decimal(value) + "%"
  }

  /// Formats a size like htop does, such as `512K`, `83M` or `1.2G`.
  static func byteCount(_ count: UInt64) -> String {
    let kibibyte = 1024.0
    let mebibyte = kibibyte * 1024
    let gibibyte = mebibyte * 1024
    let size = Double(count)
    if size >= gibibyte {
      let gibibytes = size / gibibyte
      let isWhole = gibibytes == gibibytes.rounded()
      return decimal(gibibytes, fractionDigits: isWhole || gibibytes >= 100 ? 0 : 1) + "G"
    }
    if size >= mebibyte {
      return decimal(size / mebibyte, fractionDigits: 0) + "M"
    }
    return decimal(size / kibibyte, fractionDigits: 0) + "K"
  }

  /// Formats a duration as `m:ss.hh`, or as `h:mm:ss` from one hour.
  static func duration(_ duration: Duration) -> String {
    let (totalSeconds, attoseconds) = duration.components
    let hours = totalSeconds / 3600
    let minutes = totalSeconds / 60 % 60
    let seconds = totalSeconds % 60
    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    let hundredths = attoseconds / 10_000_000_000_000_000
    return String(format: "%d:%02d.%02d", minutes, seconds, hundredths)
  }

  static func time(_ date: Date) -> String {
    let components = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
    return String(
      format: "%02d:%02d:%02d",
      components.hour ?? 0, components.minute ?? 0, components.second ?? 0)
  }
}
