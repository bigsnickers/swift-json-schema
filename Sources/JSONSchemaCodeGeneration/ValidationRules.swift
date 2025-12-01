import Foundation
import JSONSchema

/// Validation rules extracted from JSON schema
public struct ValidationRules {
  // String validations
  public let minLength: Int?
  public let maxLength: Int?
  public let pattern: String?
  public let format: String?
  
  // Number validations
  public let minimum: Double?
  public let maximum: Double?
  public let exclusiveMinimum: Double?
  public let exclusiveMaximum: Double?
  public let multipleOf: Double?
  
  // Array validations
  public let minItems: Int?
  public let maxItems: Int?
  public let uniqueItems: Bool?
  
  // Object validations
  public let minProperties: Int?
  public let maxProperties: Int?
  
  public init(
    minLength: Int? = nil,
    maxLength: Int? = nil,
    pattern: String? = nil,
    format: String? = nil,
    minimum: Double? = nil,
    maximum: Double? = nil,
    exclusiveMinimum: Double? = nil,
    exclusiveMaximum: Double? = nil,
    multipleOf: Double? = nil,
    minItems: Int? = nil,
    maxItems: Int? = nil,
    uniqueItems: Bool? = nil,
    minProperties: Int? = nil,
    maxProperties: Int? = nil
  ) {
    self.minLength = minLength
    self.maxLength = maxLength
    self.pattern = pattern
    self.format = format
    self.minimum = minimum
    self.maximum = maximum
    self.exclusiveMinimum = exclusiveMinimum
    self.exclusiveMaximum = exclusiveMaximum
    self.multipleOf = multipleOf
    self.minItems = minItems
    self.maxItems = maxItems
    self.uniqueItems = uniqueItems
    self.minProperties = minProperties
    self.maxProperties = maxProperties
  }
  
  /// Check if there are any validation rules
  public var hasRules: Bool {
    minLength != nil || maxLength != nil || pattern != nil || format != nil ||
    minimum != nil || maximum != nil || exclusiveMinimum != nil || exclusiveMaximum != nil || multipleOf != nil ||
    minItems != nil || maxItems != nil || uniqueItems != nil ||
    minProperties != nil || maxProperties != nil
  }
  
  /// Extract validation rules from JSON schema dictionary
  public static func extract(from dict: [String: JSONValue]) -> ValidationRules {
    return ValidationRules(
      minLength: dict["minLength"]?.number.flatMap { Int($0) },
      maxLength: dict["maxLength"]?.number.flatMap { Int($0) },
      pattern: dict["pattern"]?.string,
      format: dict["format"]?.string,
      minimum: dict["minimum"]?.number,
      maximum: dict["maximum"]?.number,
      exclusiveMinimum: dict["exclusiveMinimum"]?.number,
      exclusiveMaximum: dict["exclusiveMaximum"]?.number,
      multipleOf: dict["multipleOf"]?.number,
      minItems: dict["minItems"]?.number.flatMap { Int($0) },
      maxItems: dict["maxItems"]?.number.flatMap { Int($0) },
      uniqueItems: dict["uniqueItems"].flatMap { value in
        switch value {
        case .boolean(let bool):
          return bool
        default:
          return nil
        }
      },
      minProperties: dict["minProperties"]?.number.flatMap { Int($0) },
      maxProperties: dict["maxProperties"]?.number.flatMap { Int($0) }
    )
  }
}

extension JSONValue {
  var number: Double? {
    switch self {
    case .number(let value):
      return value
    case .integer(let value):
      return Double(value)
    default:
      return nil
    }
  }
}

