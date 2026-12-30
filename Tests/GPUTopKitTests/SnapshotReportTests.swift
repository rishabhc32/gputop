import Foundation
import Testing

@testable import GPUTopKit

struct SnapshotReportTests {
  @Test func writesValuesAndNulls() throws {
    let machine = Machine(
      chipName: "Apple M4 Pro", gpuCoreCount: 16, memorySize: 24 << 30, systemVersion: "macOS 27",
      maximumClockSpeed: 1578)
    let snapshot = GPUSnapshot(
      interval: .seconds(1), utilization: 12.3456, power: 2.5, memoryInUse: 1 << 30,
      processes: [
        .sample(pid: 1, gpuUsage: 3, gpuTime: .milliseconds(1500), memoryFootprint: 78_119_512),
        .sample(pid: 2, cpuUsage: nil, memoryFootprint: nil),
      ])
    let json = try SnapshotReport(machine: machine, snapshot: snapshot).json()
    let report = try #require(
      JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    #expect(report["utilization_pct"] as? Double == 12.35)
    #expect(report["power_w"] as? Double == 2.5)
    #expect(report["memory_used_bytes"] as? Int == 1 << 30)
    #expect(report["frequency_mhz"] is NSNull)

    let processes = try #require(report["processes"] as? [[String: Any]])
    #expect(processes.map { $0["pid"] as? Int } == [1, 2])
    #expect(processes[0]["gpu_time_s"] as? Double == 1.5)
    #expect(processes[0]["memory_bytes"] as? Int == 78_119_512)
    #expect(processes[1]["memory_bytes"] is NSNull)
    #expect(processes[1]["cpu_pct"] is NSNull)
  }
}
