import ArgumentParser
import Foundation
import JSONSchema
import JSONSchemaCodeGeneration

@main
struct JSONSchemaCodeGen: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "json-schema-codegen",
    abstract: "Generate Swift code from JSON schemas",
    discussion: """
    This tool generates Swift structs and enums from JSON schema files.
    It validates schemas against meta-schemas before generation and preserves
    directory structure in the output.
    """
  )

  @Option(
    name: .shortAndLong,
    help: "Paths to schema files or directories (can specify multiple)"
  )
  var schemas: [String] = []

  @Option(name: .shortAndLong, help: "Output directory for generated Swift files")
  var output: String

  @Option(
    name: .shortAndLong,
    help: "Paths to meta-schema files or directories for validation (can specify multiple)"
  )
  var metaSchemas: [String] = []

  enum ValidationMode: String, ExpressibleByArgument {
    case strict  // Stop on validation errors (default)
    case lenient // Filter known issues (like $metaSchemaVersion), continue on errors
    case skip    // Skip validation entirely

    static var defaultCompletionKind: CompletionKind {
      .list([
        "strict",
        "lenient",
        "skip"
      ])
    }
  }

  @Option(
    name: .long,
    help: "Validation mode: strict (stop on errors), lenient (filter known issues, continue), skip (no validation)"
  )
  var validationMode: ValidationMode = .strict

  @Flag(name: [.short, .long], help: "Print verbose output")
  var verbose: Bool = false

  @Flag(name: .long, help: "Generate Package.swift for Swift Package Manager")
  var generatePackage: Bool = false

  @Option(name: .long, help: "Package name (default: derived from output directory)")
  var packageName: String?

  @Option(name: .long, help: "Swift tools version (default: 5.9)")
  var swiftToolsVersion: String = "5.9"

  @Option(name: .long, help: "Minimum macOS version (default: 13)")
  var macosVersion: String = "13"

  @Option(name: .long, help: "Minimum iOS version (default: 16)")
  var iosVersion: String = "16"

  @Option(name: .long, help: "Minimum watchOS version (default: 9)")
  var watchosVersion: String = "9"

  @Option(name: .long, help: "Minimum tvOS version (default: 16)")
  var tvosVersion: String = "16"

  func run() async throws {
    let outputURL = URL(fileURLWithPath: output, isDirectory: true)

    // Determine base output directory
    // If generating package, files go to Sources/ directly
    let baseOutputURL: URL
    if generatePackage {
      baseOutputURL = outputURL.appendingPathComponent("Sources")
    } else {
      baseOutputURL = outputURL
    }

    // Create output directory if it doesn't exist
    try FileManager.default.createDirectory(
      at: baseOutputURL,
      withIntermediateDirectories: true,
      attributes: nil
    )

    // Load meta-schemas for validation
    let metaSchemaFiles = try collectJSONFiles(from: metaSchemas)
    let metaSchemas = try loadMetaSchemas(from: metaSchemaFiles)

    if verbose {
      print("Loaded \(metaSchemas.count) meta-schema(s)")
    }

    // Validate that schemas are provided
    guard !schemas.isEmpty else {
      throw ValidationError("At least one schema path must be provided using --schemas")
    }

    // Collect all schema files
    let schemaFiles = try collectJSONFiles(from: schemas)

    if verbose {
      print("Found \(schemaFiles.count) schema file(s) to process")
    }

    var successCount = 0
    var errorCount = 0

    // Process each schema file
    for schemaFile in schemaFiles {
      do {
        // Skip if this file is a meta-schema
        if metaSchemaFiles.contains(where: { $0.path == schemaFile.path }) {
          if verbose {
            print("Skipping meta-schema: \(schemaFile.path)")
          }
          continue
        }

        if verbose {
          print("Processing: \(schemaFile.path)")
        }

        // Load and validate schema
        let schema = try loadSchema(from: schemaFile)

        // Validate against meta-schemas if provided and validation is not skipped
        if validationMode != .skip && !metaSchemas.isEmpty {
          try validateSchema(
            schema,
            against: metaSchemas,
            filePath: schemaFile.path,
            mode: validationMode
          )
        }

        // Generate Swift code
        let swiftCode = try generateSwiftCode(
          from: schema,
          fileName: schemaFile.lastPathComponent
        )

        // Determine output path preserving directory structure
        let outputFile = determineOutputPath(
          for: schemaFile,
          outputBase: baseOutputURL,
          inputPaths: schemas
        )

        // Create output directory if needed
        try FileManager.default.createDirectory(
          at: outputFile.deletingLastPathComponent(),
          withIntermediateDirectories: true,
          attributes: nil
        )

        // Write Swift code to file
        try swiftCode.write(to: outputFile, atomically: true, encoding: .utf8)

        if verbose {
          print("✓ Generated: \(outputFile.path)")
        }

        successCount += 1
      } catch {
        errorCount += 1
        let errorMessage = "✗ Error processing \(schemaFile.path): \(error.localizedDescription)"
        print(errorMessage)

        // In strict mode, stop on errors. In lenient/skip modes, continue.
        if validationMode == .strict {
          throw error
        }
      }
    }

    print("\nSummary:")
    print("  Successfully generated: \(successCount)")
    if errorCount > 0 {
      print("  Errors: \(errorCount)")
    }

    // Generate Package.swift if requested
    if generatePackage {
      try generatePackageSwift(in: outputURL, schemaCount: successCount)
      if verbose {
        print("✓ Generated Package.swift and README.md")
      }
    }
  }

  // MARK: - File Collection

  /// Collect all JSON files from given paths (files or directories)
  func collectJSONFiles(from paths: [String]) throws -> [URL] {
    var files: [URL] = []

    for path in paths {
      let url = URL(fileURLWithPath: path)
      var isDirectory: ObjCBool = false

      guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
        throw CodeGenError.fileNotFound(path)
      }

      if isDirectory.boolValue {
        // Recursively find all JSON files in directory
        let jsonFiles = try findJSONFilesRecursively(in: url)
        files.append(contentsOf: jsonFiles)
      } else {
        // Single file
        guard url.pathExtension == "json" else {
          throw CodeGenError.notJSONFile(path)
        }
        files.append(url)
      }
    }

    return files
  }

  /// Recursively find all JSON files in a directory
  func findJSONFilesRecursively(in directory: URL) throws -> [URL] {
    let enumerator = FileManager.default.enumerator(
      at: directory,
      includingPropertiesForKeys: [.isRegularFileKey],
      options: [.skipsHiddenFiles]
    )

    var jsonFiles: [URL] = []

    while let fileURL = enumerator?.nextObject() as? URL {
      if fileURL.pathExtension == "json" {
        let resourceValues = try fileURL.resourceValues(forKeys: [.isRegularFileKey])
        if resourceValues.isRegularFile == true {
          jsonFiles.append(fileURL)
        }
      }
    }

    return jsonFiles
  }

  // MARK: - Schema Loading

  /// Load a schema from a file
  func loadSchema(from fileURL: URL) throws -> Schema {
    let data = try Data(contentsOf: fileURL)
    let jsonString = String(data: data, encoding: .utf8) ?? ""

    return try Schema(
      instance: jsonString,
      dialect: .draft2020_12
    )
  }

  /// Load meta-schemas from files
  func loadMetaSchemas(from files: [URL]) throws -> [Schema] {
    var schemas: [Schema] = []

    for file in files {
      do {
        let schema = try loadSchema(from: file)
        schemas.append(schema)
      } catch {
        if verbose {
          print("Warning: Failed to load meta-schema \(file.path): \(error)")
        }
      }
    }

    return schemas
  }

  // MARK: - Validation

  /// Validate a schema against meta-schemas
  func validateSchema(
    _ schema: Schema,
    against metaSchemas: [Schema],
    filePath: String,
    mode: ValidationMode
  ) throws {
    var validationErrors: [String] = []

    // Get raw schema value for validation
    let encoder = JSONEncoder()
    let schemaData = try encoder.encode(schema)
    let decoder = JSONDecoder()
    let rawSchema = try decoder.decode(JSONValue.self, from: schemaData)

    for metaSchema in metaSchemas {
      let result = metaSchema.validate(rawSchema)

      if !result.isValid {
        let errors = result.errors ?? []
        
        // Filter errors based on validation mode
        let relevantErrors: [JSONSchema.ValidationError]
        switch mode {
        case .strict:
          // No filtering - show all errors
          relevantErrors = errors
        case .lenient:
          // Filter out known issues that don't apply to regular schemas
          relevantErrors = errors.filter { error in
            // Skip errors about missing $metaSchemaVersion - this is often a meta-schema requirement
            // that doesn't apply to regular schemas
            !error.message.contains("$metaSchemaVersion")
          }
        case .skip:
          // Should not reach here, but just in case
          return
        }
        
        if !relevantErrors.isEmpty {
          let errorMessages = relevantErrors.map { error in
            "  - \(error.message) at \(error.keywordLocation)"
          }
          validationErrors.append(
            "Meta-schema validation failed:\n" + errorMessages.joined(separator: "\n")
          )
        } else if verbose && mode == .lenient {
          // Log filtered errors in verbose mode for lenient validation
          let filteredCount = errors.count - relevantErrors.count
          if filteredCount > 0 {
            print("⚠ Filtered \(filteredCount) validation error(s) for \(filePath) (lenient mode)")
          }
        }
      }
    }

    if !validationErrors.isEmpty {
      let errorMessage = """
      Schema validation failed for \(filePath):
      \(validationErrors.joined(separator: "\n\n"))
      """
      throw CodeGenError.validationFailed(errorMessage)
    }
  }

  // MARK: - Code Generation

  /// Generate Swift code from a schema
  func generateSwiftCode(from schema: Schema, fileName: String) throws -> String {
    // Get raw schema value
    let encoder = JSONEncoder()
    let schemaData = try encoder.encode(schema)
    let decoder = JSONDecoder()
    let rawSchema = try decoder.decode(JSONValue.self, from: schemaData)

    // Try to extract title from schema, fallback to file name
    let typeName: String
    if case .object(let dict) = rawSchema,
       let title = dict["title"]?.string,
       !title.isEmpty {
      var name = TypeNamingStrategy.swiftIdentifier(from: title)
      // Remove "Schema" suffix if present
      if name.hasSuffix("Schema") {
        name = String(name.dropLast(6))
      }
      typeName = name
    } else {
      // Extract type name from file name
      var baseName = fileName
        .replacingOccurrences(of: ".json", with: "")
        .replacingOccurrences(of: ".schema", with: "")
        .replacingOccurrences(of: "_", with: "-")
        .split(separator: "-")
        .map { $0.capitalized }
        .joined()
      
      // Remove "Schema" suffix if present
      if baseName.hasSuffix("Schema") {
        baseName = String(baseName.dropLast(6))
      }
      
      typeName = TypeNamingStrategy.swiftIdentifier(from: baseName.isEmpty ? "Generated" : baseName)
    }

    // Generate code with custom root name
    var generator = SwiftCodeGenerator()
    let code = try generator.generate(from: rawSchema, rootName: typeName)

    return code
  }

  // MARK: - Output Path Determination

  /// Determine output path preserving directory structure
  func determineOutputPath(
    for schemaFile: URL,
    outputBase: URL,
    inputPaths: [String]
  ) -> URL {
    // Find which input path contains this file
    var relativePath: String?

    for inputPath in inputPaths {
      let inputURL = URL(fileURLWithPath: inputPath).standardizedFileURL
      var isDirectory: ObjCBool = false

      guard FileManager.default.fileExists(atPath: inputURL.path, isDirectory: &isDirectory) else {
        continue
      }

      let schemaFileURL = schemaFile.standardizedFileURL

      if isDirectory.boolValue {
        // Check if file is within this directory
        let dirPath = inputURL.path
        let filePath = schemaFileURL.path

        if filePath.hasPrefix(dirPath) {
          let relative = String(filePath.dropFirst(dirPath.count))
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
          relativePath = relative
          break
        }
      } else {
        // Single file - use its name
        if schemaFileURL.path == inputURL.path {
          relativePath = schemaFile.lastPathComponent
          break
        }
      }
    }

    // Convert JSON file name to Swift file name
    let swiftFileName = convertToSwiftFileName(schemaFile.lastPathComponent)

    if let relative = relativePath {
      // Preserve directory structure
      let relativeDir = (relative as NSString).deletingLastPathComponent
      if relativeDir.isEmpty {
        // File is in root of input directory
        return outputBase.appendingPathComponent(swiftFileName)
      } else {
        let outputDir = outputBase.appendingPathComponent(relativeDir)
        return outputDir.appendingPathComponent(swiftFileName)
      }
    } else {
      // Fallback: just use filename in output directory
      return outputBase.appendingPathComponent(swiftFileName)
    }
  }

  /// Convert JSON file name to Swift file name
  func convertToSwiftFileName(_ jsonFileName: String) -> String {
    // Remove .json extension
    var baseName = jsonFileName.replacingOccurrences(of: ".json", with: "")
    
    // Remove .schema if present (e.g., "file.schema.json" -> "file")
    baseName = baseName.replacingOccurrences(of: ".schema", with: "")
    
    // Split by both hyphens and underscores, then convert to CamelCase
    let parts = baseName
      .replacingOccurrences(of: "_", with: "-")
      .split(separator: "-")
      .map { $0.capitalized }
      .joined()

    return parts.isEmpty ? "Generated.swift" : "\(parts).swift"
  }

  // MARK: - Package Generation

  /// Generate Package.swift for Swift Package Manager
  func generatePackageSwift(in outputURL: URL, schemaCount: Int) throws {
    // Determine package name
    let finalPackageName: String
    if let customName = packageName, !customName.isEmpty {
      finalPackageName = TypeNamingStrategy.swiftIdentifier(from: customName)
    } else {
      var name = outputURL.lastPathComponent.isEmpty ? "Generated" : outputURL.lastPathComponent
      finalPackageName = TypeNamingStrategy.swiftIdentifier(from: name)
    }

    // Normalize platform versions (remove dots, keep only major version)
    let normalizedMacOS = normalizePlatformVersion(macosVersion)
    let normalizedIOS = normalizePlatformVersion(iosVersion)
    let normalizedWatchOS = normalizePlatformVersion(watchosVersion)
    let normalizedTVOS = normalizePlatformVersion(tvosVersion)

    // Generate Package.swift content
    let packageSwift = """
    // swift-tools-version: \(swiftToolsVersion)
    // Generated by json-schema-codegen
    // \(schemaCount) schema(s) generated

    import PackageDescription

    let package = Package(
      name: "\(finalPackageName)",
      platforms: [
        .macOS(.v\(normalizedMacOS)),
        .iOS(.v\(normalizedIOS)),
        .watchOS(.v\(normalizedWatchOS)),
        .tvOS(.v\(normalizedTVOS)),
      ],
      products: [
        .library(
          name: "\(finalPackageName)",
          targets: ["\(finalPackageName)"]
        ),
      ],
      targets: [
        .target(
          name: "\(finalPackageName)",
          path: "Sources"
        ),
      ]
    )
    """

    // Write Package.swift
    let packageFile = outputURL.appendingPathComponent("Package.swift")
    try packageSwift.write(to: packageFile, atomically: true, encoding: .utf8)

    // Generate README.md
    let readme = """
    # \(finalPackageName)

    Generated Swift models from JSON schemas.

    ## Usage

    Add this package to your `Package.swift`:

    ```swift
    dependencies: [
      .package(path: "./\(finalPackageName)")
    ]
    ```

    Or in Xcode: File > Add Package Dependencies... > Add Local...

    ## Generated Models

    This package contains \(schemaCount) generated Swift model(s) from JSON schemas.

    Generated by [json-schema-codegen](https://github.com/ajevans99/swift-json-schema).
    """

    let readmeFile = outputURL.appendingPathComponent("README.md")
    try readme.write(to: readmeFile, atomically: true, encoding: .utf8)
  }

  /// Normalize platform version (remove dots, keep only major version)
  func normalizePlatformVersion(_ version: String) -> String {
    // Remove dots and take only the major version number
    let parts = version.split(separator: ".")
    if let major = parts.first {
      return String(major)
    }
    return version.replacingOccurrences(of: ".", with: "")
  }

}

// MARK: - Errors

enum CodeGenError: LocalizedError {
  case fileNotFound(String)
  case notJSONFile(String)
  case validationFailed(String)

  var errorDescription: String? {
    switch self {
    case .fileNotFound(let path):
      return "File or directory not found: \(path)"
    case .notJSONFile(let path):
      return "File is not a JSON file: \(path)"
    case .validationFailed(let message):
      return message
    }
  }
}

