import Foundation
import IOKit

/// An entry in the I/O Registry, the kernel's tree of devices and drivers.
final class RegistryEntry {
  private let object: io_registry_entry_t

  /// Creates an entry that takes over the caller's reference to `object`.
  private init(owning object: io_registry_entry_t) {
    self.object = object
  }

  deinit {
    IOObjectRelease(object)
  }

  /// Returns the first service of a driver class or its subclasses.
  static func service(ofClass className: String) -> RegistryEntry? {
    let object = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(className))
    return object == IO_OBJECT_NULL ? nil : RegistryEntry(owning: object)
  }

  /// Returns all services with a name.
  static func services(named name: String) -> [RegistryEntry] {
    var iterator = io_iterator_t()
    let matching = IOServiceNameMatching(name)
    guard
      IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS
    else { return [] }
    return entries(from: iterator)
  }

  var children: [RegistryEntry] {
    var iterator = io_iterator_t()
    guard
      IORegistryEntryGetChildIterator(object, kIOServicePlane, &iterator) == KERN_SUCCESS
    else { return [] }
    return Self.entries(from: iterator)
  }

  /// A number that identifies the entry until the next restart.
  var id: UInt64 {
    var id: UInt64 = 0
    IORegistryEntryGetRegistryEntryID(object, &id)
    return id
  }

  func property<Value>(_ key: String, as type: Value.Type = Value.self) -> Value? {
    let property = IORegistryEntryCreateCFProperty(object, key as CFString, kCFAllocatorDefault, 0)
    return property?.takeRetainedValue() as? Value
  }

  /// Opens a connection to the driver, which the caller has to close.
  func open() -> io_connect_t? {
    var connection = io_connect_t()
    let result = IOServiceOpen(object, mach_task_self_, 0, &connection)
    return result == KERN_SUCCESS ? connection : nil
  }

  private static func entries(from iterator: io_iterator_t) -> [RegistryEntry] {
    defer { IOObjectRelease(iterator) }
    var entries: [RegistryEntry] = []
    while case let object = IOIteratorNext(iterator), object != IO_OBJECT_NULL {
      entries.append(RegistryEntry(owning: object))
    }
    return entries
  }
}
