import Foundation

/// Property wrapper for validating strings
@propertyWrapper
public struct ValidatedString: Codable {
  private var value: String
  private let minLength: Int?
  private let maxLength: Int?
  private let pattern: String?
  private let format: String?
  
  public init(
    wrappedValue: String,
    minLength: Int? = nil,
    maxLength: Int? = nil,
    pattern: String? = nil,
    format: String? = nil
  ) {
    self.value = wrappedValue
    self.minLength = minLength
    self.maxLength = maxLength
    self.pattern = pattern
    self.format = format
    validate()
  }
  
  public var wrappedValue: String {
    get { value }
    set {
      value = newValue
      validate()
    }
  }
  
  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let decodedValue = try container.decode(String.self)
    // Note: Validation parameters are not preserved during Codable decoding
    // They should be set via the initializer if validation is needed
    self.init(wrappedValue: decodedValue)
  }
  
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(value)
  }
  
  private func validate() {
    if let minLength = minLength, value.count < minLength {
      fatalError("String length \(value.count) is less than minimum \(minLength)")
    }
    if let maxLength = maxLength, value.count > maxLength {
      fatalError("String length \(value.count) exceeds maximum \(maxLength)")
    }
    if let pattern = pattern {
      let regex = try! NSRegularExpression(pattern: pattern)
      let range = NSRange(value.startIndex..., in: value)
      if regex.firstMatch(in: value, range: range) == nil {
        fatalError("String '\(value)' does not match pattern '\(pattern)'")
      }
    }
    // Format validation would go here (email, uri, date-time, etc.)
  }
}

/// Property wrapper for validating integers
@propertyWrapper
public struct ValidatedInt: Codable {
  private var value: Int
  private let minimum: Int?
  private let maximum: Int?
  private let exclusiveMinimum: Int?
  private let exclusiveMaximum: Int?
  private let multipleOf: Int?
  
  public init(
    wrappedValue: Int,
    minimum: Int? = nil,
    maximum: Int? = nil,
    exclusiveMinimum: Int? = nil,
    exclusiveMaximum: Int? = nil,
    multipleOf: Int? = nil
  ) {
    self.value = wrappedValue
    self.minimum = minimum
    self.maximum = maximum
    self.exclusiveMinimum = exclusiveMinimum
    self.exclusiveMaximum = exclusiveMaximum
    self.multipleOf = multipleOf
    validate()
  }
  
  public var wrappedValue: Int {
    get { value }
    set {
      value = newValue
      validate()
    }
  }
  
  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let decodedValue = try container.decode(Int.self)
    // Note: Validation parameters are not preserved during Codable decoding
    // They should be set via the initializer if validation is needed
    self.init(wrappedValue: decodedValue)
  }
  
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(value)
  }
  
  private func validate() {
    if let minimum = minimum, value < minimum {
      fatalError("Value \(value) is less than minimum \(minimum)")
    }
    if let maximum = maximum, value > maximum {
      fatalError("Value \(value) exceeds maximum \(maximum)")
    }
    if let exclusiveMinimum = exclusiveMinimum, value <= exclusiveMinimum {
      fatalError("Value \(value) must be greater than \(exclusiveMinimum)")
    }
    if let exclusiveMaximum = exclusiveMaximum, value >= exclusiveMaximum {
      fatalError("Value \(value) must be less than \(exclusiveMaximum)")
    }
    if let multipleOf = multipleOf, value % multipleOf != 0 {
      fatalError("Value \(value) is not a multiple of \(multipleOf)")
    }
  }
}

/// Property wrapper for validating doubles
@propertyWrapper
public struct ValidatedDouble: Codable {
  private var value: Double
  private let minimum: Double?
  private let maximum: Double?
  private let exclusiveMinimum: Double?
  private let exclusiveMaximum: Double?
  private let multipleOf: Double?
  
  public init(
    wrappedValue: Double,
    minimum: Double? = nil,
    maximum: Double? = nil,
    exclusiveMinimum: Double? = nil,
    exclusiveMaximum: Double? = nil,
    multipleOf: Double? = nil
  ) {
    self.value = wrappedValue
    self.minimum = minimum
    self.maximum = maximum
    self.exclusiveMinimum = exclusiveMinimum
    self.exclusiveMaximum = exclusiveMaximum
    self.multipleOf = multipleOf
    validate()
  }
  
  public var wrappedValue: Double {
    get { value }
    set {
      value = newValue
      validate()
    }
  }
  
  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let decodedValue = try container.decode(Double.self)
    // Note: Validation parameters are not preserved during Codable decoding
    // They should be set via the initializer if validation is needed
    self.init(wrappedValue: decodedValue)
  }
  
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(value)
  }
  
  private func validate() {
    if let minimum = minimum, value < minimum {
      fatalError("Value \(value) is less than minimum \(minimum)")
    }
    if let maximum = maximum, value > maximum {
      fatalError("Value \(value) exceeds maximum \(maximum)")
    }
    if let exclusiveMinimum = exclusiveMinimum, value <= exclusiveMinimum {
      fatalError("Value \(value) must be greater than \(exclusiveMinimum)")
    }
    if let exclusiveMaximum = exclusiveMaximum, value >= exclusiveMaximum {
      fatalError("Value \(value) must be less than \(exclusiveMaximum)")
    }
    if let multipleOf = multipleOf {
      let remainder = value.truncatingRemainder(dividingBy: multipleOf)
      if abs(remainder) > 0.0001 {
        fatalError("Value \(value) is not a multiple of \(multipleOf)")
      }
    }
  }
}

/// Property wrapper for validating arrays
@propertyWrapper
public struct ValidatedArray<Element>: Codable where Element: Codable {
  private var value: [Element]
  private let minItems: Int?
  private let maxItems: Int?
  private let uniqueItems: Bool?
  
  public init(
    wrappedValue: [Element],
    minItems: Int? = nil,
    maxItems: Int? = nil,
    uniqueItems: Bool? = nil
  ) {
    self.value = wrappedValue
    self.minItems = minItems
    self.maxItems = maxItems
    self.uniqueItems = uniqueItems
    validate()
  }
  
  public var wrappedValue: [Element] {
    get { value }
    set {
      value = newValue
      validate()
    }
  }
  
  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let decodedValue = try container.decode([Element].self)
    // Note: Validation parameters are not preserved during Codable decoding
    // They should be set via the initializer if validation is needed
    self.init(wrappedValue: decodedValue)
  }
  
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(value)
  }
  
  private func validate() {
    if let minItems = minItems, value.count < minItems {
      fatalError("Array count \(value.count) is less than minimum \(minItems)")
    }
    if let maxItems = maxItems, value.count > maxItems {
      fatalError("Array count \(value.count) exceeds maximum \(maxItems)")
    }
    if uniqueItems == true {
      // Check for duplicates by converting to hashable representation
      var seen = Set<String>()
      for item in value {
        let itemStr = "\(item)"
        if seen.contains(itemStr) {
          fatalError("Array contains duplicate items")
        }
        seen.insert(itemStr)
      }
    }
  }
}

