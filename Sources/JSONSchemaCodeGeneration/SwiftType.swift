import Foundation
import JSONSchema

/// Represents a Swift type that can be generated from a JSON schema.
public enum SwiftType {
  /// A primitive Swift type (String, Int, Double, Bool)
  case primitive(String)
  
  /// An optional type
  indirect case optional(SwiftType)
  
  /// An array type
  indirect case array(SwiftType)
  
  /// A dictionary type
  indirect case dictionary(key: SwiftType, value: SwiftType)
  
  /// A struct type
  case `struct`(name: String, properties: [Property])
  
  /// An enum type
  case `enum`(name: String, cases: [EnumCase])
  
  /// A type reference (for nested types)
  case reference(String)
  
  /// A property in a struct
  public struct Property {
    public let name: String
    public let type: SwiftType
    public let isOptional: Bool
    public let documentation: String?
    public let validationRules: ValidationRules
    
    public init(
      name: String,
      type: SwiftType,
      isOptional: Bool,
      documentation: String? = nil,
      validationRules: ValidationRules = ValidationRules()
    ) {
      self.name = name
      self.type = type
      self.isOptional = isOptional
      self.documentation = documentation
      self.validationRules = validationRules
    }
  }
  
  /// A case in an enum
  public struct EnumCase {
    public let name: String
    public let rawValue: String?
    public let documentation: String?
    
    public init(name: String, rawValue: String? = nil, documentation: String? = nil) {
      self.name = name
      self.rawValue = rawValue
      self.documentation = documentation
    }
  }
  
  /// Returns the Swift type name as a string
  public var typeName: String {
    switch self {
    case .primitive(let name):
      return name
    case .optional(let wrapped):
      return "\(wrapped.typeName)?"
    case .array(let element):
      return "[\(element.typeName)]"
    case .dictionary(let key, let value):
      return "[\(key.typeName): \(value.typeName)]"
    case .struct(let name, _):
      return TypeNamingStrategy.escapeSwiftKeyword(name)
    case .enum(let name, _):
      return TypeNamingStrategy.escapeSwiftKeyword(name)
    case .reference(let name):
      return TypeNamingStrategy.escapeSwiftKeyword(name)
    }
  }
}

