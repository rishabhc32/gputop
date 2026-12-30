import Testing

@testable import GPUTopKit

struct ProcessListTests {
  private func list(_ processes: [GPUProcess], isTree: Bool = true) -> ProcessList {
    var list = ProcessList(isTree: isTree)
    list.update(with: GPUSnapshot(processes: processes))
    return list
  }

  @Test func selectionStaysAtTheTopUntilTheUserSelectsSomething() {
    var list = list([.sample(pid: 1, gpuUsage: 9), .sample(pid: 2, gpuUsage: 1)], isTree: false)
    #expect(list.selectedProcess?.pid == 1)

    let snapshot = GPUSnapshot(processes: [
      .sample(pid: 1, gpuUsage: 1), .sample(pid: 2, gpuUsage: 9),
    ])
    list.update(with: snapshot)
    #expect(list.selectedProcess?.pid == 2)
  }

  @Test func selectionFollowsTheProcessTheUserSelected() {
    var list = list([.sample(pid: 1, gpuUsage: 9), .sample(pid: 2, gpuUsage: 1)], isTree: false)
    list.select(1)
    let snapshot = GPUSnapshot(processes: [
      .sample(pid: 1), .sample(pid: 2, gpuUsage: 50), .sample(pid: 3, gpuUsage: 70),
    ])
    list.update(with: snapshot)
    #expect(list.selectedIndex == 1)
    #expect(list.selectedProcess?.pid == 2)
  }

  /// Otherwise, F9 would send the signal to the parent.
  @Test func filteringTheTreeSelectsTheMatchAndNotItsParent() {
    var list = list([.sample(pid: 1), .sample(pid: 2, parentPID: 1, name: "helper")])
    list.setFilter("helper")
    #expect(list.rows.map(\.process.pid) == [1, 2])
    #expect(list.selectedProcess?.pid == 2)
  }

  @Test func collapsingTheParentMovesTheSelectionThere() {
    var list = list([.sample(pid: 1), .sample(pid: 2, parentPID: 1)])
    list.select(1)
    list.collapseParentOfSelection()
    #expect(list.rows.map(\.process.pid) == [1])
    #expect(list.selectedProcess?.pid == 1)

    list.expandSelection()
    #expect(list.rows.count == 2)
  }

  @Test func hidesIdleProcesses() {
    var list = list([.sample(pid: 1), .sample(pid: 2, gpuUsage: 3)], isTree: false)
    list.toggleIdleProcesses()
    #expect(list.rows.map(\.process.pid) == [2])
  }

  @Test func sortingByTheSameKeyAgainReversesTheOrder() {
    var list = list([.sample(pid: 1), .sample(pid: 2), .sample(pid: 3)], isTree: false)
    list.sort(by: .pid)
    #expect(list.rows.map(\.process.pid) == [1, 2, 3])
    list.sort(by: .pid)
    #expect(list.rows.map(\.process.pid) == [3, 2, 1])
  }

  @Test func searchContinuesFromTheTop() {
    var list = list(
      [.sample(pid: 1, name: "match"), .sample(pid: 2), .sample(pid: 3)], isTree: false)
    list.select(2)
    list.selectMatch(for: "match", from: 2)
    #expect(list.selectedProcess?.pid == 1)
  }

  @Test func scrollsJustFarEnough() {
    var list = list((1...20).map { .sample(pid: $0) }, isTree: false)
    list.select(9)
    list.scrollToSelection(visibleRowCount: 5)
    #expect(list.firstVisibleIndex == 5)
    list.select(7)
    list.scrollToSelection(visibleRowCount: 5)
    #expect(list.firstVisibleIndex == 5)
  }

  @Test func handlesAnEmptyList() {
    var list = list([])
    list.moveSelection(by: 1)
    list.selectMatch(for: "x", from: 0)
    list.scrollToSelection(visibleRowCount: 5)
    #expect(list.selectedProcess == nil)
    #expect(list.selectedIndex == 0)
  }
}
