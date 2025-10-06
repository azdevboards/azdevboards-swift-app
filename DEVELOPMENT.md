# Azure DevOps Boards Swift App - Development Plan

**Last Updated:** January 23, 2025  
**Current Version:** 0.7.0-alpha  
**Target Platform:** macOS 15.0+ (Swift 6)

## 📊 Current State Analysis

### ✅ Working Features
- **Authentication**: Enhanced SSO authentication with optimized keychain access (reduced password prompts)
- **Work Item Retrieval**: Can read all work items with auto-loading every 5 minutes
- **State Operations**: Improved work item toggle completion with better error handling
- **Rich UI**: SwiftUI interface with expandable work item cards and comprehensive editing
- **Auto-refresh**: Timer-based background refresh and app focus detection
- **Persistent Auth**: Enhanced keychain storage with `kSecAttrAccessibleAfterFirstUnlock` for better UX
- **Rich Work Item Details**: Complete Phase 2 implementation with all editing capabilities
- **Real API Integration**: Azure DevOps REST API integration for team members and field updates
- **Platform Features**: macOS/iOS-specific clipboard and browser integration
- **Enhanced Text Editing**: Proper focus management for all text fields using @FocusState
- **Improved Date Picker**: Modern graphical date picker with quick preset buttons
- **Assignee Filtering**: Dropdown filter for viewing work items by assignee (All, Me, Unassigned)

### ❌ Known Issues & Limitations
- **No Advanced Relationships**: Cannot manage work item relationships and links
- **Single Board View**: No Kanban board interface or advanced layouts
- **Single Project**: Hardcoded to one organization/project
- **No Iteration Management**: Cannot change sprints or area paths

### 🏗️ Technical Architecture Status
```
✅ AzureDevOpsService.swift     - Enhanced API layer with team member endpoints
✅ AuthenticationManager.swift  - Enhanced with auto-refresh and validation
✅ ContentView.swift            - Auto-loading with assignee filtering functionality
✅ WorkItemDetailView.swift     - Complete rich work item editing with proper focus management
✅ WorkItemEditors.swift        - Comprehensive field editors with enhanced date picker UX
✅ WorkItem.swift              - Extended data models with team member API support
✅ Configuration.swift         - Config types defined
✅ KeychainManager.swift       - Optimized keychain access with reduced prompts
✅ Auto-loading               - Timer and focus-based refresh implemented
✅ Rich UI Components         - All Phase 2 editor components with UX improvements
✅ Platform Integration       - macOS/iOS clipboard and browser launching
❌ Board Views                - No Kanban or advanced layouts
❌ Advanced Features          - Missing relationships, iterations, repos
```

## 🚨 CRITICAL ARCHITECTURE GUIDELINES

### SwiftUI-First Development
- **100% SwiftUI**: App must use pure SwiftUI components only
- **No NSViewRepresentable**: Do not wrap AppKit/UIKit components
- **Native TextField**: Use SwiftUI TextField, not custom NSTextField implementations
- **Platform Consistency**: Rely on SwiftUI's cross-platform abstractions

### Focus Management Issues
- **Window Focus Problem**: App doesn't properly claim keyboard focus on macOS when launched
- **Text Input Routing**: Typing goes to previously active app instead of our app
- **Root Cause**: macOS window activation and first responder chain not properly established
- **Solution Needed**: Proper NSApplication activation and window focus management

## 🎯 Development Roadmap

### Phase 1: Core Functionality (Priority 1) ✅ COMPLETED
#### 1.1 Work Item Operations ✅
- [x] **Check/Uncheck Items**: Toggle between Done/Active states
  - Fixed state transition API calls with better error handling
  - Implemented reliable state discovery from existing work items
  - Added comprehensive logging for debugging
  - Enhanced error feedback for failed operations

#### 1.2 Auto-loading & Authentication ✅
- [x] **Auto Sign-in**: Persistent authentication using Keychain
  - Enhanced token storage and retrieval
  - Added automatic token validation and refresh
  - Implemented fallback to Azure CLI authentication
  - Added 30-minute background token refresh timer
- [x] **Auto-loading**: Automatic work item refresh
  - Implemented 5-minute periodic background refresh
  - Added smart refresh when app gains focus (with 2-second delay)
  - Silent background refresh without UI interruption
  - Last updated timestamp display in header

### Phase 2: Rich Work Item Details (Priority 2) ✅ COMPLETED
#### 2.1 Expandable Work Item Cards ✅
- [x] **Rich Description Display**: Accordion-style expansion
  - Expandable work item cards with smooth animations
  - Full description display in dedicated area
  - Description editing with TextEditor sheet
  - Edit-in-place capability with save/cancel actions

#### 2.2 Core Work Item Fields ✅
- [x] **Assignees**: Complete assignee management system
  - Real Azure DevOps API integration for team member loading
  - AssigneePickerView with team member selection
  - Fallback to mock data when API calls fail
  - Organization and project-specific team loading
- [x] **Due Dates**: Full due date management
  - Enhanced native date picker with graphical calendar interface
  - Quick preset buttons for common dates (Today 5PM, Tomorrow 9AM, End of Week)
  - Visual due date indicators with overdue warnings
  - Optional due date setting and clearing with improved UX
  - Proper date formatting and display
- [x] **Tags**: Complete tag management system
  - TagsEditorView with add/remove functionality
  - Visual tag chips with delete buttons
  - Azure DevOps semicolon-separated format
  - Real-time tag updates
- [x] **Priority Management**: Priority setting with visual indicators
  - PriorityPickerView with 1-4 priority levels
  - Color-coded priority display
  - Direct Azure DevOps priority field mapping

#### 2.3 Action Buttons ✅
- [x] **Open in Browser**: Platform-specific browser launching
  - macOS: NSWorkspace.shared.open()
  - iOS: UIApplication.shared.open()
  - Proper URL construction for Azure DevOps work items
- [x] **Copy Link**: Platform-specific clipboard integration
  - macOS: NSPasteboard integration
  - iOS: UIPasteboard integration
  - User feedback for successful copy operations

#### 2.4 Team Integration ✅
- [x] **Team Member Loading**: Real Azure DevOps API integration
  - GET /projects/{projectId}/teams/{teamId}/members endpoint
  - TeamMembersResponse and related API models
  - Comprehensive error handling with mock data fallback
  - Organization and project parameter passing

### Phase 2.5: Enhanced User Experience (Priority 2.5) ✅ COMPLETED
#### 2.5.1 Text Input Improvements ✅
- [x] **Enhanced Focus Management**: Proper text field focus using @FocusState
  - Added @FocusState properties for title and description fields
  - Implemented focused() modifiers on TextField and TextEditor
  - Automatic focus setting on view appearance
  - Escape key handling for canceling edits

#### 2.5.2 Keychain Optimization ✅
- [x] **Reduced Password Prompts**: Optimized keychain access patterns
  - Added LocalAuthentication import for better security integration
  - Changed keychain accessibility to `kSecAttrAccessibleAfterFirstUnlock`
  - Implemented storageQuery() method for minimal keychain access
  - Enhanced error logging and handling

#### 2.5.3 Enhanced Filtering ✅
- [x] **Assignee Filtering**: Dropdown filter for work item assignment
  - Assignee filter dropdown with "All", "Me", "Unassigned" options
  - Defaults to currently logged-in user ("Me")
  - Combined filtering with completion status toggle
  - Real-time filtering updates based on user selection

### Phase 3: Advanced Features (Priority 3) 🔗
#### 3.1 Relationships & Links
- [ ] **Related Tasks**: Show and set/unset task relationships
  - Parent/child task visualization
  - Dependency mapping
  - Link creation/removal interface
- [ ] **Copy DevOps Link**: Quick link copying to clipboard
  - Generate work item URLs
  - Copy action with feedback
  - Share functionality

#### 3.2 Project Management
- [ ] **Change Iteration**: Move tasks between sprints/iterations
  - Iteration picker dropdown
  - Sprint timeline visualization
  - Drag-and-drop support
- [ ] **Change Area**: Modify work item area paths
  - Area path hierarchy display
  - Area picker with search
  - Bulk area updates

#### 3.3 Development Integration
- [ ] **GitHub/DevOps Repos**: Attach commits to work items
  - Repository integration
  - Commit history display
  - Auto-linking based on commit messages
  - Branch creation from work items

### Phase 4: Advanced UI & Navigation (Priority 4) 🎨
#### 4.1 Board Management
- [ ] **Board Dropdown**: Switch between different boards
  - Board discovery and listing
  - Board-specific configurations
  - Favorite boards management

#### 4.2 Native Sidebar Navigation
- [ ] **DevOps-style Sidebar**: Complete navigation structure
  ```
  📋 Work Items
    ├── 📊 Boards
    │   ├── Sprint Board
    │   ├── Kanban Board
    │   └── Custom Boards
    ├── 📈 Backlog
    ├── 🏃‍♂️ Sprints
    ├── 🔍 Queries
    │   ├── My Work Items
    │   ├── Assigned to Me
    │   └── Custom Queries
    ├── 📅 Delivery Plans
    └── 📊 Analytics
  ```

#### 4.3 Board Views
- [ ] **Kanban Board View**: Column-based work item management
  - Drag-and-drop between columns
  - Swimlanes (by assignee, priority, etc.)
  - Column customization
  - WIP limits visualization

### Phase 5: Advanced Features (Priority 5) ⚡
#### 5.1 Real-time & Performance
- [ ] **Auto-loading Board States**: Dynamic state discovery
- [ ] **Real-time Updates**: SignalR integration for live updates
- [ ] **Offline Support**: Local caching and sync
- [ ] **Performance Optimization**: Lazy loading, pagination

#### 5.2 Customization & Settings
- [ ] **Theme Support**: Light/dark mode, custom themes
- [ ] **Keyboard Shortcuts**: Power user functionality
- [ ] **Notification System**: Work item updates, deadlines
- [ ] **Export/Import**: Data export, configuration backup

## 🛠️ Technical Implementation Plan

### Immediate Next Steps (Current Focus)
1. **Begin Phase 3: Advanced Features**
   - Implement work item relationship management
   - Add copy DevOps link functionality
   - Create iteration and area path management

2. **Enhanced Real-time Features**
   - Add SignalR integration for live updates
   - Implement optimistic UI updates
   - Add conflict resolution for concurrent edits

3. **Board View Development**
   - Design Kanban board interface
   - Implement drag-and-drop functionality
   - Add column customization

### Code Structure Goals
```
Sources/
├── main.swift                    # ✅ App entry point
├── Views/
│   ├── ContentView.swift         # ✅ Main interface with work item management
│   ├── WorkItemDetailView.swift  # ✅ Rich expandable work item details
│   ├── WorkItemEditors.swift     # ✅ Field editor components (assignee, tags, etc.)
│   ├── BoardView.swift           # 📝 Kanban board interface
│   └── SidebarView.swift         # 📝 Navigation sidebar
├── Models/
│   ├── WorkItem.swift           # ✅ Core data models with team API support
│   ├── Configuration.swift      # ✅ Configuration types
│   ├── BoardModels.swift        # 📝 Board-specific models
│   └── UserModels.swift         # 📝 User/assignee models
├── Services/
│   ├── AzureDevOpsService.swift # ✅ Enhanced API service with team endpoints
│   ├── AuthenticationManager.swift # ✅ Complete auth service
│   ├── KeychainManager.swift     # ✅ Secure credential storage
│   ├── WorkItemManager.swift     # ✅ Work item state management
│   ├── BoardService.swift       # 📝 Board management
│   └── CacheService.swift       # 📝 Local caching
└── Utilities/
    ├── Extensions.swift         # 📝 Swift extensions
    ├── Constants.swift          # 📝 App constants
    └── Helpers.swift           # 📝 Utility functions
```

## 📋 Definition of Done

### For Each Feature:
- [ ] Implementation complete with proper error handling
- [ ] Unit tests written and passing
- [ ] SwiftUI previews working
- [ ] Documentation updated
- [ ] Code reviewed and approved
- [ ] Manual testing completed
- [ ] Performance impact assessed

### For Major Milestones:
- [ ] All Priority 1 features implemented and tested
- [ ] App performs well with large work item lists (500+ items)
- [ ] Memory usage optimized
- [ ] Authentication flow is seamless
- [ ] Error handling provides meaningful user feedback

## 🐛 Current Known Issues to Fix

1. **Work Item Relationships**: Cannot manage parent/child task relationships
2. **Board View Missing**: No Kanban board interface for visual work management
3. **Iteration Management**: Cannot change sprints or iteration paths
4. **Area Path Management**: Cannot modify work item area paths
5. **Repository Integration**: No GitHub/DevOps repo linking
6. **Real-time Updates**: Manual refresh required, no live collaboration
7. **Multi-project Support**: Limited to single organization/project
8. **Advanced Filtering**: Basic filtering only, no custom queries

## 🎯 Success Metrics

- **User Experience**: One-click work item operations
- **Performance**: <2 second load times for work item lists
- **Reliability**: 99%+ API call success rate
- **Functionality**: Feature parity with Azure DevOps web interface
- **Adoption**: Daily active usage by development team

---

*This document will be updated as development progresses. Each completed feature will be marked and moved to the "Completed Features" section.*
