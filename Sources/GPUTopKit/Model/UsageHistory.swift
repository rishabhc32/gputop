/// The measurements behind the graphs, from oldest to newest.
struct UsageHistory {
  /// More than the widest terminal can show.
  private static let maximumCount = 2000

  private(set) var utilization: [Double] = []
  private(set) var power: [Double] = []

  /// The energy used since the app started, in joules.
  private var totalEnergy = 0.0
  private var totalSeconds = 0.0

  var averagePower: Double {
    totalSeconds > 0 ? totalEnergy / totalSeconds : 0
  }

  var peakPower: Double {
    power.max() ?? 0
  }

  mutating func record(_ snapshot: GPUSnapshot) {
    Self.append(snapshot.utilization, to: &utilization)
    if let power = snapshot.power {
      let seconds = snapshot.interval / .seconds(1)
      Self.append(power, to: &self.power)
      totalEnergy += power * seconds
      totalSeconds += seconds
    }
  }

  private static func append(_ value: Double, to values: inout [Double]) {
    values.append(value)
    if values.count > maximumCount {
      values.removeFirst(values.count - maximumCount)
    }
  }
}
