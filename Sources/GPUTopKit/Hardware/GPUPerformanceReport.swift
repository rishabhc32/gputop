import CPrivateAPIs
import Foundation

/// Measures how long the GPU spends in each performance state and how much energy it uses.
final class GPUPerformanceReport {
  struct Measurement {
    /// The energy used, in joules.
    var energy: Double?
    var residencies: [StateResidency] = []
  }

  /// The time spent in a performance state. `OFF` is idle; `P1` and up are increasing clock speeds.
  struct StateResidency {
    let stateName: String
    let ticks: Int64
  }

  private static let channelsKey = "IOReportChannels"
  private static let energyGroup = "Energy Model"
  private static let statesChannel = "GPUPH"

  /// The energy counters, best first. Older chips only have the second, which is less precise.
  private static let energyChannels = ["GPU Energy", "GPU"]

  private static let joulesPerUnit = ["nJ": 1e-9, "uJ": 1e-6, "mJ": 1e-3, "J": 1]

  private let subscription: IOReportSubscriptionRef
  private let channels: CFMutableDictionary
  private var previousSamples: CFDictionary?

  init?() {
    guard
      let requestedChannels = IOReportCopyChannelsInGroup(
        "GPU Stats" as CFString, "GPU Performance States" as CFString, 0, 0, 0)
    else { return nil }
    let energyChannels = IOReportCopyChannelsInGroup(Self.energyGroup as CFString, nil, 0, 0, 0)
    if let energyChannels {
      IOReportMergeChannels(requestedChannels, energyChannels, nil)
    }
    Self.removeUnusedChannels(from: requestedChannels)

    var subscribedChannels: CFMutableDictionary?
    guard
      let subscription = IOReportCreateSubscription(
        nil, requestedChannels, &subscribedChannels, 0, nil),
      let subscribedChannels
    else { return nil }
    self.subscription = subscription
    self.channels = subscribedChannels
  }

  /// Returns what happened since the previous call. The first call returns an empty measurement.
  func measure() -> Measurement {
    guard let samples = IOReportCreateSamples(subscription, channels, nil) else {
      return Measurement()
    }
    defer { previousSamples = samples }
    guard
      let previousSamples,
      let delta = IOReportCreateSamplesDelta(previousSamples, samples, nil) as? [String: Any],
      let channels = delta[Self.channelsKey] as? [CFDictionary]
    else { return Measurement() }

    var measurement = Measurement()
    var energyByChannel: [String: Double] = [:]
    for channel in channels {
      guard let name = IOReportChannelGetChannelName(channel) as String? else { continue }
      if IOReportChannelGetGroup(channel) as String? == Self.energyGroup {
        energyByChannel[name] = energy(of: channel)
      } else if name == Self.statesChannel {
        measurement.residencies = residencies(of: channel)
      }
    }
    measurement.energy = Self.energyChannels.lazy.compactMap { energyByChannel[$0] }.first
    return measurement
  }

  /// Removes the counters of other components. There are hundreds, and reading them takes time.
  private static func removeUnusedChannels(from channels: CFMutableDictionary) {
    let dictionary = channels as NSMutableDictionary
    let allChannels = dictionary[channelsKey] as? [CFDictionary] ?? []
    dictionary[channelsKey] = allChannels.filter { channel in
      guard let name = IOReportChannelGetChannelName(channel) as String? else { return false }
      return name == statesChannel || energyChannels.contains(name)
    }
  }

  private func energy(of channel: CFDictionary) -> Double? {
    let unit = (IOReportChannelGetUnitLabel(channel) as String?) ?? ""
    guard let scale = Self.joulesPerUnit[unit.trimmingCharacters(in: .whitespaces)] else {
      return nil
    }
    return Double(max(0, IOReportSimpleGetIntegerValue(channel, 0))) * scale
  }

  private func residencies(of channel: CFDictionary) -> [StateResidency] {
    (0..<IOReportStateGetCount(channel)).map { index in
      StateResidency(
        stateName: (IOReportStateGetNameForIndex(channel, index) as String?) ?? "",
        ticks: max(0, IOReportStateGetResidency(channel, index)))
    }
  }
}
