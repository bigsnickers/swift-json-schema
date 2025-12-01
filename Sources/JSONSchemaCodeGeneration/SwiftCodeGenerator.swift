import Foundation
import JSONSchema

/// Generates Swift code from JSON schemas.
public struct SwiftCodeGenerator {
  /// Configuration for code generation
  public struct Configuration {
    /// Whether to generate Codable conformance
    public var generateCodable: Bool = true
    
    /// Whether to generate documentation comments
    public var generateDocumentation: Bool = true
    
    /// Default naming strategy
    public var defaultNamingStrategy: TypeNamingStrategy = .title
    
    public init(
      generateCodable: Bool = true,
      generateDocumentation: Bool = true,
      defaultNamingStrategy: TypeNamingStrategy = .title
    ) {
      self.generateCodable = generateCodable
      self.generateDocumentation = generateDocumentation
      self.defaultNamingStrategy = defaultNamingStrategy
    }
  }
  
  public var configuration: Configuration
  private var generatedTypes: [String: SwiftType] = [:]
  private var typeCounter: [String: Int] = [:]
  
  public init(configuration: Configuration = Configuration()) {
    self.configuration = configuration
  }
  
  /// Generate Swift code from a JSON schema
  public mutating func generate(from schema: Schema) throws -> String {
    // Encode schema to get raw JSONValue
    let encoder = JSONEncoder()
    let schemaData = try encoder.encode(schema)
    let decoder = JSONDecoder()
    let rawSchema = try decoder.decode(JSONValue.self, from: schemaData)
    
    return try generate(from: rawSchema, rootName: "Root")
  }
  
  /// Generate Swift code from a raw JSON schema value
  public mutating func generate(from rawSchema: JSONValue, rootName: String = "Root") throws -> String {
    generatedTypes.removeAll()
    typeCounter.removeAll()
    
    // Generate types from schema
    let mainType = try generateType(
      from: rawSchema,
      name: rootName,
      path: []
    )
    
    // Collect all generated types
    var allTypes: [SwiftType] = []
    
    // Add nested types first
    for (_, type) in generatedTypes.sorted(by: { $0.key < $1.key }) {
      if case .struct = type {
        allTypes.append(type)
      } else if case .enum = type {
        allTypes.append(type)
      }
    }
    
    // Add main type last if it's a struct or enum
    if case .struct = mainType {
      allTypes.append(mainType)
    } else if case .enum = mainType {
      allTypes.append(mainType)
    }
    // For primitive types, we don't need to wrap them - they're just type names
    
    // Write code
    let writer = CodeWriter()
    return writer.write(allTypes)
  }
  
  /// Generate a Swift type from a JSON schema value
  private mutating func generateType(
    from schemaValue: JSONValue,
    name: String,
    path: [String]
  ) throws -> SwiftType {
    switch schemaValue {
    case .object(let dict):
      return try generateTypeFromObject(
        dict: dict,
        name: name,
        path: path
      )
    case .boolean(let bool):
      // Boolean schema - true means any, false means never
      if bool {
        return .primitive("Any")
      } else {
        throw CodeGenerationError.unsupportedSchema("Boolean schema with value 'false' is not supported")
      }
    default:
      throw CodeGenerationError.invalidSchema("Expected object or boolean schema")
    }
  }
  
  /// Generate type from object schema
  private mutating func generateTypeFromObject(
    dict: [String: JSONValue],
    name: String,
    path: [String]
  ) throws -> SwiftType {
    // Check for $ref
    if let ref = dict["$ref"]?.string {
      return try resolveReference(ref, path: path)
    }
    
    // Check for enum
    if let enumValues = dict["enum"]?.array, !enumValues.isEmpty {
      return try generateEnum(
        from: enumValues,
        name: name,
        path: path,
        dict: dict
      )
    }
    
    // Check for type keyword
    let typeValue = dict["type"]
    
    // Handle oneOf, anyOf, allOf
    if let oneOf = dict["oneOf"]?.array {
      // For now, use the first schema
      if let first = oneOf.first {
        return try generateType(from: first, name: name, path: path)
      }
    }
    
    if let anyOf = dict["anyOf"]?.array {
      if let first = anyOf.first {
        return try generateType(from: first, name: name, path: path)
      }
    }
    
    if let allOf = dict["allOf"]?.array {
      // Merge all schemas
      var merged: [String: JSONValue] = [:]
      for schema in allOf {
        if case .object(let obj) = schema {
          merged.merge(obj) { _, new in new }
        }
      }
      return try generateTypeFromObject(dict: merged, name: name, path: path)
    }
    
    guard let typeValue = typeValue else {
      // No type specified - could be any type
      return .primitive("Any")
    }
    
    // Handle type
    if case .string(let typeString) = typeValue {
      return try generatePrimitiveType(
        type: typeString,
        dict: dict,
        name: name,
        path: path
      )
    } else if case .array(let types) = typeValue {
      // Multiple types allowed - use first one or union
      if let firstType = types.first?.string {
        return try generatePrimitiveType(
          type: firstType,
          dict: dict,
          name: name,
          path: path
        )
      }
    }
    
    return .primitive("Any")
  }
  
  /// Generate primitive type
  private mutating func generatePrimitiveType(
    type: String,
    dict: [String: JSONValue],
    name: String,
    path: [String]
  ) throws -> SwiftType {
    switch type {
    case "string":
      // Check for enum values
      if let enumValues = dict["enum"]?.array {
        return try generateEnum(from: enumValues, name: name, path: path, dict: dict)
      }
      return .primitive("String")
      
    case "integer":
      return .primitive("Int")
      
    case "number":
      return .primitive("Double")
      
    case "boolean":
      return .primitive("Bool")
      
    case "array":
      let itemsSchema = dict["items"] ?? dict["prefixItems"]?.array?.first
      if let itemsSchema = itemsSchema {
        let itemType = try generateType(
          from: itemsSchema,
          name: "\(name)Item",
          path: path + ["items"]
        )
        return .array(itemType)
      }
      return .array(.primitive("Any"))
      
    case "object":
      return try generateStruct(
        from: dict,
        name: name,
        path: path
      )
      
    default:
      return .primitive("Any")
    }
  }
  
  /// Generate struct from object schema
  private mutating func generateStruct(
    from dict: [String: JSONValue],
    name: String,
    path: [String]
  ) throws -> SwiftType {
    let propertiesDict = dict["properties"]?.object ?? [:]
    let required = dict["required"]?.array?.compactMap { $0.string } ?? []
    
    var properties: [SwiftType.Property] = []
    
    for (key, value) in propertiesDict {
      // Always convert property names to camelCase for Swift conventions
      // This handles snake_case, kebab-case, and other formats
      let propertyName = TypeNamingStrategy.swiftPropertyName(from: key)
      let isRequired = required.contains(key)
      
      // Generate type for property
      // Convert property name to PascalCase for nested type name
      let pascalCaseName = propertyName.prefix(1).uppercased() + propertyName.dropFirst()
      let propertyType = try generateType(
        from: value,
        name: "\(name)\(pascalCaseName)",
        path: path + [key]
      )
      
      // Get documentation
      let documentation = configuration.generateDocumentation
        ? (value.object?["description"]?.string ?? value.object?["title"]?.string)
        : nil
      
      // Extract validation rules
      let validationRules = value.object.map { ValidationRules.extract(from: $0) } ?? ValidationRules()
      
      let finalType = isRequired ? propertyType : .optional(propertyType)
      
      properties.append(.init(
        name: propertyName,
        type: finalType,
        isOptional: !isRequired,
        documentation: documentation,
        validationRules: validationRules
      ))
    }
    
    // Handle additionalProperties
    if let additionalProps = dict["additionalProperties"] {
      if case .boolean(let bool) = additionalProps, bool {
        // Any additional properties allowed
        properties.append(.init(
          name: "additionalProperties",
          type: .dictionary(key: .primitive("String"), value: .primitive("Any")),
          isOptional: true,
          documentation: nil
        ))
      } else if case .object = additionalProps {
        // Schema for additional properties
        let valueType = try generateType(
          from: additionalProps,
          name: "\(name)AdditionalProperty",
          path: path + ["additionalProperties"]
        )
        properties.append(.init(
          name: "additionalProperties",
          type: .dictionary(key: .primitive("String"), value: valueType),
          isOptional: true,
          documentation: nil
        ))
      }
    }
    
    // Generate struct name
    let structName = generateTypeName(from: dict, defaultName: name, path: path)
    
    let structType = SwiftType.struct(name: structName, properties: properties)
    
    // Store generated type (only if it's not the root type)
    if !path.isEmpty || structName != "Root" {
      if !generatedTypes.keys.contains(structName) {
        generatedTypes[structName] = structType
      }
      return .reference(structName)
    }
    
    // Return struct directly for root type
    return structType
  }
  
  /// Generate enum from enum values
  private mutating func generateEnum(
    from enumValues: [JSONValue],
    name: String,
    path: [String],
    dict: [String: JSONValue]
  ) throws -> SwiftType {
    var cases: [SwiftType.EnumCase] = []
    
    for enumValue in enumValues {
      let caseName: String
      let rawValue: String?
      let documentation: String?
      
      switch enumValue {
      case .string(let value):
        caseName = TypeNamingStrategy.swiftIdentifier(from: value)
        rawValue = value
        documentation = nil
        
      case .integer(let value):
        caseName = "case\(value)"
        rawValue = String(value)
        documentation = nil
        
      default:
        continue
      }
      
      cases.append(.init(
        name: caseName,
        rawValue: rawValue,
        documentation: documentation
      ))
    }
    
    guard !cases.isEmpty else {
      throw CodeGenerationError.invalidSchema("Enum must have at least one case")
    }
    
    let enumName = generateTypeName(from: dict, defaultName: name, path: path)
    
    let enumType = SwiftType.enum(name: enumName, cases: cases)
    
    // Store generated type (only if it's not the root type)
    if !path.isEmpty || enumName != "Root" {
      if !generatedTypes.keys.contains(enumName) {
        generatedTypes[enumName] = enumType
      }
      return .reference(enumName)
    }
    
    // Return enum directly for root type
    return enumType
  }
  
  /// Generate type name from schema
  private mutating func generateTypeName(
    from dict: [String: JSONValue],
    defaultName: String,
    path: [String]
  ) -> String {
    // Try title first
    if let title = dict["title"]?.string, !title.isEmpty {
      let name = TypeNamingStrategy.swiftIdentifier(from: title)
      return makeUniqueTypeName(name)
    }
    
    // Use default name
    let baseName = TypeNamingStrategy.swiftIdentifier(from: defaultName)
    return makeUniqueTypeName(baseName)
  }
  
  /// Make type name unique
  private mutating func makeUniqueTypeName(_ baseName: String) -> String {
    if let count = typeCounter[baseName] {
      typeCounter[baseName] = count + 1
      return "\(baseName)\(count + 1)"
    } else {
      typeCounter[baseName] = 0
      return baseName
    }
  }
  
  /// Resolve $ref reference
  private mutating func resolveReference(
    _ ref: String,
    path: [String]
  ) throws -> SwiftType {
    // Check if this is an external reference (starts with ../ or /)
    if ref.hasPrefix("../") || ref.hasPrefix("/") || ref.contains("://") {
      // External reference - try to infer type from the reference name
      let refName = ref.split(separator: "/").last?.split(separator: "#").first.map(String.init) ?? ""
      
      // Common patterns: member_id -> String, device_udid -> String, etc.
      let lowercased = refName.lowercased()
      if lowercased.contains("id") || lowercased.contains("udid") || lowercased.contains("token") {
        return .primitive("String")
      } else if lowercased.contains("count") || lowercased.contains("number") {
        return .primitive("Int")
      } else {
        // Default to String for external references
        return .primitive("String")
      }
    }
    
    // Internal reference - return a reference type
    let refName = ref.split(separator: "/").last?.split(separator: "#").last.map(String.init) ?? "ReferencedType"
    return .reference(TypeNamingStrategy.swiftIdentifier(from: refName))
  }
  
  /// Check if a string is a valid Swift identifier
  private func isValidSwiftIdentifier(_ string: String) -> Bool {
    guard !string.isEmpty else { return false }
    
    // First character must be letter or underscore
    let firstChar = string.first!
    guard firstChar.isLetter || firstChar == "_" else { return false }
    
    // Rest must be letters, digits, or underscores
    for char in string.dropFirst() {
      guard char.isLetter || char.isNumber || char == "_" else { return false }
    }
    
    return true
  }
}

/// Errors that can occur during code generation
public enum CodeGenerationError: Error {
  case missingSchema
  case invalidSchema(String)
  case unsupportedSchema(String)
}

