/// The GPU's temperature sensors and the fans.
struct ThermalSensors {
  /// Sensors that are switched off report values outside this range.
  private static let plausibleTemperatures = 5.0...130.0

  private let smc: SMC
  private let temperatureKeys: [SMC.Code]
  private let fanKeys: [SMC.Code]

  init?() {
    guard let smc = SMC() else { return nil }
    self.smc = smc
    // The sensors differ between chips, so look for them instead of listing their names.
    temperatureKeys = smc.floatKeys { $0.hasPrefix("Tg") }
    fanKeys = smc.floatKeys { $0.hasPrefix("F") && $0.hasSuffix("Ac") }
  }

  /// The temperature of each GPU sensor in degrees Celsius.
  func gpuTemperatures() -> [Double] {
    temperatureKeys.compactMap(smc.float).filter(Self.plausibleTemperatures.contains)
  }

  /// The speed of each fan in revolutions per minute.
  func fanSpeeds() -> [Double] {
    fanKeys.compactMap(smc.float)
  }
}
