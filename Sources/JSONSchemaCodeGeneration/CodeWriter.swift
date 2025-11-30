import Foundation
import JSONSchema

/// Writes Swift code from SwiftType definitions.
public struct CodeWriter {
    public var indentation: String = "    "
    public var lineBreak: String = "\n"
    
    public init(indentation: String = "  ", lineBreak: String = "\n") {
        self.indentation = indentation
        self.lineBreak = lineBreak
    }
    
    /// Generate Swift code for a type
    public func write(_ type: SwiftType, depth: Int = 0) -> String {
        let indent = String(repeating: indentation, count: depth)
        
        switch type {
        case .primitive, .optional, .array, .dictionary, .reference:
            // These are just type names, not declarations
            return type.typeName
            
        case .struct(let name, let properties):
            let escapedName = TypeNamingStrategy.escapeSwiftKeyword(name)
            var code = "\(indent)public struct \(escapedName): Codable {\(lineBreak)"
            
            // Add empty line before first property
            if !properties.isEmpty {
                code += lineBreak
            }
            
            // Write properties
            for (index, property) in properties.enumerated() {
                if let doc = property.documentation {
                    let cleanedDoc = cleanDocumentation(doc)
                    // Handle multi-line documentation
                    let docLines = cleanedDoc.components(separatedBy: "\n")
                    for docLine in docLines {
                        code += "\(indent)\(indentation)/// \(docLine)\(lineBreak)"
                    }
                }
                let escapedPropertyName = TypeNamingStrategy.escapeSwiftKeyword(property.name)
                code += "\(indent)\(indentation)public let \(escapedPropertyName): \(property.type.typeName)\(lineBreak)"
                
                // Add empty line between properties (except after last one)
                if index < properties.count - 1 {
                    code += lineBreak
                }
            }
            
            // Generate initializer
            if !properties.isEmpty {
                let initLine = "public init("
                
                code += lineBreak
                code += "\(indent)\(indentation)\(initLine)"
                
                // Sort properties: required first, then optional
                let sortedProperties = properties.sorted { prop1, prop2 in
                    if prop1.isOptional != prop2.isOptional {
                        return !prop1.isOptional // Required properties first
                    }
                    return prop1.name < prop2.name // Then alphabetically
                }
                
                // Write parameters
                let parameters = sortedProperties.enumerated().map { index, property in
                    let paramName = TypeNamingStrategy.escapeSwiftKeyword(property.name)
                    let paramType = property.type.typeName
                    let defaultValue = property.isOptional ? " = nil" : ""
                    return "\(paramName): \(paramType)\(defaultValue)"
                }
                
                if parameters.count <= 3 {
                    // Single line for small structs
                    code += parameters.joined(separator: ", ")
                }
                else {
                    // Multi-line for larger structs - all parameters on separate lines
                    let initLineLength = initLine.count
                    let initIndent = String(repeating: " ", count: initLineLength)
                    
                    code += parameters.joined(separator: ",\(lineBreak)\(indent)\(indentation)\(initIndent)")
                }
                
                code += ") {\(lineBreak)"
                
                // Write assignments (in the same order as parameters)
                // Assignments should be indented 4 spaces from "public init("
                for property in sortedProperties {
                    let escapedPropertyName = TypeNamingStrategy.escapeSwiftKeyword(property.name)
                    code += "\(indent)\(indentation)\(indentation)\(indentation)self.\(escapedPropertyName) = \(escapedPropertyName)\(lineBreak)"
                }
                
                code += "\(indent)\(indentation)}\(lineBreak)"
            }
            
            code += "\(indent)}\(lineBreak)"
            return code
            
        case .enum(let name, let cases):
            let escapedName = TypeNamingStrategy.escapeSwiftKeyword(name)
            var code = "\(indent)public enum \(escapedName)"
            
            // Check if we need raw value type
            let hasRawValues = cases.contains { $0.rawValue != nil }
            if hasRawValues {
                code += ": String, Codable"
            } else {
                code += ": Codable"
            }
            
            code += " {\(lineBreak)"
            
            // Write cases
            for (index, enumCase) in cases.enumerated() {
                if let doc = enumCase.documentation {
                    let cleanedDoc = cleanDocumentation(doc)
                    // Handle multi-line documentation
                    let docLines = cleanedDoc.components(separatedBy: "\n")
                    for docLine in docLines {
                        code += "\(indent)\(indentation)/// \(docLine)\(lineBreak)"
                    }
                }
                let escapedCaseName = TypeNamingStrategy.escapeSwiftKeyword(enumCase.name)
                if let rawValue = enumCase.rawValue {
                    code += "\(indent)\(indentation)case \(escapedCaseName) = \"\(rawValue)\"\(lineBreak)"
                } else {
                    code += "\(indent)\(indentation)case \(escapedCaseName)\(lineBreak)"
                }
                
                // Add empty line between cases (except after last one)
                if index < cases.count - 1 {
                    code += lineBreak
                }
            }
            
            code += "\(indent)}\(lineBreak)"
            return code
        }
    }
    
    /// Generate Swift code for multiple types
    public func write(_ types: [SwiftType], depth: Int = 0) -> String {
        types.map { write($0, depth: depth) }.joined(separator: lineBreak + lineBreak)
    }
    
    /// Convert HTML documentation to Swift DocC format
    private func cleanDocumentation(_ doc: String) -> String {
        var cleaned = doc
        
        // Convert <br> and <br/> to newlines (Swift DocC supports multi-line comments)
        cleaned = cleaned.replacingOccurrences(
            of: #"<br\s*/?>"#,
            with: "\n",
            options: .regularExpression
        )
        
        // Convert <a href="url">text</a> to Swift DocC link format: [text](url)
        cleaned = cleaned.replacingOccurrences(
            of: #"<a\s+href=["']([^"']+)["'][^>]*>([^<]*)</a>"#,
            with: "[$2]($1)",
            options: .regularExpression
        )
        
        // Convert <strong> and <b> to **bold** (Markdown)
        cleaned = cleaned.replacingOccurrences(
            of: #"<(strong|b)>([^<]*)</(strong|b)>"#,
            with: "**$2**",
            options: .regularExpression
        )
        
        // Convert <em> and <i> to *italic* (Markdown)
        cleaned = cleaned.replacingOccurrences(
            of: #"<(em|i)>([^<]*)</(em|i)>"#,
            with: "*$2*",
            options: .regularExpression
        )
        
        // Convert <code> to inline code ``code``
        cleaned = cleaned.replacingOccurrences(
            of: #"<code>([^<]*)</code>"#,
            with: "``$1``",
            options: .regularExpression
        )
        
        // Convert <ul><li> to Markdown list format
        cleaned = cleaned.replacingOccurrences(
            of: #"<ul>\s*"#,
            with: "",
            options: .regularExpression
        )
        cleaned = cleaned.replacingOccurrences(
            of: #"</ul>"#,
            with: "",
            options: .regularExpression
        )
        cleaned = cleaned.replacingOccurrences(
            of: #"<li>([^<]*)</li>"#,
            with: "- $1\n",
            options: .regularExpression
        )
        
        // Convert <p> tags to newlines
        cleaned = cleaned.replacingOccurrences(
            of: #"<p>([^<]*)</p>"#,
            with: "$1\n",
            options: .regularExpression
        )
        
        // Remove other HTML tags but keep their content
        cleaned = cleaned.replacingOccurrences(
            of: #"<([^>]+)>"#,
            with: "",
            options: .regularExpression
        )
        
        // Decode HTML entities
        cleaned = cleaned
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
        
        // Normalize whitespace - collapse multiple spaces but preserve intentional newlines
        cleaned = cleaned.replacingOccurrences(
            of: #"[ \t]+"#,
            with: " ",
            options: .regularExpression
        )
        
        // Trim whitespace from each line
        let lines = cleaned.components(separatedBy: "\n")
        cleaned = lines.map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        
        // Trim overall whitespace
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // For single-line comments, replace newlines with spaces
        // For multi-line comments, keep newlines (Swift DocC supports them)
        // We'll keep newlines as they are - Swift DocC will handle them
        
        return cleaned
    }
}

