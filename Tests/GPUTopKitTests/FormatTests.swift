import Testing

@testable import GPUTopKit

struct FormatTests {
  @Test(
    arguments: [
      (900, "1K"), (512 << 10, "512K"), (83 << 20, "83M"), (24 << 30, "24G"),
      (1_288_490_189, "1.2G"), (128 << 30, "128G"),
    ] as [(UInt64, String)])
  func formatsByteCount(count: UInt64, text: String) {
    #expect(Format.byteCount(count) == text)
  }

  @Test(
    arguments: [
      (.zero, "0:00.00"), (.milliseconds(1239), "0:01.23"), (.milliseconds(3_599_990), "59:59.99"),
      (.seconds(6285), "1:44:45"),
    ] as [(Duration, String)])
  func formatsDuration(duration: Duration, text: String) {
    #expect(Format.duration(duration) == text)
  }
}
