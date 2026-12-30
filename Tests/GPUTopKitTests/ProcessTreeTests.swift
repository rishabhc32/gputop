import Testing

@testable import GPUTopKit

struct ProcessTreeTests {
  private let order = ProcessSortOrder(key: .gpuUsage)

  private func outline(
    _ processes: [GPUProcess], showing visible: [GPUProcess]? = nil, collapsed: Set<Int32> = []
  ) -> [String] {
    ProcessTree(processes)
      .rows(showing: visible ?? processes, collapsedPIDs: collapsed, order: order)
      .map { "\($0.treeLines)\($0.process.pid)" }
  }

  @Test func drawsLinesBetweenParentsAndChildren() {
    let processes: [GPUProcess] = [
      .sample(pid: 1), .sample(pid: 2, parentPID: 1), .sample(pid: 3, parentPID: 2),
      .sample(pid: 4, parentPID: 1),
    ]
    #expect(outline(processes) == ["1", "├─ 2", "│  └─ 3", "└─ 4"])
  }

  @Test func sortsBranchesByTheirTotalUsage() {
    let processes: [GPUProcess] = [
      .sample(pid: 1, gpuUsage: 30), .sample(pid: 2), .sample(pid: 3, parentPID: 2, gpuUsage: 50),
    ]
    #expect(outline(processes) == ["2", "└─ 3", "1"])
  }

  @Test func showsTheAncestorsOfVisibleProcesses() {
    let processes: [GPUProcess] = [
      .sample(pid: 1), .sample(pid: 2, parentPID: 1), .sample(pid: 3, parentPID: 1),
    ]
    #expect(outline(processes, showing: [processes[2]]) == ["1", "└─ 3"])
  }

  @Test func collapsedRowShowsTheTotalOfItsBranch() throws {
    let processes: [GPUProcess] = [
      .sample(pid: 1, isConnected: false, cpuUsage: nil, memoryFootprint: 100),
      .sample(pid: 2, parentPID: 1, gpuUsage: 20, gpuTime: .seconds(1), memoryFootprint: nil),
      .sample(pid: 3, parentPID: 2, gpuUsage: 5, cpuUsage: 7, memoryFootprint: 11),
    ]
    let rows = ProcessTree(processes).rows(showing: processes, collapsedPIDs: [1], order: order)
    let row = try #require(rows.first)
    #expect(rows.count == 1)
    #expect(row.treeLines == "+ ")
    #expect(row.process.isConnected)
    #expect(row.process.gpuUsage == 25)
    #expect(row.process.gpuTime == .seconds(1))
    #expect(row.process.cpuUsage == 7)
    #expect(row.process.memoryFootprint == 111)
  }

  @Test func breaksLoops() {
    let processes: [GPUProcess] = [
      .sample(pid: 1, parentPID: 2), .sample(pid: 2, parentPID: 1), .sample(pid: 3, parentPID: 3),
    ]
    #expect(outline(processes) == ["2", "└─ 1", "3"])
  }
}
