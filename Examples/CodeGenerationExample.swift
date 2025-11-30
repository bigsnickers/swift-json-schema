import Foundation
import JSONSchema
import JSONSchemaCodeGeneration

// Example 1: Simple object schema
func example1() throws {
  let schemaJSON = """
  {
    "type": "object",
    "title": "Person",
    "properties": {
      "firstName": { "type": "string", "description": "Person's first name" },
      "lastName": { "type": "string" },
      "age": { "type": "integer", "minimum": 0, "maximum": 150 },
      "email": { "type": "string", "format": "email" }
    },
    "required": ["firstName", "age"]
  }
  """
  
  let schema = try Schema(instance: schemaJSON)
  let swiftCode = try schema.generateSwiftCode()
  
  print("=== Example 1: Simple Object ===")
  print(swiftCode)
  print()
}

// Example 2: Enum from string values
func example2() throws {
  let schemaJSON = """
  {
    "type": "string",
    "title": "Status",
    "enum": ["active", "inactive", "pending", "deleted"]
  }
  """
  
  let schema = try Schema(instance: schemaJSON)
  let swiftCode = try schema.generateSwiftCode()
  
  print("=== Example 2: Enum ===")
  print(swiftCode)
  print()
}

// Example 3: Nested objects
func example3() throws {
  let schemaJSON = """
  {
    "type": "object",
    "title": "User",
    "properties": {
      "name": { "type": "string" },
      "address": {
        "type": "object",
        "title": "Address",
        "properties": {
          "street": { "type": "string" },
          "city": { "type": "string" },
          "zipCode": { "type": "string" }
        },
        "required": ["street", "city"]
      },
      "tags": {
        "type": "array",
        "items": { "type": "string" }
      }
    }
  }
  """
  
  let schema = try Schema(instance: schemaJSON)
  let swiftCode = try schema.generateSwiftCode()
  
  print("=== Example 3: Nested Objects and Arrays ===")
  print(swiftCode)
  print()
}

// Example 4: Working with raw JSONValue
func example4() throws {
  let schemaDict: [String: JSONValue] = [
    "type": .string("object"),
    "title": .string("Product"),
    "properties": [
      "name": .object(["type": .string("string")]),
      "price": .object(["type": .string("number")]),
      "inStock": .object(["type": .string("boolean")])
    ],
    "required": .array([.string("name"), .string("price")])
  ]
  
  let rawSchema = JSONValue.object(schemaDict)
  let swiftCode = try rawSchema.generateSwiftCode(rootName: "Product")
  
  print("=== Example 4: From raw JSONValue ===")
  print(swiftCode)
  print()
}

// Example 5: Generator configuration
func example5() throws {
  let schemaJSON = """
  {
    "type": "object",
    "title": "Config",
    "properties": {
      "apiKey": { "type": "string", "description": "API key" },
      "timeout": { "type": "integer" }
    }
  }
  """
  
  let schema = try Schema(instance: schemaJSON)
  
  // Custom configuration
  var config = SwiftCodeGenerator.Configuration()
  config.generateCodable = true
  config.generateDocumentation = true
  
  var generator = SwiftCodeGenerator(configuration: config)
  let swiftCode = try generator.generate(from: schema)
  
  print("=== Example 5: With Custom Configuration ===")
  print(swiftCode)
  print()
}

// Run all examples
if #available(macOS 14.0, iOS 17.0, watchOS 10.0, tvOS 17.0, *) {
  do {
    try example1()
    try example2()
    try example3()
    try example4()
    try example5()
  } catch {
    print("Error: \(error)")
  }
}

