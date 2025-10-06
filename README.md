# Azure DevOps Boards - Swift 6 Native macOS App

A modern Swift 6 application for managing Azure DevOps Boards work items with full concurrency support and SwiftUI interface.

## Features

- **Secure Authentication**: Personal Access Token-based authentication with Keychain storage
- **Swift 6 Concurrency**: Built with modern async/await patterns and actor isolation
- **Native SwiftUI**: Beautiful macOS-native interface with proper window management
- **Real-time Updates**: Live work item management with Azure DevOps REST API
- **Work Item Management**: Create, read, update work items (User Stories, Tasks, Bugs, etc.)
- **Advanced Filtering**: Filter by state, type, assignee with real-time search
- **Rich Detail Views**: Comprehensive work item information and editing capabilities
- **Markdown Support**: Rich text rendering for work item descriptions with HTML conversion
- **Rich Editor**: Markdown editor with formatting toolbar and live preview

## Architecture

### Swift 6 Concurrency Features
- **Global Actor**: `@AzureDevOpsActor` for API service isolation
- **Sendable Types**: All models are marked `Sendable` for safe concurrency
- **@Observable**: Modern view models using Swift 6 `@Observable` macro
- **Structured Concurrency**: Proper task management with async/await

### Core Components

#### Models
- `WorkItem`: Core work item data structure
- `AzureDevOpsConfiguration`: Authentication and connection settings
- `WorkItemType`, `WorkItemState`, `Priority`: Type-safe enumerations

#### Services
- `AzureDevOpsService`: Azure DevOps REST API client with full CRUD operations
- `AuthenticationManager`: Secure credential management with Keychain integration
- `WorkItemManager`: Work item state management and caching

#### Utilities
- `HTMLMarkdownConverter`: Bidirectional HTML to Markdown conversion for Azure DevOps descriptions
- `KeychainManager`: Secure credential storage in macOS Keychain

#### Views
- `ContentView`: Main interface with Lists and Boards views
- `WorkItemExpandedView`: Detailed work item view in Lists mode
- `WorkItemDetailSheet`: Work item editing modal in Boards mode
- `MarkdownEditorView`: Rich markdown editor with preview and formatting toolbar
- `WorkItemEditors`: Reusable work item editing components

## Requirements

- macOS 15.0+ (Sequoia)
- Swift 6.0+
- Xcode 16.0+

## Installation

1. Clone the repository:
```bash
git clone https://github.com/azdevopsapps/swift.git
cd swift
```

2. Build the project:
```bash
swift build
```

3. Run (command line version):
```bash
swift run
```

4. For SwiftUI app, open in Xcode:
```bash
open Package.swift
```

## Configuration

1. **Azure DevOps Setup**:
   - Create a Personal Access Token (PAT) in Azure DevOps
   - Grant necessary permissions: Work Items (Read & Write)

2. **App Configuration**:
   - Launch the app
   - Enter your organization name (e.g., "mycompany" for dev.azure.com/mycompany)
   - Enter your project name
   - Enter your Personal Access Token
   - Credentials are securely stored in macOS Keychain

## API Coverage

### Implemented Features
- Work item retrieval (individual and batch)
- Work item queries (WIQL)
- Work item creation
- Work item updates
- Filtering by state, type, assignee
- Search functionality
- HTML description handling with Markdown conversion

### Azure DevOps REST API Endpoints Used
- `GET /_apis/wit/workitems` - Retrieve work items
- `POST /_apis/wit/wiql` - Execute work item queries
- `POST /_apis/wit/workitems/$type` - Create work items
- `PATCH /_apis/wit/workitems/{id}` - Update work items

## Development

### Code Structure
```
Sources/AzureDevOpsBoards/
├── App.swift                         # Application entry point
├── ContentView.swift                 # Main SwiftUI interface
├── WorkItem.swift                    # Core data models
├── Configuration.swift               # Configuration types
├── AzureDevOpsService.swift          # API service layer
├── AuthenticationManager.swift       # Authentication & credentials
├── WorkItemManager.swift             # Work item state management
├── KeychainManager.swift             # Keychain secure storage
├── HTMLMarkdownConverter.swift       # HTML/Markdown bidirectional converter
├── MarkdownEditorView.swift          # Rich markdown editor component
├── WorkItemDetailView.swift          # Work item detail views
└── WorkItemEditors.swift             # Reusable editing components
```

### Swift 6 Specific Features Used
- **Actor Isolation**: API service runs on dedicated actor
- **Sendable Conformance**: Thread-safe data passing
- **Async/Await**: Modern concurrency throughout
- **@Observable**: Simplified state management
- **Typed Throws**: Specific error handling

## Security

- Personal Access Tokens stored securely in macOS Keychain
- TLS/HTTPS for all API communications
- No credentials stored in plain text or user defaults
- Automatic credential cleanup on sign-out

## Contributing

1. Fork the repository
2. Create a feature branch
3. Ensure Swift 6 compatibility and concurrency safety
4. Add tests for new functionality
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Related Projects

- [Azure DevOps Boards - C# Windows App](../csharp/README.md)