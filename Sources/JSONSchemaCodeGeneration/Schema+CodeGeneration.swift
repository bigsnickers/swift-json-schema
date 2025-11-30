import Foundation
import JSONSchema

extension Schema {
  /// Generate Swift code from this schema
  public func generateSwiftCode(
    configuration: SwiftCodeGenerator.Configuration = SwiftCodeGenerator.Configuration()
  ) throws -> String {
    var generator = SwiftCodeGenerator(configuration: configuration)
    return try generator.generate(from: self)
  }
}

extension JSONValue {
  /// Generate Swift code from a raw JSON schema
  public func generateSwiftCode(
    rootName: String = "Root",
    configuration: SwiftCodeGenerator.Configuration = SwiftCodeGenerator.Configuration()
  ) throws -> String {
    var generator = SwiftCodeGenerator(configuration: configuration)
    return try generator.generate(from: self, rootName: rootName)
  }
}

