import Foundation

/// The clock speeds of the GPU's performance states.
struct GPUClockTable {
  /// The clock speed of each state in MHz, starting with `P1`.
  let clockSpeeds: [Double]

  init(clockSpeeds: [Double]) {
    self.clockSpeeds = clockSpeeds
  }

  /// Reads the table from the power manager.
  init() {
    let table = RegistryEntry.services(named: "pmgr").lazy
      .compactMap { $0.property("voltage-states9", as: Data.self) }
      .map(Self.parse)
      .first { !$0.isEmpty }
    self.init(clockSpeeds: table ?? [])
  }

  var maximum: Double? {
    clockSpeeds.max()
  }

  /// Returns the average clock speed over the time the GPU was active, or `nil` if it was idle or
  /// used a state that isn't in the table.
  func averageClockSpeed(
    during residencies: [GPUPerformanceReport.StateResidency]
  ) -> Double? {
    var activeTicks = 0.0
    var weightedSum = 0.0
    for residency in residencies where residency.stateName != "OFF" && residency.ticks > 0 {
      guard let clockSpeed = clockSpeed(ofState: residency.stateName) else { return nil }
      activeTicks += Double(residency.ticks)
      weightedSum += Double(residency.ticks) * clockSpeed
    }
    return activeTicks > 0 ? weightedSum / activeTicks : nil
  }

  private func clockSpeed(ofState name: String) -> Double? {
    guard name.hasPrefix("P"), let number = Int(name.dropFirst()) else { return nil }
    return clockSpeeds.indices.contains(number - 1) ? clockSpeeds[number - 1] : nil
  }

  /// Parses pairs of 32-bit little-endian numbers: a frequency, then a voltage.
  static func parse(_ data: Data) -> [Double] {
    let numbers = data.withUnsafeBytes { buffer in
      stride(from: 0, through: buffer.count - 8, by: 8).map { offset in
        UInt32(littleEndian: buffer.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
      }
    }
    let frequencies = numbers.filter { $0 > 0 }.map { Double($0) }
    // GPU tables have been in Hz so far, but other tables on the same chips use kHz.
    let isInHertz = (frequencies.max() ?? 0) > 100_000_000
    return frequencies.map { $0 / (isInHertz ? 1_000_000 : 1_000) }
  }
}
