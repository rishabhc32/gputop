import Darwin

/// A row of the process table.
struct ProcessRow: Equatable {
  let process: GPUProcess

  /// The lines that connect the row to its parent, such as `│  └─ `.
  var treeLines = ""
}

/// Arranges processes under the processes they belong to.
struct ProcessTree {
  private struct Node {
    let process: GPUProcess
    let children: [Node]

    /// The process with the usage of all its descendants added.
    let total: GPUProcess

    init(_ process: GPUProcess, children: [Node]) {
      self.process = process
      self.children = children
      total = children.reduce(into: process) { total, child in
        total.addUsage(of: child.total)
      }
    }

    func isCollapsed(in collapsedPIDs: Set<pid_t>) -> Bool {
      !children.isEmpty && collapsedPIDs.contains(process.pid)
    }

    func row(isCollapsed: Bool, treeLines: String) -> ProcessRow {
      ProcessRow(process: isCollapsed ? total : process, treeLines: treeLines)
    }
  }

  private let processes: [pid_t: GPUProcess]
  private let parents: [pid_t: pid_t]

  init(_ processes: [GPUProcess]) {
    self.processes = Dictionary(
      processes.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })
    parents = Self.parents(of: self.processes)
  }

  var pids: Set<pid_t> {
    Set(processes.keys)
  }

  /// The processes that have children.
  var parentPIDs: Set<pid_t> {
    Set(parents.values)
  }

  func parent(of pid: pid_t) -> pid_t? {
    parents[pid]
  }

  /// Returns rows for some processes and all of their ancestors.
  ///
  /// Siblings are sorted by the total usage of their branches. That way the busiest app comes
  /// first, even if one of its helpers does the work.
  ///
  /// - Parameter collapsedPIDs: Processes whose descendants are hidden. Their rows show the total
  ///   usage of the branch.
  func rows(
    showing visibleProcesses: [GPUProcess], collapsedPIDs: Set<pid_t>, order: ProcessSortOrder
  ) -> [ProcessRow] {
    var roots: [pid_t] = []
    var children: [pid_t: [pid_t]] = [:]
    for pid in Set(visibleProcesses.flatMap { lineage(of: $0.pid) }) {
      if let parent = parents[pid] {
        children[parent, default: []].append(pid)
      } else {
        roots.append(pid)
      }
    }

    var rows: [ProcessRow] = []
    for root in nodes(for: roots, children: children, order: order) {
      let isCollapsed = root.isCollapsed(in: collapsedPIDs)
      rows.append(root.row(isCollapsed: isCollapsed, treeLines: isCollapsed ? "+ " : ""))
      if !isCollapsed {
        appendRows(for: root.children, indentation: "", collapsedPIDs: collapsedPIDs, to: &rows)
      }
    }
    return rows
  }

  /// Returns a process and its ancestors, starting with the process.
  private func lineage(of pid: pid_t) -> some Sequence<pid_t> {
    sequence(first: pid) { parents[$0] }
  }

  private func nodes(
    for pids: [pid_t], children: [pid_t: [pid_t]], order: ProcessSortOrder
  ) -> [Node] {
    pids
      .compactMap { pid in
        processes[pid].map { process in
          Node(process, children: nodes(for: children[pid] ?? [], children: children, order: order))
        }
      }
      .sorted { order.areInOrder($0.total, $1.total) }
  }

  private func appendRows(
    for nodes: [Node], indentation: String, collapsedPIDs: Set<pid_t>, to rows: inout [ProcessRow]
  ) {
    for (index, node) in nodes.enumerated() {
      let isLast = index == nodes.count - 1
      let isCollapsed = node.isCollapsed(in: collapsedPIDs)
      let connector = (isLast ? "└" : "├") + (isCollapsed ? "+ " : "─ ")
      rows.append(node.row(isCollapsed: isCollapsed, treeLines: indentation + connector))
      if !isCollapsed {
        appendRows(
          for: node.children, indentation: indentation + (isLast ? "   " : "│  "),
          collapsedPIDs: collapsedPIDs, to: &rows)
      }
    }
  }

  /// Returns the parent of each process, leaving out links that would close a loop.
  private static func parents(of processes: [pid_t: GPUProcess]) -> [pid_t: pid_t] {
    var parents: [pid_t: pid_t] = [:]
    for pid in processes.keys.sorted() {
      guard let parent = processes[pid]?.parentPID, processes[parent] != nil else { continue }
      let closesLoop = sequence(first: parent) { parents[$0] }.contains(pid)
      if !closesLoop {
        parents[pid] = parent
      }
    }
    return parents
  }
}
