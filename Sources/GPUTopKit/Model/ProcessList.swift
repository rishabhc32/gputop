import Darwin

/// The rows of the process table, and which of them is selected.
struct ProcessList {
  private(set) var rows: [ProcessRow] = []
  private(set) var selectedIndex = 0
  private(set) var firstVisibleIndex = 0

  private(set) var sortOrder = ProcessSortOrder(key: .gpuUsage)
  private(set) var filter = ""
  private(set) var isTree: Bool
  private(set) var hidesIdleProcesses = false

  private var processes: [GPUProcess] = []
  private var tree = ProcessTree([])
  private var collapsedPIDs: Set<pid_t> = []

  /// The process the user selected. The selection stays on it when the rows change their order.
  ///
  /// It's `nil` until the user selects something, so that the selection stays at the top.
  private var followedPID: pid_t?

  init(isTree: Bool) {
    self.isTree = isTree
  }

  var selectedProcess: GPUProcess? {
    rows.indices.contains(selectedIndex) ? rows[selectedIndex].process : nil
  }

  mutating func update(with snapshot: GPUSnapshot) {
    processes = snapshot.processes
    tree = ProcessTree(snapshot.processes + snapshot.unconnectedParents)
    collapsedPIDs.formIntersection(tree.pids)
    updateRows()
  }

  // MARK: - Selection

  mutating func select(_ index: Int) {
    guard !rows.isEmpty else { return }
    selectedIndex = min(max(0, index), rows.count - 1)
    followedPID = selectedProcess?.pid
  }

  mutating func moveSelection(by offset: Int) {
    select(selectedIndex + offset)
  }

  /// Selects the first row and keeps the selection there, whichever process it shows.
  mutating func selectTop() {
    selectedIndex = 0
    followedPID = nil
  }

  mutating func stopFollowing() {
    followedPID = nil
  }

  /// Selects the first match at or after an index, continuing from the top if there is none.
  mutating func selectMatch(for query: String, from startIndex: Int) {
    guard !query.isEmpty else { return }
    let indices = rows.indices.map { (startIndex + $0) % rows.count }
    if let match = indices.first(where: { rows[$0].process.matches(query) }) {
      select(match)
    }
  }

  /// Scrolls just far enough to show the selected row.
  mutating func scrollToSelection(visibleRowCount: Int) {
    let lastFirstIndex = max(0, rows.count - visibleRowCount)
    firstVisibleIndex = min(firstVisibleIndex, lastFirstIndex)
    firstVisibleIndex = min(firstVisibleIndex, selectedIndex)
    firstVisibleIndex = max(firstVisibleIndex, selectedIndex - visibleRowCount + 1)
  }

  // MARK: - Contents

  /// Sorts by a key, or reverses the order if the rows are already sorted by it.
  mutating func sort(by key: ProcessSortKey) {
    if key == sortOrder.key {
      reverseSortOrder()
    } else {
      sortOrder = ProcessSortOrder(key: key)
      updateRows()
    }
  }

  mutating func reverseSortOrder() {
    sortOrder.isDescending.toggle()
    updateRows()
  }

  mutating func toggleIdleProcesses() {
    hidesIdleProcesses.toggle()
    updateRows()
  }

  /// Shows only the processes that match, and selects the first of them.
  ///
  /// In the tree, the ancestors of a match are listed above it. Selecting the match itself makes
  /// sure that the user doesn't send a signal to one of those by accident.
  mutating func setFilter(_ filter: String) {
    self.filter = filter
    followedPID = nil
    updateRows()
    selectMatch(for: filter, from: 0)
  }

  mutating func clearFilter() {
    filter = ""
    updateRows()
  }

  // MARK: - Tree

  mutating func toggleTree() {
    isTree.toggle()
    updateRows()
  }

  mutating func expandSelection() {
    guard isTree, let pid = selectedProcess?.pid else { return }
    collapsedPIDs.remove(pid)
    followedPID = pid
    updateRows()
  }

  mutating func collapseSelection() {
    guard let pid = selectedProcess?.pid, tree.parentPIDs.contains(pid) else { return }
    collapse(pid)
  }

  mutating func collapseParentOfSelection() {
    guard let pid = selectedProcess?.pid, let parent = tree.parent(of: pid) else { return }
    collapse(parent)
  }

  /// Expands everything, or collapses everything if nothing is collapsed.
  mutating func toggleAllBranches() {
    guard isTree else { return }
    collapsedPIDs = collapsedPIDs.isEmpty ? tree.parentPIDs : []
    updateRows()
  }

  private mutating func collapse(_ pid: pid_t) {
    guard isTree else { return }
    collapsedPIDs.insert(pid)
    followedPID = pid
    updateRows()
  }

  // MARK: - Rows

  private mutating func updateRows() {
    let visibleProcesses = processes.filter { process in
      (!hidesIdleProcesses || process.gpuUsage > 0)
        && (filter.isEmpty || process.matches(filter))
    }
    if isTree {
      rows = tree.rows(
        showing: visibleProcesses, collapsedPIDs: collapsedPIDs, order: sortOrder)
    } else {
      rows = visibleProcesses.sorted(by: sortOrder.areInOrder).map { ProcessRow(process: $0) }
    }
    restoreSelection()
  }

  /// Selects the followed process again. If it was collapsed, selects the branch that contains it.
  private mutating func restoreSelection() {
    while let pid = followedPID {
      if let index = rows.firstIndex(where: { $0.process.pid == pid }) {
        selectedIndex = index
        return
      }
      followedPID = isTree ? tree.parent(of: pid) : nil
    }
    selectedIndex = min(selectedIndex, max(0, rows.count - 1))
  }
}
