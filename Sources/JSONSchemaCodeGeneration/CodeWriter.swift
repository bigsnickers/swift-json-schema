import Foundation

/// Writes Swift code from SwiftType definitions.
public struct CodeWriter {
    public var indentation: String = "    "
    public var lineBreak: String = "\n"
    
    public init(indentation: String = "  ", lineBreak: String = "\n") {
        self.indentation = indentation
        self.lineBreak = lineBreak
    }
    
    /// Generate Swift code for a type
    public func write(_ type: SwiftType, depth: Int = 0, includeWrappers: Bool = false) -> String {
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
                
                // Generate property with validation wrapper if needed
                let propertyDeclaration = generatePropertyDeclaration(
                    property: property,
                    escapedName: escapedPropertyName,
                    indent: indent,
                    indentation: indentation,
                    lineBreak: lineBreak
                )
                code += propertyDeclaration
                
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
                    let paramType = getParameterType(for: property)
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
                
                // Check if any property has validation rules - if so, init must be throwing
                let hasValidationRules = properties.contains { $0.validationRules.hasRules && !$0.isOptional }
                code += hasValidationRules ? ") throws {\(lineBreak)" : ") {\(lineBreak)"
                
                // Generate validation calls before assignments
                var hasValidations = false
                for property in sortedProperties {
                    let escapedPropertyName = TypeNamingStrategy.escapeSwiftKeyword(property.name)
                    if property.validationRules.hasRules && !property.isOptional {
                        let validationCall = generateValidationCall(property: property, escapedName: escapedPropertyName)
                        code += "\(indent)\(indentation)\(indentation)\(validationCall)\(lineBreak)"
                        hasValidations = true
                    }
                }
                
                // Add empty line between validations and assignments if there are validations
                if hasValidations {
                    code += lineBreak
                }
                
                // Write assignments (in the same order as parameters)
                // Assignments should be indented 4 spaces from "public init("
                for property in sortedProperties {
                    let escapedPropertyName = TypeNamingStrategy.escapeSwiftKeyword(property.name)
                    code += "\(indent)\(indentation)\(indentation)self.\(escapedPropertyName) = \(escapedPropertyName)\(lineBreak)"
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
        // No inline wrappers - validators are in separate files
        return types.map { write($0, depth: depth) }.joined(separator: lineBreak + lineBreak)
    }
    
    /// Generate property declaration
    private func generatePropertyDeclaration(
        property: SwiftType.Property,
        escapedName: String,
        indent: String,
        indentation: String,
        lineBreak: String
    ) -> String {
        // Always generate regular properties - validation happens in init
        return "\(indent)\(indentation)public let \(escapedName): \(property.type.typeName)\(lineBreak)"
    }
    
    /// Unwrap optional type to get base type
    private func unwrapOptionalType(_ type: SwiftType) -> SwiftType {
        switch type {
        case .optional(let wrapped):
            return unwrapOptionalType(wrapped)
        default:
            return type
        }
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
    
    /// Get parameter type for initializer
    private func getParameterType(for property: SwiftType.Property) -> String {
        return property.type.typeName
    }
    
    /// Generate validation call for a property
    private func generateValidationCall(property: SwiftType.Property, escapedName: String) -> String {
        let rules = property.validationRules
        guard rules.hasRules else { return "" }
        
        let baseType = unwrapOptionalType(property.type)
        let validatorName: String
        let optionsString: String
        
        switch baseType {
        case .primitive("String"):
            validatorName = "StringValidator"
            optionsString = buildStringValidatorOptions(rules: rules)
        case .primitive("Int"):
            validatorName = "IntValidator"
            optionsString = buildIntValidatorOptions(rules: rules)
        case .primitive("Double"):
            validatorName = "DoubleValidator"
            optionsString = buildDoubleValidatorOptions(rules: rules)
        case .array(let element):
            validatorName = "ArrayValidator"
            optionsString = buildArrayValidatorOptions(rules: rules, elementType: element.typeName)
        default:
            return ""
        }
        
        return "try \(validatorName)(options: [\(optionsString)]).validate(\(escapedName))"
    }
    
    /// Build options array for StringValidator
    private func buildStringValidatorOptions(rules: ValidationRules) -> String {
        var options: [String] = []
        if let minLength = rules.minLength {
            options.append(".minLength(\(minLength))")
        }
        if let maxLength = rules.maxLength {
            options.append(".maxLength(\(maxLength))")
        }
        if let pattern = rules.pattern {
            options.append(".pattern(\"\(pattern)\")")
        }
        if let format = rules.format {
            let formatEnum = convertFormatToEnum(format)
            options.append(".format(.\(formatEnum))")
        }
        
        return options.joined(separator: ", ")
    }
    
    /// Convert format string to enum case name
    private func convertFormatToEnum(_ format: String) -> String {
        // Convert "date-time" to "dateTime", "idn-email" to "idnEmail", etc.
        let parts = format.split(separator: "-")
        guard let first = parts.first else { return format }
        let camelCase = String(first) + parts.dropFirst().map { $0.capitalized }.joined()
        return camelCase
    }
    
    /// Build options array for IntValidator
    private func buildIntValidatorOptions(rules: ValidationRules) -> String {
        var options: [String] = []
        if let minimum = rules.minimum {
            options.append(".minimum(\(Int(minimum)))")
        }
        if let maximum = rules.maximum {
            options.append(".maximum(\(Int(maximum)))")
        }
        if let exclusiveMinimum = rules.exclusiveMinimum {
            options.append(".exclusiveMinimum(\(Int(exclusiveMinimum)))")
        }
        if let exclusiveMaximum = rules.exclusiveMaximum {
            options.append(".exclusiveMaximum(\(Int(exclusiveMaximum)))")
        }
        if let multipleOf = rules.multipleOf {
            options.append(".multipleOf(\(Int(multipleOf)))")
        }
        
        return options.joined(separator: ", ")
    }
    
    /// Build options array for DoubleValidator
    private func buildDoubleValidatorOptions(rules: ValidationRules) -> String {
        var options: [String] = []
        if let minimum = rules.minimum {
            options.append(".minimum(\(minimum))")
        }
        if let maximum = rules.maximum {
            options.append(".maximum(\(maximum))")
        }
        if let exclusiveMinimum = rules.exclusiveMinimum {
            options.append(".exclusiveMinimum(\(exclusiveMinimum))")
        }
        if let exclusiveMaximum = rules.exclusiveMaximum {
            options.append(".exclusiveMaximum(\(exclusiveMaximum))")
        }
        if let multipleOf = rules.multipleOf {
            options.append(".multipleOf(\(multipleOf))")
        }
        
        return options.joined(separator: ", ")
    }
    
    /// Build options array for ArrayValidator
    private func buildArrayValidatorOptions(rules: ValidationRules, elementType: String) -> String {
        var options: [String] = []
        if let minItems = rules.minItems {
            options.append(".minItems(\(minItems))")
        }
        if let maxItems = rules.maxItems {
            options.append(".maxItems(\(maxItems))")
        }
        if rules.uniqueItems == true {
            options.append(".uniqueItems")
        }
        
        return options.joined(separator: ", ")
    }
}

