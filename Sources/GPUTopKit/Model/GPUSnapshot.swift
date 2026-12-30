import Foundation

/// Everything measured in one refresh interval.
struct GPUSnapshot {
  var date = Date()

  /// The time since the previous snapshot.
  var interval = Duration.zero

  /// The share of the interval in which the GPU was active, in percent.
  var utilization = 0.0

  /// The driver's figure for fragment work, in percent. It leaves out compute work.
  var rendererUtilization: Double?

  /// The driver's figure for vertex work, in percent. It leaves out compute work.
  var tilerUtilization: Double?

  /// The average clock speed while the GPU was active, in MHz, or `nil` if it was idle.
  var clockSpeed: Double?

  /// The average power draw in watts.
  var power: Double?

  /// The average of the GPU's temperature sensors, in degrees Celsius.
  var averageTemperature: Double?

  /// The hottest of the GPU's temperature sensors, in degrees Celsius.
  var highestTemperature: Double?

  /// The speed of each fan in revolutions per minute.
  var fanSpeeds: [Double] = []

  var memoryInUse: UInt64 = 0
  var memoryAllocated: UInt64 = 0

  /// The processes with an open connection to the GPU.
  var processes: [GPUProcess] = []

  /// The parents of `processes` that have no connection to the GPU themselves.
  var unconnectedParents: [GPUProcess] = []
}
