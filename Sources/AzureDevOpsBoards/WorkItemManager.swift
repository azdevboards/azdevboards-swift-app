import Foundation
import SwiftUI

/// Manages work items data and operations
@MainActor
class WorkItemManager: ObservableObject {
    @Published var workItems: [WorkItem] = []
    @Published var teamMembers: [TeamMember] = []
    @Published var boardColumns: [BoardColumn] = []
    @Published var availableBoards: [String] = []
    @Published var areaPaths: [String] = []
    @Published var iterationPaths: [String] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    /// Fetch work items from Azure DevOps
    func fetchWorkItems(authManager: AuthenticationManager) async {
        guard authManager.isAuthenticated,
              let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            errorMessage = "Authentication required"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            // Create service with current configuration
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
            let azureDevOpsService = AzureDevOpsService(configuration: configuration)
            
            // Fetch team members first
            let members = try await azureDevOpsService.fetchTeamMembers()
            teamMembers = members
            
            // Fetch work items
            print("🔍 WorkItemManager: About to call azureDevOpsService.fetchWorkItems()")
            let items = try await azureDevOpsService.fetchWorkItems()
            print("🔍 WorkItemManager: Successfully got \(items.count) items from service")
            workItems = items
            
        } catch {
            errorMessage = "Failed to fetch work items: \(error.localizedDescription)"
            print("❌ Error fetching work items: \(error)")
        }
        
        isLoading = false
    }
    
    /// Update a work item
    func updateWorkItem(_ workItem: WorkItem, authManager: AuthenticationManager) async -> Bool {
        guard authManager.isAuthenticated,
              let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            errorMessage = "Authentication required"
            return false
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
            let azureDevOpsService = AzureDevOpsService(configuration: configuration)
            
            let updatedItem = try await azureDevOpsService.updateWorkItem(workItem, operations: [])
            
            // Update the local copy
            if let index = workItems.firstIndex(where: { $0.id == updatedItem.id }) {
                workItems[index] = updatedItem
            }
            
            return true
        } catch {
            errorMessage = "Failed to update work item: \(error.localizedDescription)"
            print("❌ Error updating work item: \(error)")
            return false
        }
    }
    
    /// Create a new work item (placeholder - not implemented in service yet)
    func createWorkItem(title: String, type: String, description: String?, authManager: AuthenticationManager) async -> Bool {
        errorMessage = "Create work item not yet implemented"
        print("⚠️ Create work item not yet implemented")
        return false
    }
    
    /// Fetch board columns for a specific board
    func fetchBoardColumns(boardName: String, authManager: AuthenticationManager) async {
        guard authManager.isAuthenticated,
              let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            print("❌ Authentication required for fetching board columns")
            return
        }
        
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
        let azureDevOpsService = AzureDevOpsService(configuration: configuration)
        
        // First, try to list available boards (only if not already populated)
        if availableBoards.isEmpty {
            do {
                let boards = try await azureDevOpsService.listBoards()
                availableBoards = boards
                print("📋 Available boards: \(boards)")
            } catch {
                print("❌ Failed to list boards: \(error)")
            }
        }
        
        // Now fetch the specific board requested
        do {
            print("🔍 Fetching columns for board: '\(boardName)'")
            let columns = try await azureDevOpsService.fetchBoardColumns(boardName: boardName)
            print("✅ Successfully fetched \(columns.count) board columns from '\(boardName)'")
            for (index, column) in columns.enumerated() {
                print("   Column \(index + 1): '\(column.name)' with states: \(column.states)")
            }
            boardColumns = columns
            return
        } catch {
            print("❌ Failed to fetch board '\(boardName)': \(error)")
        }
        
        // Fallback: Try common board name variations
        let boardNamesToTry = [
            "Backlog items",
            "Stories",
            "Backlog",
            project + " Team",
            project
        ]
        
        for tryBoardName in boardNamesToTry {
            do {
                print("🔍 Trying fallback board name: '\(tryBoardName)'")
                boardColumns = try await azureDevOpsService.fetchBoardColumns(boardName: tryBoardName)
                print("✅ Successfully fetched \(boardColumns.count) board columns from '\(tryBoardName)'")
                return // Success, exit early
            } catch {
                print("❌ Failed to fetch board '\(tryBoardName)': \(error)")
            }
        }
        
        // All attempts failed, fallback to inferring from states
        print("⚠️ All board name attempts failed, falling back to state inference")
        inferBoardColumnsFromStates()
    }
    
    /// Infer board columns from work item states (fallback when API is unavailable)
    private func inferBoardColumnsFromStates() {
        let uniqueStates = Set(workItems.map { $0.state })
        let orderedStates = ["New", "Planned", "Active", "In Progress", "Developing", "Testing", "Ready for Review", "In Review", "Troubleshooting", "Blocked", "Stuck", "On Hold", "Done", "Closed", "Resolved", "Completed"]
        
        var columns: [BoardColumn] = []
        var columnIndex = 0
        
        for state in orderedStates {
            if uniqueStates.contains(state) {
                columns.append(BoardColumn(
                    id: UUID().uuidString,
                    name: state,
                    order: columnIndex,
                    itemLimit: nil,
                    states: [state],
                    stateMappings: nil,
                    columnType: nil
                ))
                columnIndex += 1
            }
        }
        
        // Add any remaining states not in the ordered list
        for state in uniqueStates.sorted() {
            if !orderedStates.contains(state) {
                columns.append(BoardColumn(
                    id: UUID().uuidString,
                    name: state,
                    order: columnIndex,
                    itemLimit: nil,
                    states: [state],
                    stateMappings: nil,
                    columnType: nil
                ))
                columnIndex += 1
            }
        }
        
        boardColumns = columns
        print("✅ Inferred \(boardColumns.count) board columns from work item states")
    }
    
    /// Fetch area paths from Azure DevOps
    func fetchAreaPaths(authManager: AuthenticationManager) async {
        guard authManager.isAuthenticated,
              let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            print("❌ Authentication required for fetching area paths")
            return
        }
        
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
        let azureDevOpsService = AzureDevOpsService(configuration: configuration)
        
        do {
            areaPaths = try await azureDevOpsService.fetchAreaPaths()
            print("✅ Fetched \(areaPaths.count) area paths")
        } catch {
            print("❌ Failed to fetch area paths: \(error)")
        }
    }
    
    /// Fetch iteration paths from Azure DevOps
    func fetchIterationPaths(authManager: AuthenticationManager) async {
        guard authManager.isAuthenticated,
              let organization = authManager.currentOrganization,
              let project = authManager.currentProject,
              let token = authManager.authToken else {
            print("❌ Authentication required for fetching iteration paths")
            return
        }
        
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
        let azureDevOpsService = AzureDevOpsService(configuration: configuration)
        
        do {
            iterationPaths = try await azureDevOpsService.fetchIterationPaths()
            print("✅ Fetched \(iterationPaths.count) iteration paths")
        } catch {
            print("❌ Failed to fetch iteration paths: \(error)")
        }
    }
    
    /// Clear all data
    func clearData() {
        workItems = []
        teamMembers = []
        errorMessage = nil
    }
}
