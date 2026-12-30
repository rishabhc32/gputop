/// The parts of the hardware and system that don't change while the app runs.
struct Machine {
  let chipName: String
  let gpuCoreCount: Int?
  let memorySize: UInt64
  let systemVersion: String

  /// The GPU's highest clock speed in MHz.
  let maximumClockSpeed: Double?
}
