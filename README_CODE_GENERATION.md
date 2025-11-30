# Swift Code Generation from JSON Schemas

The `JSONSchemaCodeGeneration` module allows you to generate Swift code (structs, enums) from JSON schemas.

## Quick Start

### Basic Usage

```swift
import JSONSchema
import JSONSchemaCodeGeneration

// 1. Create a schema from JSON string
let schemaJSON = """
{
  "type": "object",
  "title": "Person",
  "properties": {
    "firstName": { "type": "string" },
    "lastName": { "type": "string" },
    "age": { "type": "integer" }
  },
  "required": ["firstName", "age"]
}
"""

let schema = try Schema(instance: schemaJSON)

// 2. Generate Swift code
let swiftCode = try schema.generateSwiftCode()
print(swiftCode)
```

**Result:**
```swift
struct Person: Codable {
  let firstName: String
  let lastName: String?
  let age: Int
}
```

### Enum Generation

```swift
let schemaJSON = """
{
  "type": "string",
  "title": "Status",
  "enum": ["active", "inactive", "pending"]
}
"""

let schema = try Schema(instance: schemaJSON)
let swiftCode = try schema.generateSwiftCode()
```

**Result:**
```swift
enum Status: String, Codable {
  case active = "active"
  case inactive = "inactive"
  case pending = "pending"
}
```

### Working with raw JSONValue

```swift
import JSONSchema

let schemaDict: [String: JSONValue] = [
  "type": .string("object"),
  "title": .string("Product"),
  "properties": [
    "name": .object(["type": .string("string")]),
    "price": .object(["type": .string("number")])
  ]
]

let rawSchema = JSONValue.object(schemaDict)
let swiftCode = try rawSchema.generateSwiftCode(rootName: "Product")
```

### Nested Types

```swift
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
let swiftCode = try schema.generateSwiftCode()
```

**Result:**
```swift
struct Address: Codable {
  let street: String
  let city: String
}

struct User: Codable {
  let name: String
  let address: Address
}
```

### Arrays and Dictionaries

```swift
let schemaJSON = """
{
  "type": "object",
  "properties": {
    "tags": {
      "type": "array",
      "items": { "type": "string" }
    },
    "metadata": {
      "type": "object",
      "additionalProperties": { "type": "string" }
    }
  }
}
"""

let schema = try Schema(instance: schemaJSON)
let swiftCode = try schema.generateSwiftCode()
```

**Result:**
```swift
struct Root: Codable {
  let tags: [String]?
  let metadata: [String: String]?
}
```

## API

### Schema.generateSwiftCode()

```swift
func generateSwiftCode(
  configuration: SwiftCodeGenerator.Configuration = SwiftCodeGenerator.Configuration()
) throws -> String
```

Generates Swift code from a schema.

### JSONValue.generateSwiftCode()

```swift
func generateSwiftCode(
  rootName: String = "Root",
  configuration: SwiftCodeGenerator.Configuration = SwiftCodeGenerator.Configuration()
) throws -> String
```

Generates Swift code from a raw JSON schema.

### SwiftCodeGenerator.Configuration

```swift
struct Configuration {
  var generateCodable: Bool = true      // Generate Codable conformance
  var generateDocumentation: Bool = true // Generate comments from description
  var defaultNamingStrategy: TypeNamingStrategy = .title
}
```

## Supported Features

- ✅ Objects (`type: "object"`) → `struct`
- ✅ Enums (`enum: [...]`) → `enum`
- ✅ Primitive types (`string`, `integer`, `number`, `boolean`)
- ✅ Arrays (`type: "array"`, `items`)
- ✅ Dictionaries (`additionalProperties`)
- ✅ Optional fields (`required`)
- ✅ Nested types
- ✅ Schema composition (`oneOf`, `anyOf`, `allOf`)
- ✅ Comments from `description` and `title`

## Limitations

- `$ref` references are not fully resolved yet (generates reference type)
- Complex validations (pattern, format) do not affect generated code
- Some advanced JSON Schema features are not supported

## Examples

See `Examples/CodeGenerationExample.swift` for more detailed examples.
