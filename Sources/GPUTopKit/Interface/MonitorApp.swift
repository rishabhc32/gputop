import Foundation

/// The interactive monitor: turns keys into state, and state into frames.
final class MonitorApp {
  private enum Mode {
    case browsing
    case help
    case choosingSortKey(selectedIndex: Int)
    case choosingSignal(target: GPUProcess, selectedIndex: Int)
    case searching(query: String)
    case filtering
  }

  private struct Notice {
    let text: String
    let expirationDate = Date(timeIntervalSinceNow: 4)
  }

  static let refreshIntervals = 0.5...10.0
  private static let refreshIntervalStep = 0.5
  private static let linesPerScroll = 3
  private static let sortShortcuts: [Character: ProcessSortKey] = [
    "G": .gpuUsage, "T": .gpuTime, "P": .cpuUsage, "M": .memory, "N": .pid,
  ]

  /// The time between two snapshots, in seconds.
  private(set) var refreshInterval: Double
  private(set) var isPaused = false
  private(set) var shouldQuit = false

  private let machine: Machine
  private var snapshot = GPUSnapshot()
  private var history = UsageHistory()
  private var list: ProcessList
  private var showsCommandLines = false
  private var mode = Mode.browsing
  private var notice: Notice?

  /// The layout of the last frame, to find out what a click hit.
  private var layout: ScreenLayout?

  init(machine: Machine, refreshInterval: Double, showsTree: Bool) {
    self.machine = machine
    self.refreshInterval = refreshInterval
    list = ProcessList(isTree: showsTree)
  }

  func update(with snapshot: GPUSnapshot) {
    self.snapshot = snapshot
    history.record(snapshot)
    list.update(with: snapshot)
  }

  // MARK: - Drawing

  func draw(width: Int, height: Int) -> Canvas {
    var canvas = Canvas(width: width, height: height)
    guard let layout = ScreenLayout(width: width, height: height) else {
      let minimum = "\(ScreenLayout.minimumWidth)x\(ScreenLayout.minimumHeight)"
      canvas.write("Window too small (need \(minimum))", column: 0, row: 0)
      return canvas
    }
    self.layout = layout
    list.scrollToSelection(visibleRowCount: layout.visibleRowCount)

    TitleView(machine: machine, date: snapshot.date, isPaused: isPaused).draw(on: &canvas)
    MetersView(layout: layout, machine: machine, snapshot: snapshot, history: history)
      .draw(on: &canvas)
    GraphsView(layout: layout, history: history).draw(on: &canvas)
    ProcessTableView(layout: layout, list: list, showsCommandLines: showsCommandLines)
      .draw(on: &canvas)
    footer.draw(on: &canvas)
    drawDialog(on: &canvas)
    return canvas
  }

  private var footer: FooterView {
    let content: FooterView.Content
    if case .searching(let query) = mode {
      content = .prompt(label: "Search", text: query, hint: "F3 next  Enter done  Esc cancel")
    } else if case .filtering = mode {
      content = .prompt(label: "Filter", text: list.filter, hint: "Enter keep  Esc clear")
    } else if let notice, notice.expirationDate > Date() {
      content = .notice(notice.text)
    } else {
      content = .functionKeys
    }
    return FooterView(content: content, list: list)
  }

  private func drawDialog(on canvas: inout Canvas) {
    switch mode {
    case .help:
      HelpDialog().draw(on: &canvas)
    case .choosingSortKey(let selectedIndex):
      MenuDialog(
        title: "Sort by", items: ProcessSortKey.allCases.map(\.title),
        selectedIndex: selectedIndex, hint: "Enter select  Esc cancel"
      ).draw(on: &canvas)
    case .choosingSignal(let target, let selectedIndex):
      MenuDialog(
        title: "Signal \(target.name.prefix(24)) (\(target.pid))",
        items: ProcessSignal.all.map(\.menuTitle),
        selectedIndex: selectedIndex, hint: "Enter send  Esc cancel"
      ).draw(on: &canvas)
    case .browsing, .searching, .filtering:
      break
    }
  }

  // MARK: - Input

  func handle(_ key: Key) {
    if key == .control("c") {
      shouldQuit = true
      return
    }
    switch mode {
    case .browsing:
      handleWhileBrowsing(key)
    case .help:
      mode = .browsing
    case .choosingSortKey(let selectedIndex):
      handleMenuKey(key, selectedIndex: selectedIndex, itemCount: ProcessSortKey.allCases.count) {
        .choosingSortKey(selectedIndex: $0)
      } choose: { index in
        let sortKey = ProcessSortKey.allCases[index]
        if sortKey != list.sortOrder.key {
          list.sort(by: sortKey)
        }
      }
    case .choosingSignal(let target, let selectedIndex):
      handleMenuKey(key, selectedIndex: selectedIndex, itemCount: ProcessSignal.all.count) {
        .choosingSignal(target: target, selectedIndex: $0)
      } choose: { index in
        notice = Notice(text: ProcessSignal.all[index].send(to: target))
      }
    case .searching(let query):
      handleWhileSearching(key, query: query)
    case .filtering:
      handleWhileFiltering(key)
    }
  }

  private func handleWhileBrowsing(_ key: Key) {
    switch key {
    case .character("q"), .function(10):
      shouldQuit = true
    case .character("h"), .character("?"), .function(1):
      mode = .help

    case .up, .character("k"):
      list.moveSelection(by: -1)
    case .down, .character("j"):
      list.moveSelection(by: 1)
    case .pageUp:
      list.moveSelection(by: -(layout?.visibleRowCount ?? 1))
    case .pageDown:
      list.moveSelection(by: layout?.visibleRowCount ?? 1)
    case .scroll(let direction):
      list.moveSelection(by: direction * Self.linesPerScroll)
    case .home:
      list.selectTop()
    case .end:
      list.select(list.rows.count - 1)
    case .click(let column, let row):
      handleClick(column: column, row: row)

    case .character("/"), .function(3):
      mode = .searching(query: "")
    case .character("\\"), .function(4):
      mode = .filtering
    case .escape:
      if list.filter.isEmpty {
        list.stopFollowing()
      } else {
        list.clearFilter()
      }

    case .character("t"), .function(5):
      list.toggleTree()
    case .character("+"), .character("="):
      list.expandSelection()
    case .character("-"):
      list.collapseSelection()
    case .backspace:
      list.collapseParentOfSelection()
    case .character("*"):
      list.toggleAllBranches()

    case .character(">"), .function(6):
      let index = ProcessSortKey.allCases.firstIndex(of: list.sortOrder.key) ?? 0
      mode = .choosingSortKey(selectedIndex: index)
    case .character("I"):
      list.reverseSortOrder()
    case .character("i"), .function(7):
      list.toggleIdleProcesses()
    case .character("p"):
      showsCommandLines.toggle()

    case .character("x"), .function(9):
      if let target = list.selectedProcess {
        list.select(list.selectedIndex)  // Keep it in view while the dialog is open.
        mode = .choosingSignal(target: target, selectedIndex: 0)
      }
    case .character("Z"):
      isPaused.toggle()
    case .character("]"):
      changeRefreshInterval(by: Self.refreshIntervalStep)
    case .character("["):
      changeRefreshInterval(by: -Self.refreshIntervalStep)

    case .character(let character):
      if let sortKey = Self.sortShortcuts[character] {
        list.sort(by: sortKey)
      }
    case .left, .right, .enter, .function, .control:
      break
    }
  }

  private func handleClick(column: Int, row: Int) {
    guard let layout else { return }
    if row == layout.tableHeaderRow {
      if let sortKey = layout.sortKey(atColumn: column) {
        list.sort(by: sortKey)
      }
    } else if let offset = layout.tableRowOffset(at: row) {
      let index = list.firstVisibleIndex + offset
      if list.rows.indices.contains(index) {
        list.select(index)
      }
    } else if row == layout.footerRow, let key = footer.key(atColumn: column) {
      handleWhileBrowsing(key)
    }
  }

  private func handleMenuKey(
    _ key: Key, selectedIndex: Int, itemCount: Int, select: (Int) -> Mode, choose: (Int) -> Void
  ) {
    switch key {
    case .up, .character("k"), .scroll(-1):
      mode = select((selectedIndex + itemCount - 1) % itemCount)
    case .down, .character("j"), .scroll(1):
      mode = select((selectedIndex + 1) % itemCount)
    case .enter:
      choose(selectedIndex)
      mode = .browsing
    case .escape, .character("q"), .function(10):
      mode = .browsing
    default:
      break
    }
  }

  private func handleWhileSearching(_ key: Key, query: String) {
    switch key {
    case .enter, .escape:
      mode = .browsing
    case .up:
      list.moveSelection(by: -1)
    case .down:
      list.moveSelection(by: 1)
    case .function(3):
      list.selectMatch(for: query, from: list.selectedIndex + 1)
    default:
      guard let query = Self.edit(query, with: key) else { return }
      mode = .searching(query: query)
      list.selectMatch(for: query, from: list.selectedIndex)
    }
  }

  private func handleWhileFiltering(_ key: Key) {
    switch key {
    case .enter:
      mode = .browsing
    case .escape:
      list.setFilter("")
      mode = .browsing
    case .up:
      list.moveSelection(by: -1)
    case .down:
      list.moveSelection(by: 1)
    default:
      if let filter = Self.edit(list.filter, with: key) {
        list.setFilter(filter)
      }
    }
  }

  /// Returns the text after a key press, or `nil` if the key doesn't change it.
  private static func edit(_ text: String, with key: Key) -> String? {
    switch key {
    case .character(let character): text + String(character)
    case .backspace: text.isEmpty ? nil : String(text.dropLast())
    default: nil
    }
  }

  private func changeRefreshInterval(by change: Double) {
    let limits = Self.refreshIntervals
    refreshInterval = min(max(limits.lowerBound, refreshInterval + change), limits.upperBound)
    notice = Notice(text: "Refresh every \(Format.decimal(refreshInterval)) s")
  }
}
