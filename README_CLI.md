# JSON Schema Code Generator CLI

CLI tool for generating Swift code from JSON schemas with validation against meta-schemas.

## Installation

```bash
swift build -c release
```

The binary will be located at `.build/release/json-schema-codegen`

## Usage

### Basic Usage

```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated
```

Or using short form:

```bash
swift run json-schema-codegen \
  -s ./schemas \
  -o ./Generated
```

### With Meta-Schema Validation

```bash
swift run json-schema-codegen \
  --schemas ./schemas/events ./schemas/commands \
  --meta-schemas ./schemas/meta-schema.json \
  --output ./Generated
```

### Multiple Schema and Meta-Schema Paths

```bash
swift run json-schema-codegen \
  --schemas ./schemas/events ./schemas/commands ./schemas/user.json \
  --meta-schemas ./schemas/meta-schema.json ./schemas/meta/ \
  --output ./Generated \
  --verbose
```

### Validation Modes

**Strict mode (default)** - stops on validation errors:
```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --meta-schemas ./schemas/meta-schema.json \
  --output ./Generated \
  --validation-mode strict
```

**Lenient mode** - filters known issues (like `$metaSchemaVersion`) and continues on errors:
```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --meta-schemas ./schemas/meta-schema.json \
  --output ./Generated \
  --validation-mode lenient
```

**Skip validation** - no validation at all:
```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated \
  --validation-mode skip
```

## Arguments

### Required

- `-s, --schemas <schemas>...` - Paths to schema files or directories (can specify multiple)
- `-o, --output <output>` - Output directory for generated Swift files

### Options

- `-m, --meta-schemas <meta-schemas>...` - Paths to meta-schema files or directories for validation (can specify multiple)
- `--validation-mode <mode>` - Validation mode: `strict` (stop on errors, default), `lenient` (filter known issues like `$metaSchemaVersion`, continue on errors), `skip` (no validation)
- `--verbose` - Print verbose output
- `--generate-package` - Generate Package.swift for Swift Package Manager (creates a ready-to-use Swift package)
- `--package-name <name>` - Custom package name (default: derived from output directory)
- `--swift-tools-version <version>` - Swift tools version (default: 5.9)
- `--macos-version <version>` - Minimum macOS version (default: 13)
- `--ios-version <version>` - Minimum iOS version (default: 16)
- `--watchos-version <version>` - Minimum watchOS version (default: 9)
- `--tvos-version <version>` - Minimum tvOS version (default: 16)

## How It Works

1. **Schema Collection**: Recursively finds all `.json` files in specified paths
2. **Meta-Schema Loading**: Loads meta-schemas for validation
3. **Validation**: Each schema is validated against all meta-schemas
4. **Generation**: Swift code is generated for each valid schema
5. **Saving**: Files are saved preserving directory structure

## Examples

### Example 1: Simple Generation

```bash
# Structure:
# schemas/
#   user.json
#   product.json

swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated

# Result:
# Generated/
#   User.swift
#   Product.swift
```

### Example 2: Preserving Directory Structure

```bash
# Structure:
# schemas/
#   events/
#     user-created.json
#     user-deleted.json
#   commands/
#     create-user.json

swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated

# Result:
# Generated/
#   events/
#     UserCreated.swift
#     UserDeleted.swift
#   commands/
#     CreateUser.swift
```

### Example 3: With Validation

```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --meta-schemas ./schemas/meta-schema.json \
  --output ./Generated \
  --verbose
```

### Example 4: Generate Swift Package

```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated \
  --generate-package
```

With custom package options:

```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --output ./Generated \
  --generate-package \
  --package-name "MyModels" \
  --swift-tools-version "5.10" \
  --ios-version "17" \
  --macos-version "14"
```

This will create a Swift Package structure:

```
Generated/
  Package.swift
  Sources/
    User.swift
    Product.swift
    events/
      UserCreated.swift
  README.md
```

You can then open it in Xcode or use it as a dependency:

```swift
// In your Package.swift
dependencies: [
  .package(path: "./Generated")
]
```

#### Package Generation Options

- `--package-name <name>` - Custom package name (default: derived from output directory)
- `--swift-tools-version <version>` - Swift tools version (default: 5.9)
- `--macos-version <version>` - Minimum macOS version (default: 13)
- `--ios-version <version>` - Minimum iOS version (default: 16)
- `--watchos-version <version>` - Minimum watchOS version (default: 9)
- `--tvos-version <version>` - Minimum tvOS version (default: 16)

## File Naming

- File name is generated from JSON file name
- Hyphens are converted to CamelCase
- Example: `user-created.json` → `UserCreated.swift`

## Type Naming

- If schema has `title`, it is used for type name
- Otherwise, file name is used (CamelCase)
- Example: `title: "UserEvent"` → type `UserEvent`

## GitLab CI Example

```yaml
generate-swift-code:
  script:
    - swift build -c release
    - .build/release/json-schema-codegen \
        --schemas ./schemas \
        --meta-schemas ./schemas/meta-schema.json \
        --output ./Generated \
        --verbose
  artifacts:
    paths:
      - Generated/
```

## Validation Modes

The `--validation-mode` option controls how validation errors are handled:

- **`strict`** (default): Stop processing on any validation error
- **`lenient`**: Filter out known issues (like missing `$metaSchemaVersion` which is often a meta-schema requirement) and continue processing even if other errors occur
- **`skip`**: Skip validation entirely - useful when meta-schemas are too strict or not available

Example with lenient mode (recommended for most cases):
```bash
swift run json-schema-codegen \
  --schemas ./schemas \
  --meta-schemas ./schemas/meta-schema.json \
  --output ./Generated \
  --validation-mode lenient
```
