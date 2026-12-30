import Testing

@testable import GPUTopKit

struct OptionsTests {
  @Test func usesDefaults() throws {
    let options = try Options(parsing: [])
    #expect(options.refreshInterval == 1)
    #expect(options.showsTree)
    #expect(!options.printsJSON)
  }

  @Test func parsesOptions() throws {
    let options = try Options(parsing: ["-l", "-d", "2.5", "--json"])
    #expect(options.refreshInterval == 2.5)
    #expect(!options.showsTree)
    #expect(options.printsJSON)
  }

  @Test(arguments: [["-d"], ["-d", "0"], ["-d", "abc"], ["--unknown"]])
  func rejectsInvalidArguments(arguments: [String]) {
    #expect(throws: UsageError.self) { try Options(parsing: arguments) }
  }
}
