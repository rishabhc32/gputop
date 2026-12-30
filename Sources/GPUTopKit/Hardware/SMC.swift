import CPrivateAPIs
import Foundation
import IOKit

/// A connection to the System Management Controller, which owns the temperature and fan sensors.
final class SMC {
  /// A four-character code that names a sensor or a data type, such as `Tg0K` or `flt `.
  struct Code: Hashable {
    let rawValue: UInt32

    init(rawValue: UInt32) {
      self.rawValue = rawValue
    }

    init(_ name: String) {
      rawValue = name.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }

    var name: String {
      let bytes = withUnsafeBytes(of: rawValue.bigEndian, Array.init)
      return String(decoding: bytes, as: UTF8.self)
    }
  }

  private enum Command: UInt8 {
    case readValue = 5
    case readKeyAtIndex = 8
    case readKeyInfo = 9
  }

  private static let messageSelector: UInt32 = 2
  private static let floatType = Code("flt ")

  private let connection: io_connect_t

  init?() {
    guard let connection = RegistryEntry.service(ofClass: "AppleSMC")?.open() else { return nil }
    self.connection = connection
  }

  deinit {
    IOServiceClose(connection)
  }

  /// Returns the keys of all sensors that report floating-point values and satisfy a condition.
  func floatKeys(where isIncluded: (String) -> Bool) -> [Code] {
    (0..<keyCount).compactMap { index -> Code? in
      guard let reply = send(.readKeyAtIndex, index: index) else { return nil }
      let key = Code(rawValue: reply.key)
      guard isIncluded(key.name), let info = send(.readKeyInfo, key: key)?.keyInfo else {
        return nil
      }
      return info.dataType == Self.floatType.rawValue ? key : nil
    }
  }

  func float(for key: Code) -> Double? {
    guard let reply = send(.readValue, key: key, dataSize: 4) else { return nil }
    let value = withUnsafeBytes(of: reply.bytes) { $0.loadUnaligned(as: Float.self) }
    return value.isFinite ? Double(value) : nil
  }

  private var keyCount: UInt32 {
    guard let reply = send(.readValue, key: Code("#KEY"), dataSize: 4) else { return 0 }
    return withUnsafeBytes(of: reply.bytes) {
      UInt32(bigEndian: $0.loadUnaligned(as: UInt32.self))
    }
  }

  private func send(
    _ command: Command, key: Code = Code(rawValue: 0), index: UInt32 = 0, dataSize: UInt32 = 0
  ) -> SMCMessage? {
    var request = SMCMessage()
    request.key = key.rawValue
    request.command = command.rawValue
    request.index = index
    request.keyInfo.dataSize = dataSize

    var reply = SMCMessage()
    var replySize = MemoryLayout<SMCMessage>.size
    let result = IOConnectCallStructMethod(
      connection, Self.messageSelector, &request, MemoryLayout<SMCMessage>.size, &reply, &replySize)
    return result == KERN_SUCCESS && reply.result == 0 ? reply : nil
  }
}
