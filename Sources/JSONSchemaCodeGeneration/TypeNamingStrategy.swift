import Foundation

/// Strategy for naming Swift types from JSON schema information.
public enum TypeNamingStrategy {
  /// Use the `title` keyword from the schema
  case title
  
  /// Use the property name (capitalized)
  case propertyName(String)
  
  /// Use a custom name
  case custom(String)
  
  /// Generate a name from the schema path
  case pathBased([String])
  
  /// Generate a Swift-valid identifier from a string
  public static func swiftIdentifier(from string: String) -> String {
    // Remove invalid characters and capitalize first letter
    let cleaned = string
      .replacingOccurrences(of: "[^a-zA-Z0-9]", with: "", options: .regularExpression)
    
    guard !cleaned.isEmpty else {
      return "GeneratedType"
    }
    
    // Capitalize first letter
    let first = cleaned.prefix(1).uppercased()
    let rest = cleaned.dropFirst()
    return first + rest
  }
  
  /// Generate a Swift-valid property name from a string
  public static func swiftPropertyName(from string: String) -> String {
    // Convert camelCase or snake_case to camelCase
    let parts = string
      .replacingOccurrences(of: "_", with: " ")
      .replacingOccurrences(of: "-", with: " ")
      .split(separator: " ")
      .map { $0.lowercased() }
    
    guard !parts.isEmpty else {
      return "property"
    }
    
    let first = parts[0]
    let rest = parts.dropFirst().map { $0.capitalized }.joined()
    return first + rest
  }
  
  /// Escape Swift keywords by wrapping them in backticks
  public static func escapeSwiftKeyword(_ identifier: String) -> String {
    if isSwiftKeyword(identifier) {
      return "`\(identifier)`"
    }
    return identifier
  }
  
  /// Check if a string is a Swift keyword
  public static func isSwiftKeyword(_ string: String) -> Bool {
    let keywords: Set<String> = [
      // Keywords used in declarations
      "associatedtype", "class", "deinit", "enum", "extension", "fileprivate",
      "func", "import", "init", "inout", "internal", "let", "open", "operator",
      "private", "protocol", "public", "static", "struct", "subscript", "typealias", "var",
      // Keywords used in statements
      "break", "case", "continue", "default", "defer", "do", "else", "fallthrough",
      "for", "guard", "if", "in", "repeat", "return", "switch", "where", "while",
      // Keywords used in expressions and types
      "as", "Any", "catch", "false", "is", "nil", "rethrows", "super", "self", "Self",
      "throw", "throws", "true", "try",
      // Keywords used in contexts
      "associativity", "convenience", "dynamic", "didSet", "final", "get", "infix",
      "indirect", "lazy", "left", "mutating", "none", "nonmutating", "optional",
      "override", "postfix", "precedence", "prefix", "Protocol", "required", "right",
      "set", "some", "Type", "unowned", "weak", "willSet",
      // Additional contextual keywords
      "actor", "async", "await", "concurrency", "nonisolated", "isolated", "sendable",
      "macro", "package"
    ]
    return keywords.contains(string)
  }
}

