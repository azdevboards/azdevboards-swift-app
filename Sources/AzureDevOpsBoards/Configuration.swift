import Foundation

// MARK: - Azure DevOps Configuration

/// Main configuration for Azure DevOps connection and settings
struct AzureDevOpsConfiguration {
    /// Azure DevOps organization name (e.g., "mycompany" from https://dev.azure.com/mycompany)
    var organization: String
    
    /// Project name within the organization
    var project: String
    
    /// Team name within the project (optional, defaults to project name)
    var team: String?
    
    /// Authentication token from Platform SSO or Azure CLI
    var personalAccessToken: String?
    
    /// Base URL for Azure DevOps (usually https://dev.azure.com)
    var baseUrl: String
    
    /// API version to use for REST calls
    var apiVersion: String
    
    /// Default work item types to show
    var defaultWorkItemTypes: [String]
    
    /// Maximum number of work items to fetch in one request
    var maxWorkItems: Int
    
    /// Auto-refresh interval in seconds
    var autoRefreshInterval: TimeInterval
    
    /// Whether to show completed work items by default
    var showCompletedItems: Bool
    
    /// Default assignee filter ("All", "Me", "Unassigned")
    var defaultAssigneeFilter: String
    
    /// Initialize with default values
    init(
        organization: String = "",
        project: String = "",
        team: String? = nil,
        personalAccessToken: String? = nil,
        baseUrl: String = "https://dev.azure.com",
        apiVersion: String = "7.0",
        defaultWorkItemTypes: [String] = ["User Story", "Bug", "Task", "Feature"],
        maxWorkItems: Int = 200,
        autoRefreshInterval: TimeInterval = 300, // 5 minutes
        showCompletedItems: Bool = false,
        defaultAssigneeFilter: String = "Me"
    ) {
        self.organization = organization
        self.project = project
        self.team = team
        self.personalAccessToken = personalAccessToken
        self.baseUrl = baseUrl
        self.apiVersion = apiVersion
        self.defaultWorkItemTypes = defaultWorkItemTypes
        self.maxWorkItems = maxWorkItems
        self.autoRefreshInterval = autoRefreshInterval
        self.showCompletedItems = showCompletedItems
        self.defaultAssigneeFilter = defaultAssigneeFilter
    }
    
    /// Check if configuration is valid for API calls
    var isValid: Bool {
        return !organization.isEmpty && 
               !project.isEmpty && 
               personalAccessToken != nil &&
               !personalAccessToken!.isEmpty
    }
    
    /// Get the effective team name (defaults to project name)
    var effectiveTeam: String {
        return team ?? project
    }
    
    /// Generate base API URL for this organization and project
    var apiBaseUrl: String {
        return "\(baseUrl)/\(organization)/\(project)/_apis"
    }
    
    /// Generate work items API URL
    var workItemsApiUrl: String {
        return "\(apiBaseUrl)/wit/workitems"
    }
    
    /// Generate work item queries API URL
    var queriesApiUrl: String {
        return "\(apiBaseUrl)/wit/wiql"
    }
    
    /// Generate team members API URL
    var teamMembersApiUrl: String {
        return "\(baseUrl)/\(organization)/_apis/projects/\(project)/teams/\(effectiveTeam)/members"
    }
    
    /// Generate URL for a specific work item
    func workItemUrl(id: Int) -> String {
        return "\(workItemsApiUrl)/\(id)"
    }
    
    /// Generate web URL for a work item
    func workItemWebUrl(id: Int) -> String {
        return "\(baseUrl)/\(organization)/\(project)/_workitems/edit/\(id)"
    }
}

// MARK: - User Preferences

/// User preferences for the application
struct UserPreferences: Codable {
    /// Last used organization
    var lastOrganization: String?
    
    /// Last used project
    var lastProject: String?
    
    /// Last used team
    var lastTeam: String?
    
    /// Window size and position
    var windowFrame: WindowFrame?
    
    /// UI preferences
    var showCompletedItems: Bool
    var defaultAssigneeFilter: String
    var autoRefreshEnabled: Bool
    var refreshInterval: TimeInterval
    
    /// Theme preferences
    var preferredColorScheme: String? // "light", "dark", or nil for system
    
    /// Notification preferences
    var notificationsEnabled: Bool
    var notifyOnAssignment: Bool
    var notifyOnDueDates: Bool
    
    init(
        lastOrganization: String? = nil,
        lastProject: String? = nil,
        lastTeam: String? = nil,
        windowFrame: WindowFrame? = nil,
        showCompletedItems: Bool = false,
        defaultAssigneeFilter: String = "Me",
        autoRefreshEnabled: Bool = true,
        refreshInterval: TimeInterval = 300,
        preferredColorScheme: String? = nil,
        notificationsEnabled: Bool = true,
        notifyOnAssignment: Bool = true,
        notifyOnDueDates: Bool = true
    ) {
        self.lastOrganization = lastOrganization
        self.lastProject = lastProject
        self.lastTeam = lastTeam
        self.windowFrame = windowFrame
        self.showCompletedItems = showCompletedItems
        self.defaultAssigneeFilter = defaultAssigneeFilter
        self.autoRefreshEnabled = autoRefreshEnabled
        self.refreshInterval = refreshInterval
        self.preferredColorScheme = preferredColorScheme
        self.notificationsEnabled = notificationsEnabled
        self.notifyOnAssignment = notifyOnAssignment
        self.notifyOnDueDates = notifyOnDueDates
    }
}

/// Window frame for saving/restoring window position
struct WindowFrame: Codable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
}

// MARK: - Configuration Manager

/// Manages application configuration and user preferences
@Observable
final class ConfigurationManager: @unchecked Sendable {
    /// Current Azure DevOps configuration
    var configuration: AzureDevOpsConfiguration
    
    /// User preferences
    var preferences: UserPreferences
    
    /// File URL for saving preferences
    private let preferencesUrl: URL
    
    init() {
        // Initialize with default values
        self.configuration = AzureDevOpsConfiguration()
        self.preferences = UserPreferences()
        
        // Set up preferences file path
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appFolder = appSupport.appendingPathComponent("AzureDevOpsBoards")
        try? FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)
        self.preferencesUrl = appFolder.appendingPathComponent("preferences.json")
        
        // Load saved preferences
        loadPreferences()
        
        // Apply saved preferences to configuration
        applyPreferencesToConfiguration()
    }
    
    /// Update configuration with new values
    func updateConfiguration(
        organization: String? = nil,
        project: String? = nil,
        team: String? = nil,
        personalAccessToken: String? = nil
    ) {
        if let organization = organization {
            configuration.organization = organization
            preferences.lastOrganization = organization
        }
        
        if let project = project {
            configuration.project = project
            preferences.lastProject = project
        }
        
        if let team = team {
            configuration.team = team
            preferences.lastTeam = team
        }
        
        if let token = personalAccessToken {
            configuration.personalAccessToken = token
        }
        
        savePreferences()
    }
    
    /// Update user preferences
    func updatePreferences(_ newPreferences: UserPreferences) {
        preferences = newPreferences
        applyPreferencesToConfiguration()
        savePreferences()
    }
    
    /// Load preferences from disk
    private func loadPreferences() {
        guard FileManager.default.fileExists(atPath: preferencesUrl.path) else {
            return
        }
        
        do {
            let data = try Data(contentsOf: preferencesUrl)
            preferences = try JSONDecoder().decode(UserPreferences.self, from: data)
        } catch {
            print("❌ Failed to load preferences: \(error)")
        }
    }
    
    /// Save preferences to disk
    private func savePreferences() {
        do {
            let data = try JSONEncoder().encode(preferences)
            try data.write(to: preferencesUrl)
        } catch {
            print("❌ Failed to save preferences: \(error)")
        }
    }
    
    /// Apply saved preferences to configuration
    private func applyPreferencesToConfiguration() {
        if let org = preferences.lastOrganization {
            configuration.organization = org
        }
        
        if let project = preferences.lastProject {
            configuration.project = project
        }
        
        if let team = preferences.lastTeam {
            configuration.team = team
        }
        
        configuration.showCompletedItems = preferences.showCompletedItems
        configuration.defaultAssigneeFilter = preferences.defaultAssigneeFilter
        configuration.autoRefreshInterval = preferences.refreshInterval
    }
}

// MARK: - Environment Detection

extension AzureDevOpsConfiguration {
    /// Try to detect Azure DevOps configuration from environment
    static func fromEnvironment() -> AzureDevOpsConfiguration {
        var config = AzureDevOpsConfiguration()
        
        // Check for Azure DevOps CLI configuration
        if let azDevOpsOutput = try? shellOutput("az devops project show --output json") {
            if let data = azDevOpsOutput.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                
                if let name = json["name"] as? String {
                    config.project = name
                }
                
                // Extract organization from URL
                if let url = json["url"] as? String {
                    let components = url.components(separatedBy: "/")
                    if let orgIndex = components.firstIndex(of: "dev.azure.com"),
                       orgIndex + 1 < components.count {
                        config.organization = components[orgIndex + 1]
                    }
                }
            }
        }
        
        // Check for environment variables
        if let org = ProcessInfo.processInfo.environment["AZURE_DEVOPS_ORG"] {
            config.organization = org
        }
        
        if let project = ProcessInfo.processInfo.environment["AZURE_DEVOPS_PROJECT"] {
            config.project = project
        }
        
        if let token = ProcessInfo.processInfo.environment["AZURE_DEVOPS_EXT_PAT"] {
            config.personalAccessToken = token
        }
        
        return config
    }
    
    /// Execute shell command and return output
    private static func shellOutput(_ command: String) throws -> String {
        let process = Process()
        let pipe = Pipe()
        
        process.standardOutput = pipe
        process.standardError = pipe
        process.arguments = ["-c", command]
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        
        try process.run()
        
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }
}

// MARK: - Default Configurations

extension AzureDevOpsConfiguration {
    /// Common work item queries for different scenarios
    enum CommonQueries {
        static let myActiveItems = "SELECT [System.Id], [System.Title], [System.State] FROM WorkItems WHERE [System.AssignedTo] = @Me AND [System.State] <> 'Done' AND [System.State] <> 'Closed'"
        
        static let myRecentlyChanged = "SELECT [System.Id], [System.Title], [System.State] FROM WorkItems WHERE [System.AssignedTo] = @Me AND [System.ChangedDate] >= @Today - 7"
        
        static let teamActiveItems = "SELECT [System.Id], [System.Title], [System.State], [System.AssignedTo] FROM WorkItems WHERE [System.TeamProject] = @Project AND [System.State] <> 'Done' AND [System.State] <> 'Closed'"
        
        static let unassignedItems = "SELECT [System.Id], [System.Title], [System.State] FROM WorkItems WHERE [System.AssignedTo] = '' AND [System.State] <> 'Done' AND [System.State] <> 'Closed'"
        
        static let highPriorityItems = "SELECT [System.Id], [System.Title], [System.State], [Microsoft.VSTS.Common.Priority] FROM WorkItems WHERE [Microsoft.VSTS.Common.Priority] = 1 AND [System.State] <> 'Done' AND [System.State] <> 'Closed'"
        
        static let overdueItems = "SELECT [System.Id], [System.Title], [Microsoft.VSTS.Scheduling.DueDate] FROM WorkItems WHERE [Microsoft.VSTS.Scheduling.DueDate] < @Today AND [System.State] <> 'Done' AND [System.State] <> 'Closed'"
    }
}
