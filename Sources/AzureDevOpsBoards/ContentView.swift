import SwiftUI
import MarkdownUI

struct ContentView: View {
    @StateObject private var workItemManager = WorkItemManager()
    @StateObject private var authManager = AuthenticationManager()
    
    // State for filtering and search
    @State private var searchText = ""
    @State private var selectedState = "All"
    @State private var selectedAssignee = "All"
    @State private var selectedBoard = "All"
    @State private var showCompleted = false
    
    // State for expanded tasks
    @State private var expandedItems: Set<Int> = []
    
    // Tab selection (persisted across launches)
    @AppStorage("selectedTab") private var selectedTab = "lists"
    
    // Sidebar visibility
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    
    // Focus state for text fields
    @FocusState private var isSearchFocused: Bool
    
    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(
                workItemManager: workItemManager,
                authManager: authManager,
                searchText: $searchText,
                selectedState: $selectedState,
                selectedAssignee: $selectedAssignee,
                selectedBoard: $selectedBoard,
                showCompleted: $showCompleted,
                selectedTab: $selectedTab,
                isSearchFocused: $isSearchFocused
            )
        } detail: {
            // Always respect selectedTab, show tabs at top when sidebar hidden
            if columnVisibility == .detailOnly {
                TabView(selection: $selectedTab) {
                    Tab("Lists", systemImage: "list.bullet", value: "lists") {
                        TaskListView(
                            filteredWorkItems: filteredWorkItems,
                            expandedItems: $expandedItems,
                            selectedBoard: selectedBoard,
                            workItemManager: workItemManager,
                            authManager: authManager
                        )
                    }
                    
                    Tab("Boards", systemImage: "square.grid.2x2", value: "boards") {
                        BoardsView(
                            filteredWorkItems: filteredWorkItems,
                            selectedBoard: $selectedBoard,
                            showCompleted: showCompleted,
                            workItemManager: workItemManager,
                            authManager: authManager
                        )
                    }
                }
            } else {
                // Sidebar visible - show selected view directly
                if selectedTab == "lists" {
                    TaskListView(
                        filteredWorkItems: filteredWorkItems,
                        expandedItems: $expandedItems,
                        selectedBoard: selectedBoard,
                        workItemManager: workItemManager,
                        authManager: authManager
                    )
                } else {
                    BoardsView(
                        filteredWorkItems: filteredWorkItems,
                        selectedBoard: $selectedBoard,
                        showCompleted: showCompleted,
                        workItemManager: workItemManager,
                        authManager: authManager
                    )
                }
            }
        }
        .onAppear {
            Task {
                await authManager.authenticate()
                if authManager.isAuthenticated {
                    await workItemManager.fetchWorkItems(authManager: authManager)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .connectionSettingsChanged)) { _ in
            Task {
                authManager.signOut()
                workItemManager.workItems = []
                await authManager.authenticate()
                if authManager.isAuthenticated {
                    await workItemManager.fetchWorkItems(authManager: authManager)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Ensure focus state is maintained when app becomes active
        }
    }
    
    // MARK: - Computed Properties
    
    private var currentUserDisplayName: String? {
        // Try to find current user's display name from their assigned work items
        print("🔍 DEBUG: authManager.userEmail = \(authManager.userEmail ?? "nil")")
        
        if let userEmail = authManager.userEmail {
            let allAssignees = workItemManager.workItems.compactMap { $0.assignedToTeamMember }
            print("🔍 DEBUG: Found \(allAssignees.count) assigned work items")
            for assignee in allAssignees.prefix(5) {
                print("🔍 DEBUG: Assignee - displayName: '\(assignee.displayName)', uniqueName: '\(assignee.uniqueName)'")
            }
            
            let match = allAssignees.first { $0.uniqueName == userEmail }
            print("🔍 DEBUG: Match found: \(match?.displayName ?? "none")")
            return match?.displayName
        }
        return nil
    }
    
    private var filteredWorkItems: [WorkItem] {
        workItemManager.workItems.filter { workItem in
            // Apply search filter
            let matchesSearch = searchText.isEmpty || 
                workItem.title.localizedCaseInsensitiveContains(searchText) ||
                workItem.description.localizedCaseInsensitiveContains(searchText) ||
                "\(workItem.id)".contains(searchText)
            
            // Apply state filter
            let matchesState = selectedState == "All" || workItem.state == selectedState
            
            // Apply assignee filter
            let matchesAssignee: Bool
            if selectedAssignee == "All" {
                matchesAssignee = true
            } else if selectedAssignee == "Assigned to Me" {
                // Match by email or by finding current user's display name
                if let userEmail = authManager.userEmail {
                    matchesAssignee = workItem.assignedToTeamMember?.uniqueName == userEmail
                } else if let currentUser = currentUserDisplayName {
                    matchesAssignee = workItem.assignedToTeamMember?.displayName == currentUser
                } else {
                    matchesAssignee = false
                }
            } else if selectedAssignee == "Unassigned" {
                matchesAssignee = workItem.assignedToTeamMember == nil
            } else {
                matchesAssignee = workItem.assignedToTeamMember?.displayName == selectedAssignee
            }
            
            // Apply board filter
            let matchesBoard = selectedBoard == "All" || extractBoardName(from: workItem.fields.areaPath) == selectedBoard
            
            // Apply completion filter
            let matchesCompletion = showCompleted || !workItem.isCompleted
            
            return matchesSearch && matchesState && matchesAssignee && matchesBoard && matchesCompletion
        }
    }
    
    private func extractBoardName(from areaPath: String?) -> String? {
        guard let path = areaPath else { return nil }
        
        // Try backslash first (Windows-style: "Project\\Team\\Area")
        var components = path.split(separator: "\\").map(String.init)
        
        // If no backslashes found, try forward slash (Unix-style: "Project/Team/Area")
        if components.count == 1 {
            components = path.split(separator: "/").map(String.init)
        }
        
        // Return the last component (the most specific area/board)
        return components.last
    }
}

// MARK: - Sidebar View (Filters and Navigation)
struct SidebarView: View {
    @ObservedObject var workItemManager: WorkItemManager
    @ObservedObject var authManager: AuthenticationManager
    @Binding var searchText: String
    @Binding var selectedState: String
    @Binding var selectedAssignee: String
    @Binding var selectedBoard: String
    @Binding var showCompleted: Bool
    @Binding var selectedTab: String
    @FocusState.Binding var isSearchFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "doc.text.below.ecg")
                        .font(.title2)
                        .foregroundColor(.accentColor)
                    Text("Azure DevOps")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    Spacer()
                }
                
                // Authentication Status
                HStack(spacing: 8) {
                    if authManager.isAuthenticated {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Authenticated")
                                .font(.caption)
                                .foregroundColor(.green)
                            if let org = authManager.currentOrganization,
                               let project = authManager.currentProject {
                                Text("\(org) • \(project)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    } else {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.red)
                        Text("Not Authenticated")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    Spacer()
                }
                
                if !authManager.isAuthenticated, let message = authManager.errorMessage {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    SettingsLink {
                        Text("Open Settings…")
                    }
                }
            }
            .padding()
            
            Divider()
            
            // Search Section
            VStack(alignment: .leading, spacing: 8) {
                Text("Search")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                TextField("Search tasks...", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .focused($isSearchFocused)
            }
            .padding()
            
            Divider()
            
            // Views Section
            VStack(alignment: .leading, spacing: 12) {
                Text("Views")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Picker("", selection: $selectedTab) {
                    Label("Lists", systemImage: "list.bullet").tag("lists")
                    Label("Boards", systemImage: "square.grid.2x2").tag("boards")
                }
                .pickerStyle(SegmentedPickerStyle())
                .labelsHidden()
            }
            .padding()
            
            Divider()
            
            // Quick Filters Section
            VStack(alignment: .leading, spacing: 12) {
                Text("Quick Filters")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Toggle("Show Completed", isOn: $showCompleted)
                    .toggleStyle(SwitchToggleStyle())
                
                Picker("Assignee", selection: $selectedAssignee) {
                        Text("All").tag("All")
                        Text("Assigned to Me").tag("Assigned to Me")
                        Text("Unassigned").tag("Unassigned")
                        ForEach(uniqueAssignees, id: \.self) { assignee in
                            Text(assignee).tag(assignee)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                
                Picker("State", selection: $selectedState) {
                        Text("All").tag("All")
                        ForEach(workItemStates, id: \.self) { state in
                            Text(state).tag(state)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                    .onChange(of: selectedState) { oldValue, newValue in
                        // Auto-enable Show Completed when selecting a completed state
                        let completedStates = ["done", "closed", "resolved", "completed", "removed"]
                        if completedStates.contains(newValue.lowercased()) {
                            showCompleted = true
                        }
                    }
                
                Picker("Board", selection: $selectedBoard) {
                        Text("All").tag("All")
                        ForEach(uniqueBoards, id: \.self) { board in
                            Text(board).tag(board)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
            }
            .padding()
            
            Spacer()
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    private var workItemStates: [String] {
        let states = Set(workItemManager.workItems.map { $0.state })
        return states.sorted()
    }
    
    private var currentUserDisplayName: String? {
        // Try multiple ways to find the current user:
        
        // 1. Try matching by email if available
        if let userEmail = authManager.userEmail {
            if let found = workItemManager.workItems
                .compactMap({ $0.assignedToTeamMember })
                .first(where: { $0.uniqueName.lowercased() == userEmail.lowercased() }) {
                return found.displayName
            }
        }
        
        // 2. If email matching fails, look for the most frequently assigned user
        // (assuming the current user has the most items assigned to them)
        let assigneeCounts = Dictionary(grouping: workItemManager.workItems.compactMap { $0.assignedToTeamMember }, by: { $0.displayName })
        let mostAssigned = assigneeCounts.max(by: { $0.value.count < $1.value.count })
        
        return mostAssigned?.key
    }
    
    private var uniqueAssignees: [String] {
        let assignees = Set(workItemManager.workItems.compactMap { $0.assignedToTeamMember?.displayName })
        // Remove current user from the list
        let filtered = assignees.filter { $0 != currentUserDisplayName }
        return filtered.sorted()
    }
    
    private var uniqueBoards: [String] {
        let boards = Set(workItemManager.workItems.compactMap { item -> String? in
            if let areaPath = item.fields.areaPath {
                return extractBoardName(from: areaPath)
            }
            return nil
        })
        return boards.sorted()
    }
    
    private func extractBoardName(from areaPath: String?) -> String? {
        guard let path = areaPath else { return nil }
        
        // Try backslash first (Windows-style: "Project\\Team\\Area")
        var components = path.split(separator: "\\").map(String.init)
        
        // If no backslashes found, try forward slash (Unix-style: "Project/Team/Area")
        if components.count == 1 {
            components = path.split(separator: "/").map(String.init)
        }
        
        // Return the last component (the most specific area/board)
        return components.last
    }
}

// MARK: - Task List View (Main View)
struct TaskListView: View {
    let filteredWorkItems: [WorkItem]
    @Binding var expandedItems: Set<Int>
    let selectedBoard: String
    let workItemManager: WorkItemManager
    let authManager: AuthenticationManager
    
    @State private var editingDescriptionId: Int?
    @State private var editingDescriptionText: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Tasks")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(filteredWorkItems.count) items")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding()
            
            Divider()
            
            // Task List
            if filteredWorkItems.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    
                    Text("All caught up!")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("No tasks match your current filters")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(filteredWorkItems) { workItem in
                            let isExpanded = expandedItems.contains(workItem.id)
                            
                            VStack(alignment: .leading, spacing: 8) {
                                // Collapsed header - always visible
                                HStack(spacing: 8) {
                                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    
                                    if !isExpanded {
                                        Text(workItem.title)
                                            .font(.headline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)
                                    }
                                    
                                    Spacer()
                                    
                                    // Show badges when not expanded
                                    if !isExpanded {
                                        // Board badge (only if not filtering by board)
                                        if selectedBoard == "All", let boardName = extractBoardName(from: workItem.fields.areaPath) {
                                            Text(boardName)
                                                .font(.caption2)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.gray.opacity(0.15))
                                                .foregroundColor(.secondary)
                                                .cornerRadius(4)
                                        }
                                        
                                        // Assignee badge
                                        if let assignee = workItem.assignedToTeamMember {
                                            Text(assignee.displayName)
                                                .font(.caption2)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.gray.opacity(0.15))
                                                .foregroundColor(.secondary)
                                                .cornerRadius(4)
                                        }
                                    }
                                }
                                
                                // Expanded details - only visible when expanded
                                if isExpanded {
                                    WorkItemExpandedView(
                                        workItem: workItem,
                                        workItemManager: workItemManager,
                                        authManager: authManager
                                    )
                                    .padding(.top, 4)
                                }
                            }
                            .padding()
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
                            )
                            .padding(.horizontal)
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    if expandedItems.contains(workItem.id) {
                                        expandedItems.remove(workItem.id)
                                    } else {
                                        expandedItems.insert(workItem.id)
                                    }
                                }
                            }
                            .cursor(.pointingHand)
                        }
                    }
                }
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
    
    // Helper function to determine state color
    private func stateColor(for state: String) -> Color {
        switch state.lowercased() {
        case "new", "proposed":
            return .blue
        case "active", "committed", "in progress":
            return .orange
        case "resolved", "completed":
            return .green
        case "closed", "done":
            return .gray
        case "removed":
            return .red
        default:
            return .primary
        }
    }
    
    private func workItemTypeColor(for type: String) -> Color {
        switch type.lowercased() {
        case "bug":
            return .red
        case "task":
            return .blue
        case "user story", "story":
            return .green
        case "feature":
            return .purple
        case "epic":
            return .orange
        case "issue":
            return .pink
        case "test case":
            return .cyan
        case "requirement":
            return .indigo
        case "milestone":
            return .yellow
        default:
            return .gray
        }
    }
    
    private func saveDescription(for workItem: WorkItem, newDescription: String) async {
        guard let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            print("❌ Cannot save description: missing auth credentials")
            return
        }
        
        // Create patch operation to update description
        let patchOp = PatchOperation(
            operation: "add",
            path: "/fields/System.Description",
            value: newDescription
        )
        
        do {
            let configuration = AzureDevOpsConfiguration(
                organization: organization,
                project: project,
                team: nil,
                personalAccessToken: token,
                baseUrl: "https://dev.azure.com",
                apiVersion: "7.0",
                defaultWorkItemTypes: ["Task", "Bug", "User Story", "Feature"],
                maxWorkItems: 200,
                autoRefreshInterval: 300,
                showCompletedItems: true,
                defaultAssigneeFilter: "All"
            )
            let service = AzureDevOpsService(configuration: configuration)
            
            print("💾 Saving description for work item #\(workItem.id)")
            _ = try await service.updateWorkItem(workItem, operations: [patchOp])
            print("✅ Description saved successfully")
            
            // Refresh work items to show the update
            await workItemManager.fetchWorkItems(authManager: authManager)
        } catch {
            print("❌ Failed to save description: \(error)")
        }
    }
    
    private func extractBoardName(from areaPath: String?) -> String? {
        guard let path = areaPath else { return nil }
        
        // Try backslash first (Windows-style: "Project\\Team\\Area")
        var components = path.split(separator: "\\").map(String.init)
        
        // If no backslashes found, try forward slash (Unix-style: "Project/Team/Area")
        if components.count == 1 {
            components = path.split(separator: "/").map(String.init)
        }
        
        // Return the last component (the most specific area/board)
        return components.last
    }
}

// MARK: - Work Item Expanded View (for List)
struct WorkItemExpandedView: View {
    let workItem: WorkItem
    @ObservedObject var workItemManager: WorkItemManager
    @ObservedObject var authManager: AuthenticationManager
    
    @State private var editedTitle: String
    @State private var editedDescription: String
    @State private var editedState: String
    @State private var editedAssignee: String?
    @State private var editedPriority: Int
    @State private var editedTags: String
    @State private var editedAreaPath: String
    @State private var editedIterationPath: String
    @State private var isSaving = false
    @State private var hasChanges = false
    
    init(workItem: WorkItem, workItemManager: WorkItemManager, authManager: AuthenticationManager) {
        self.workItem = workItem
        self.workItemManager = workItemManager
        self.authManager = authManager
        _editedTitle = State(initialValue: workItem.title)
        // Convert HTML description to Markdown for editing
        let markdownDescription = HTMLMarkdownConverter.htmlToMarkdown(workItem.description)
        _editedDescription = State(initialValue: markdownDescription)
        _editedState = State(initialValue: workItem.state)
        _editedAssignee = State(initialValue: workItem.assignedTo?.displayName)
        _editedPriority = State(initialValue: workItem.priority)
        _editedTags = State(initialValue: workItem.tags.joined(separator: ", "))
        _editedAreaPath = State(initialValue: workItem.fields.areaPath ?? "")
        _editedIterationPath = State(initialValue: workItem.fields.iterationPath ?? "")
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Metadata row
            HStack(spacing: 12) {
                Text(workItem.workItemType)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.blue.opacity(0.2))
                    .foregroundColor(.blue)
                    .cornerRadius(4)
                
                Text("#\(workItem.id)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: {
                    if let url = URL(string: workItem.webUrl) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "safari")
                        Text("Open in Browser")
                    }
                    .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundColor(.blue)
                
                if hasChanges {
                    Button(isSaving ? "Saving..." : "Save Changes") {
                        Task {
                            await saveChanges()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSaving || editedTitle.isEmpty)
                    .font(.caption)
                }
            }
            
            Divider()
            
            // Title field (inline editing, no label) - left aligned
            TextField("", text: $editedTitle, axis: .vertical)
                .font(.title3)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.leading)
                .onChange(of: editedTitle) { hasChanges = true }
            
            Divider()
            
            // Details section
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 16) {
                    // State picker
                    HStack {
                        Text("State:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Picker("", selection: $editedState) {
                            ForEach(workItemManager.boardColumns, id: \.name) { column in
                                // Use the state from stateMappings if available, otherwise use column name
                                if let stateMappings = column.stateMappings,
                                   let expectedState = stateMappings[workItem.workItemType] {
                                    Text(column.name).tag(expectedState)
                                } else if !column.states.isEmpty {
                                    Text(column.name).tag(column.states.first ?? column.name)
                                }
                            }
                        }
                        .labelsHidden()
                        .frame(width: 150)
                        .pickerStyle(.menu)
                        .onChange(of: editedState) { hasChanges = true }
                    }
                    
                    // Priority picker
                    HStack {
                        Text("Priority:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Picker("", selection: $editedPriority) {
                            Text("1 - High").tag(1)
                            Text("2 - Medium").tag(2)
                            Text("3 - Low").tag(3)
                            Text("4 - Very Low").tag(4)
                        }
                        .labelsHidden()
                        .frame(width: 150)
                        .onChange(of: editedPriority) { hasChanges = true }
                    }
                }
                
                // Assigned To picker
                HStack {
                    Text("Assigned To:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("", selection: Binding(
                        get: { editedAssignee ?? "" },
                        set: { editedAssignee = $0.isEmpty ? nil : $0 }
                    )) {
                        Text("Unassigned").tag("")
                        ForEach(workItemManager.teamMembers, id: \.uniqueName) { member in
                            Text(member.displayName).tag(member.displayName)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 200)
                    .onChange(of: editedAssignee) { hasChanges = true }
                }
                
                // Tags
                HStack {
                    Text("Tags:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("Comma-separated", text: $editedTags)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption)
                        .onChange(of: editedTags) { hasChanges = true }
                }
                
                // Area Path
                HStack {
                    Text("Area Path:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("", selection: $editedAreaPath) {
                        if workItemManager.areaPaths.isEmpty {
                            Text(editedAreaPath).tag(editedAreaPath)
                        } else {
                            ForEach(workItemManager.areaPaths, id: \.self) { path in
                                Text(path).tag(path)
                            }
                        }
                    }
                    .labelsHidden()
                    .font(.caption)
                    .pickerStyle(.menu)
                    .onChange(of: editedAreaPath) { hasChanges = true }
                }
                
                // Iteration Path
                HStack {
                    Text("Iteration Path:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Picker("", selection: $editedIterationPath) {
                        if workItemManager.iterationPaths.isEmpty {
                            Text(editedIterationPath).tag(editedIterationPath)
                        } else {
                            ForEach(workItemManager.iterationPaths, id: \.self) { path in
                                Text(path).tag(path)
                            }
                        }
                    }
                    .labelsHidden()
                    .font(.caption)
                    .onChange(of: editedIterationPath) { hasChanges = true }
                }
            }
            
            Divider()
            
            // Description with Markdown support
            VStack(alignment: .leading, spacing: 8) {
                Text("Description")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                MarkdownEditorView(
                    markdown: $editedDescription,
                    isEditing: .constant(false),
                    onSave: {}
                )
                .frame(minHeight: 150)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
                )
                .onChange(of: editedDescription) { hasChanges = true }
            }
        }
        .onAppear {
            Task {
                if workItemManager.areaPaths.isEmpty {
                    await workItemManager.fetchAreaPaths(authManager: authManager)
                }
                if workItemManager.iterationPaths.isEmpty {
                    await workItemManager.fetchIterationPaths(authManager: authManager)
                }
            }
        }
    }
    
    private func saveChanges() async {
        guard let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            return
        }
        
        isSaving = true
        defer { isSaving = false }
        
        do {
            let configuration = AzureDevOpsConfiguration(
                organization: organization,
                project: project,
                team: nil,
                personalAccessToken: token,
                baseUrl: "https://dev.azure.com",
                apiVersion: "7.0",
                defaultWorkItemTypes: ["Task", "Bug", "User Story", "Feature"],
                maxWorkItems: 200,
                autoRefreshInterval: 300,
                showCompletedItems: true,
                defaultAssigneeFilter: "All"
            )
            
            let service = AzureDevOpsService(configuration: configuration)
            var operations: [PatchOperation] = []
            
            if editedTitle != workItem.title {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Title", value: editedTitle))
            }
            
            // Convert markdown back to HTML for saving (WorkItemExpandedView)
            let originalMarkdown = HTMLMarkdownConverter.htmlToMarkdown(workItem.description)
            if editedDescription != originalMarkdown {
                let htmlDescription = HTMLMarkdownConverter.markdownToHTML(editedDescription)
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Description", value: htmlDescription))
            }
            
            if editedState != workItem.state {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.State", value: editedState))
            }
            
            if editedPriority != workItem.priority {
                operations.append(PatchOperation(operation: "add", path: "/fields/Microsoft.VSTS.Common.Priority", value: String(editedPriority)))
            }
            
            if !editedTags.isEmpty && editedTags != workItem.tags.joined(separator: ", ") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Tags", value: editedTags))
            }
            
            if editedAreaPath != (workItem.fields.areaPath ?? "") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.AreaPath", value: editedAreaPath))
            }
            
            if editedIterationPath != (workItem.fields.iterationPath ?? "") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.IterationPath", value: editedIterationPath))
            }
            
            if !operations.isEmpty {
                print("💾 Saving \(operations.count) changes to work item #\(workItem.id)")
                _ = try await service.updateWorkItem(workItem, operations: operations)
                print("✅ Work item updated successfully")
                
                await workItemManager.fetchWorkItems(authManager: authManager)
                hasChanges = false
            }
        } catch {
            print("❌ Failed to save work item: \(error)")
        }
    }
}

// MARK: - Boards View (Kanban Style)
struct BoardsView: View {
    let filteredWorkItems: [WorkItem]
    @Binding var selectedBoard: String
    let showCompleted: Bool
    @ObservedObject var workItemManager: WorkItemManager
    @ObservedObject var authManager: AuthenticationManager
    
    @State private var hasAttemptedFetch = false
    @State private var columnWorkItems: [String: [WorkItem]] = [:]
    
    var body: some View {
        VStack(spacing: 0) {
            boardSwitcher
            boardContent
        }
        .onAppear {
            Task {
                // Ensure work items are loaded first
                if workItemManager.workItems.isEmpty {
                    await workItemManager.fetchWorkItems(authManager: authManager)
                }
                await workItemManager.fetchBoardColumns(boardName: effectiveBoardName, authManager: authManager)
            }
            distributeWorkItems()
        }
        .onChange(of: workItemManager.boardColumns) {
            distributeWorkItems()
        }
        .onChange(of: selectedBoard) {
            Task {
                await workItemManager.fetchBoardColumns(boardName: effectiveBoardName, authManager: authManager)
            }
        }
        .onChange(of: filteredWorkItems) {
            distributeWorkItems()
        }
    }
    
    private var boardSwitcher: some View {
        Group {
            if !uniqueBoards.isEmpty {
                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(uniqueBoards, id: \.self) { board in
                                boardBadge(for: board)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                    }
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    Divider()
                }
            }
        }
    }
    
    private func boardBadge(for board: String) -> some View {
        Button(action: {
            selectedBoard = board
        }) {
            Text(board)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selectedBoard == board ? Color.blue : Color.gray.opacity(0.2))
                .foregroundColor(selectedBoard == board ? .white : .primary)
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
    
    private var boardContent: some View {
        Group {
            if workItemManager.boardColumns.isEmpty {
                loadingView
            } else {
                columnsView
            }
        }
    }
    
    private var loadingView: some View {
        VStack {
            ProgressView("Loading board configuration...")
                .padding()
            Text("Fetching columns for board: \(effectiveBoardName)")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    private var columnsView: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(Array(visibleColumns.enumerated()), id: \.element.id) { index, column in
                    BoardColumnView(
                        column: column,
                        columnIndex: index,
                        workItems: columnWorkItems[column.id] ?? [],
                        workItemManager: workItemManager,
                        authManager: authManager
                    )
                }
            }
            .padding()
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    private var visibleColumns: [BoardColumn] {
        if showCompleted {
            return workItemManager.boardColumns
        } else {
            // Hide columns named "Done", "Closed", "Resolved", "Completed"
            let completedColumnNames = ["Done", "Closed", "Resolved", "Completed"]
            return workItemManager.boardColumns.filter { column in
                !completedColumnNames.contains { completed in
                    column.name.localizedCaseInsensitiveContains(completed)
                }
            }
        }
    }
    
    private var uniqueBoards: [String] {
        let boards = Set(workItemManager.workItems.compactMap { item -> String? in
            if let areaPath = item.fields.areaPath {
                return extractBoardName(from: areaPath)
            }
            return nil
        })
        return boards.sorted()
    }
    
    private func extractBoardName(from areaPath: String?) -> String? {
        guard let path = areaPath else { return nil }
        
        var components = path.split(separator: "\\").map(String.init)
        if components.count == 1 {
            components = path.split(separator: "/").map(String.init)
        }
        
        return components.count > 1 ? components[1] : components.first
    }
    
    private var effectiveBoardName: String {
        // Use the first available board if "All" is selected
        if selectedBoard == "All" || selectedBoard.isEmpty {
            return uniqueBoards.first ?? (authManager.currentProject ?? "Backlog items")
        }
        return selectedBoard
    }
    
    private func distributeWorkItems() {
        var assignedItems = Set<Int>()
        var distribution: [String: [WorkItem]] = [:]
        
        // Iterate through columns in order and assign items to the first matching column
        for column in workItemManager.boardColumns {
            var columnItems: [WorkItem] = []
            
            if let stateMappings = column.stateMappings {
                // Filter work items based on type -> state mapping
                for item in filteredWorkItems {
                    // Skip if already assigned to a previous column
                    if assignedItems.contains(item.id) {
                        continue
                    }
                    
                    // Check if this work item type is in the column's mappings
                    if let expectedState = stateMappings[item.workItemType] {
                        // Match if the work item's state matches the expected state for its type
                        if item.state == expectedState {
                            columnItems.append(item)
                            assignedItems.insert(item.id)
                        }
                    }
                }
            } else {
                // Fallback to old behavior if no stateMappings
                for item in filteredWorkItems {
                    if assignedItems.contains(item.id) {
                        continue
                    }
                    
                    if column.states.contains(item.state) {
                        columnItems.append(item)
                        assignedItems.insert(item.id)
                    }
                }
            }
            
            distribution[column.id] = columnItems
        }
        
        columnWorkItems = distribution
    }
}

// MARK: - Board Column View
struct BoardColumnView: View {
    let column: BoardColumn
    let columnIndex: Int
    let workItems: [WorkItem]
    @ObservedObject var workItemManager: WorkItemManager
    @ObservedObject var authManager: AuthenticationManager
    
    @State private var isTargeted = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Column header
            HStack {
                Text(column.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Text("\(workItems.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(12)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(columnColor.opacity(0.1))
            .cornerRadius(8)
            
            // Work items in this column
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(workItems) { workItem in
                        BoardCardView(workItem: workItem)
                            .environmentObject(workItemManager)
                            .environmentObject(authManager)
                            .onDrag {
                                NSItemProvider(object: String(workItem.id) as NSString)
                            }
                    }
                    
                    if workItems.isEmpty {
                        Text("No items")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .frame(width: 280)
        .frame(maxHeight: .infinity)
        .background(isTargeted ? Color.blue.opacity(0.1) : Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isTargeted ? Color.blue : Color.gray.opacity(0.2), lineWidth: isTargeted ? 2 : 1)
        )
        .onDrop(of: [.text], isTargeted: $isTargeted) { providers in
            handleDrop(providers: providers)
        }
    }
    
    private var columnColor: Color {
        let rgb = column.color(at: columnIndex)
        return Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        
        provider.loadObject(ofClass: NSString.self) { item, error in
            guard let workItemIdString = item as? String,
                  let workItemId = Int(workItemIdString) else {
                return
            }
            
            Task { @MainActor in
                guard let workItem = workItemManager.workItems.first(where: { $0.id == workItemId }),
                      let newState = column.states.first else {
                    return
                }
                
                // Don't update if already in this column's states
                guard !column.states.contains(workItem.state) else { return }
                
                await updateWorkItemState(workItem: workItem, newState: newState)
            }
        }
        
        return true
    }
    
    private func updateWorkItemState(workItem: WorkItem, newState: String) async {
        guard let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            print("❌ No configuration available")
            return
        }
        
        do {
            let configuration = AzureDevOpsConfiguration(
                organization: organization,
                project: project,
                team: nil,
                personalAccessToken: token,
                baseUrl: "https://dev.azure.com",
                apiVersion: "7.0",
                defaultWorkItemTypes: ["Task", "Bug", "User Story", "Feature"],
                maxWorkItems: 200,
                autoRefreshInterval: 300,
                showCompletedItems: true,
                defaultAssigneeFilter: "All"
            )
            
            let service = AzureDevOpsService(configuration: configuration)
            
            let patchOperation = PatchOperation(
                operation: "add",
                path: "/fields/System.State",
                value: newState
            )
            
            print("🔄 Updating work item #\(workItem.id) state to: \(newState)")
            _ = try await service.updateWorkItem(workItem, operations: [patchOperation])
            print("✅ Work item state updated successfully")
            
            // Refresh work items
            await workItemManager.fetchWorkItems(authManager: authManager)
        } catch {
            print("❌ Failed to update work item state: \(error)")
        }
    }
}

// MARK: - Board Card View
struct BoardCardView: View {
    let workItem: WorkItem
    @EnvironmentObject var workItemManager: WorkItemManager
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var showingDetail = false
    
    var body: some View {
        Button(action: {
            showingDetail = true
        }) {
            cardContent
        }
        .buttonStyle(PlainButtonStyle())
        .sheet(isPresented: $showingDetail) {
            WorkItemDetailSheet(workItem: workItem)
                .environmentObject(workItemManager)
                .environmentObject(authManager)
        }
    }
    
    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title
            Text(workItem.title)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            
            // Metadata
            HStack(spacing: 6) {
                // Work item type
                Text(workItem.workItemType)
                    .font(.caption2)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(workItemTypeColor(for: workItem.workItemType).opacity(0.2))
                    .foregroundColor(workItemTypeColor(for: workItem.workItemType))
                    .cornerRadius(3)
                
                // ID
                Text("#\(workItem.id)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            // Assignee
            if let assignee = workItem.assignedToTeamMember {
                HStack(spacing: 4) {
                    Image(systemName: "person.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(assignee.displayName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.gray.opacity(0.15), lineWidth: 1)
        )
                .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
    }
    
    private func workItemTypeColor(for type: String) -> Color {
        switch type.lowercased() {
        case "bug":
            return .red
        case "task":
            return .blue
        case "user story", "story":
            return .green
        case "feature":
            return .purple
        case "epic":
            return .orange
        case "issue":
            return .pink
        case "test case":
            return .cyan
        case "requirement":
            return .indigo
        case "milestone":
            return .yellow
        default:
            return .gray
        }
    }
}

// MARK: - Work Item Detail Sheet
struct WorkItemDetailSheet: View {
    let workItem: WorkItem
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var workItemManager: WorkItemManager
    @EnvironmentObject var authManager: AuthenticationManager
    
    @State private var editedTitle: String
    @State private var editedDescription: String
    @State private var editedState: String
    @State private var editedAssignee: String?
    @State private var editedPriority: Int
    @State private var editedTags: String
    @State private var editedDueDate: Date?
    @State private var editedAreaPath: String
    @State private var editedIterationPath: String
    @State private var isSaving = false
    
    init(workItem: WorkItem) {
        self.workItem = workItem
        _editedTitle = State(initialValue: workItem.title)
        // Convert HTML description to Markdown for editing
        let markdownDescription = HTMLMarkdownConverter.htmlToMarkdown(workItem.description)
        _editedDescription = State(initialValue: markdownDescription)
        _editedState = State(initialValue: workItem.state)
        _editedAssignee = State(initialValue: workItem.assignedTo?.displayName)
        _editedPriority = State(initialValue: workItem.priority)
        _editedTags = State(initialValue: workItem.tags.joined(separator: ", "))
        _editedDueDate = State(initialValue: workItem.dueDate)
        _editedAreaPath = State(initialValue: workItem.fields.areaPath ?? "")
        _editedIterationPath = State(initialValue: workItem.fields.iterationPath ?? "")
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Basic Information") {
                    TextField("", text: $editedTitle, axis: .vertical)
                        .font(.title2)
                        .textFieldStyle(.plain)
                        .padding(.vertical, 4)
                    
                    VStack(alignment: .leading) {
                        Text("Description")
                            .font(.headline)
                        MarkdownEditorView(
                            markdown: $editedDescription,
                            isEditing: .constant(false),
                            onSave: {}
                        )
                        .frame(minHeight: 150)
                    }
                }
                
                Section("Details") {
                    Picker("State", selection: $editedState) {
                        ForEach(workItemManager.boardColumns, id: \.name) { column in
                            // Use the state from stateMappings if available, otherwise use column name
                            if let stateMappings = column.stateMappings, 
                               let expectedState = stateMappings[workItem.workItemType] {
                                Text(column.name).tag(expectedState)
                            } else if !column.states.isEmpty {
                                Text(column.name).tag(column.states.first ?? column.name)
                            }
                        }
                    }
                    
                    Picker("Priority", selection: $editedPriority) {
                        Text("1 - High").tag(1)
                        Text("2 - Medium").tag(2)
                        Text("3 - Low").tag(3)
                        Text("4 - Very Low").tag(4)
                    }
                    
                    Picker("Assigned To", selection: Binding(
                        get: { editedAssignee ?? "" },
                        set: { editedAssignee = $0.isEmpty ? nil : $0 }
                    )) {
                        Text("Unassigned").tag("")
                        ForEach(workItemManager.teamMembers, id: \.uniqueName) { member in
                            Text(member.displayName).tag(member.displayName)
                        }
                    }
                }
                
                Section("Planning") {
                    DatePicker("Due Date", selection: Binding(
                        get: { editedDueDate ?? Date() },
                        set: { editedDueDate = $0 }
                    ), displayedComponents: .date)
                    
                    TextField("Tags (comma-separated)", text: $editedTags)
                        .textFieldStyle(.roundedBorder)
                }
                
                Section("Organization") {
                    Picker("Area Path", selection: $editedAreaPath) {
                        if workItemManager.areaPaths.isEmpty {
                            Text(editedAreaPath).tag(editedAreaPath)
                        } else {
                            ForEach(workItemManager.areaPaths, id: \.self) { path in
                                Text(path).tag(path)
                            }
                        }
                    }
                    
                    Picker("Iteration Path", selection: $editedIterationPath) {
                        if workItemManager.iterationPaths.isEmpty {
                            Text(editedIterationPath).tag(editedIterationPath)
                        } else {
                            ForEach(workItemManager.iterationPaths, id: \.self) { path in
                                Text(path).tag(path)
                            }
                        }
                    }
                }
                
                Section("Metadata") {
                    LabeledContent("Work Item Type", value: workItem.workItemType)
                    LabeledContent("ID", value: "#\(workItem.id)")
                    LabeledContent("Created", value: workItem.createdDate.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Changed", value: workItem.changedDate.formatted(date: .abbreviated, time: .shortened))
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit Work Item")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaving ? "Saving..." : "Save") {
                        Task {
                            await saveChanges()
                        }
                    }
                    .disabled(isSaving || editedTitle.isEmpty)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Open in Browser") {
                        if let url = URL(string: workItem.webUrl) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            }
            .onAppear {
                Task {
                    if workItemManager.areaPaths.isEmpty {
                        await workItemManager.fetchAreaPaths(authManager: authManager)
                    }
                    if workItemManager.iterationPaths.isEmpty {
                        await workItemManager.fetchIterationPaths(authManager: authManager)
                    }
                }
            }
        }
        .frame(minWidth: 600, minHeight: 700)
    }
    
    private func saveChanges() async {
        guard let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            return
        }
        
        isSaving = true
        defer { isSaving = false }
        
        do {
            let configuration = AzureDevOpsConfiguration(
                organization: organization,
                project: project,
                team: nil,
                personalAccessToken: token,
                baseUrl: "https://dev.azure.com",
                apiVersion: "7.0",
                defaultWorkItemTypes: ["Task", "Bug", "User Story", "Feature"],
                maxWorkItems: 200,
                autoRefreshInterval: 300,
                showCompletedItems: true,
                defaultAssigneeFilter: "All"
            )
            
            let service = AzureDevOpsService(configuration: configuration)
            
            var operations: [PatchOperation] = []
            
            // Add operations for changed fields
            if editedTitle != workItem.title {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Title", value: editedTitle))
            }
            
            // Convert markdown back to HTML for saving (WorkItemDetailSheet)
            let originalMarkdown = HTMLMarkdownConverter.htmlToMarkdown(workItem.description)
            if editedDescription != originalMarkdown {
                let htmlDescription = HTMLMarkdownConverter.markdownToHTML(editedDescription)
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Description", value: htmlDescription))
            }
            
            if editedState != workItem.state {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.State", value: editedState))
            }
            
            if editedPriority != workItem.priority {
                operations.append(PatchOperation(operation: "add", path: "/fields/Microsoft.VSTS.Common.Priority", value: String(editedPriority)))
            }
            
            if !editedTags.isEmpty && editedTags != workItem.tags.joined(separator: ", ") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.Tags", value: editedTags))
            }
            
            if editedAreaPath != (workItem.fields.areaPath ?? "") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.AreaPath", value: editedAreaPath))
            }
            
            if editedIterationPath != (workItem.fields.iterationPath ?? "") {
                operations.append(PatchOperation(operation: "add", path: "/fields/System.IterationPath", value: editedIterationPath))
            }
            
            if !operations.isEmpty {
                print("💾 Saving \(operations.count) changes to work item #\(workItem.id)")
                _ = try await service.updateWorkItem(workItem, operations: operations)
                print("✅ Work item updated successfully")
                
                // Refresh work items
                await workItemManager.fetchWorkItems(authManager: authManager)
                
                dismiss()
            } else {
                print("ℹ️ No changes to save")
                dismiss()
            }
        } catch {
            print("❌ Failed to save work item: \(error)")
        }
    }
}

// MARK: - View Extensions
extension View {
    func cursor(_ cursor: NSCursor) -> some View {
        self.onContinuousHover { phase in
            switch phase {
            case .active:
                cursor.push()
            case .ended:
                NSCursor.pop()
            }
        }
    }
}

#Preview {
    ContentView()
}
