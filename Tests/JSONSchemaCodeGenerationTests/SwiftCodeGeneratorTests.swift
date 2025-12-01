import Foundation
import JSONSchema
import JSONSchemaCodeGeneration
import Testing

struct SwiftCodeGeneratorTests {
  @Test
  func testSimpleObjectSchema() throws {
    let schemaJSON = """
    {
      "type": "object",
      "title": "Person",
      "properties": {
        "firstName": { "type": "string" },
        "lastName": { "type": "string" },
        "age": { "type": "integer", "minimum": 0 }
      },
      "required": ["firstName", "age"]
    }
    """
    
    let schema = try Schema(instance: schemaJSON)
    let code = try schema.generateSwiftCode()
    
    #expect(code.contains("struct Person"))
    #expect(code.contains("firstname: String") || code.contains("firstName: String"))
    #expect(code.contains("lastname: String?") || code.contains("lastName: String?"))
    #expect(code.contains("age: Int"))
    #expect(code.contains("Codable"))
  }
  
  @Test
  func testEnumSchema() throws {
    let schemaJSON = """
    {
      "type": "string",
      "title": "Status",
      "enum": ["active", "inactive", "pending"]
    }
    """
    
    let schema = try Schema(instance: schemaJSON)
    let code = try schema.generateSwiftCode()
    
    #expect(code.contains("enum"))
    #expect(code.contains("active"))
    #expect(code.contains("inactive"))
    #expect(code.contains("pending"))
  }
  
  @Test
  func testArraySchema() throws {
    let schemaJSON = """
    {
      "type": "object",
      "title": "Root",
      "properties": {
        "items": {
          "type": "array",
          "items": {
            "type": "string"
          }
        }
      }
    }
    """
    
    let schema = try Schema(instance: schemaJSON)
    let code = try schema.generateSwiftCode()
    
    #expect(code.contains("[String]"))
  }
  
  @Test
  func testNestedObjectSchema() throws {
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
            "city": { "type": "string" }
          }
        }
      }
    }
    """
    
    let schema = try Schema(instance: schemaJSON)
    let code = try schema.generateSwiftCode()
    
    #expect(code.contains("struct User"))
    #expect(code.contains("struct Address"))
    #expect(code.contains("address: Address"))
  }
  
  @Test
  func testPrimitiveTypes() throws {
    let testCases: [(String, String, String)] = [
      ("string", "String", """
      {
        "type": "object",
        "title": "Root",
        "properties": {
          "value": {"type": "string"}
        }
      }
      """),
      ("integer", "Int", """
      {
        "type": "object",
        "title": "Root",
        "properties": {
          "value": {"type": "integer"}
        }
      }
      """),
      ("number", "Double", """
      {
        "type": "object",
        "title": "Root",
        "properties": {
          "value": {"type": "number"}
        }
      }
      """),
      ("boolean", "Bool", """
      {
        "type": "object",
        "title": "Root",
        "properties": {
          "value": {"type": "boolean"}
        }
      }
      """),
    ]
    
    for (_, expectedType, schemaJSON) in testCases {
      let schema = try Schema(instance: schemaJSON)
      let code = try schema.generateSwiftCode()
      #expect(code.contains(expectedType), "Expected \(expectedType) in generated code")
    }
  }
}

