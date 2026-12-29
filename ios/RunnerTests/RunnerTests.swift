import Foundation
import XCTest

final class RunnerTests: XCTestCase {
  func testApplicationSupportDirectoryIsWritable() throws {
    let directory = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true
    )
    let probe = directory.appendingPathComponent(UUID().uuidString)
    let data = Data("repnote".utf8)
    try data.write(to: probe, options: .atomic)
    defer { try? FileManager.default.removeItem(at: probe) }
    XCTAssertEqual(try Data(contentsOf: probe), data)
  }
}
