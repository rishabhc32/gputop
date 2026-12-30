import Foundation
import Testing

@testable import GPUTopKit

struct GPUClockTableTests {
  private let table = GPUClockTable(clockSpeeds: [338, 618, 1578])

  private typealias StateResidency = GPUPerformanceReport.StateResidency

  private func residency(_ stateName: String, _ ticks: Int64) -> StateResidency {
    StateResidency(stateName: stateName, ticks: ticks)
  }

  @Test func averagesOverTheActiveTimeOnly() {
    let average = table.averageClockSpeed(during: [
      residency("OFF", 1000), residency("P1", 30), residency("P3", 10),
    ])
    #expect(average == 648)
  }

  @Test func hasNoAverageWhenIdleOrUnknown() {
    #expect(table.averageClockSpeed(during: [residency("OFF", 5), residency("P1", 0)]) == nil)
    #expect(table.averageClockSpeed(during: [residency("P9", 5)]) == nil)
  }

  @Test func parsesFrequenciesInHertz() {
    let numbers: [UInt32] = [0, 125, 338_000_000, 595, 1_578_000_000, 1025]
    let data = numbers.withUnsafeBytes { Data($0) }
    #expect(GPUClockTable.parse(data) == [338, 1578])
    #expect(GPUClockTable.parse(Data()).isEmpty)
  }
}
