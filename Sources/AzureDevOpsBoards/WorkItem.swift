import Foundation

// MARK: - Core Work Item Models

/// Represents an Azure DevOps work item with all essential fields
struct WorkItem: Identifiable, Codable, Hashable {
    let id: Int
    let url: String
    let revision: Int
    let fields: WorkItemFields
    
    enum CodingKeys: String, CodingKey {
        case id
        case url
        case revision = "rev"  // Map Azure DevOps "rev" field to our "revision"
        case fields
    }
    
    var title: String { fields.title }
    var description: String { fields.description ?? "" }
    var state: String { fields.state }
    var assignedTo: AssignedUser? { fields.assignedTo }
    var assignedToTeamMember: TeamMember? { fields.assignedTo?.asTeamMember }
    var tags: [String] { 
        fields.tags?.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) } ?? []
    }
    var priority: Int { fields.priority ?? 2 }
    var workItemType: String { fields.workItemType }
    var createdDate: Date { fields.createdDate }
    var changedDate: Date { fields.changedDate }
    var dueDate: Date? { fields.dueDate }
    
    /// Check if work item is in a completed state
    var isCompleted: Bool {
        let completedStates = ["Done", "Closed", "Resolved", "Completed"]
        return completedStates.contains(state)
    }
    
    /// Generate Azure DevOps web URL for this work item
    var webUrl: String {
        guard let baseUrl = url.components(separatedBy: "/_apis/").first else {
            return url
        }
        return "\(baseUrl)/_workitems/edit/\(id)"
    }
}

/// Represents a user assigned to a work item (simpler than full TeamMember)
struct AssignedUser: Codable, Hashable {
    let displayName: String?
    let uniqueName: String?
    let url: String?
    let imageUrl: String?
    
    var id: String { uniqueName ?? displayName ?? "unknown" }
    
    /// Convert to TeamMember for UI compatibility
    var asTeamMember: TeamMember {
        let identity = TeamMemberIdentity(
            id: id,
            displayName: displayName ?? "Unknown",
            uniqueName: uniqueName ?? "",
            url: url,
            imageUrl: imageUrl
        )
        return TeamMember(identity: identity)
    }
}

/// Work item field values from Azure DevOps API
struct WorkItemFields: Codable, Hashable {
    let title: String
    let description: String?
    let state: String
    let assignedTo: AssignedUser?
    let tags: String?
    let priority: Int?
    let workItemType: String
    let createdDate: Date
    let changedDate: Date
    let dueDate: Date?
    let areaPath: String?
    let iterationPath: String?
    let storyPoints: Double?
    let originalEstimate: Double?
    let remainingWork: Double?
    let completedWork: Double?
    
    enum CodingKeys: String, CodingKey {
        case title = "System.Title"
        case description = "System.Description"
        case state = "System.State"
        case assignedTo = "System.AssignedTo"
        case tags = "System.Tags"
        case priority = "Microsoft.VSTS.Common.Priority"
        case workItemType = "System.WorkItemType"
        case createdDate = "System.CreatedDate"
        case changedDate = "System.ChangedDate"
        case dueDate = "Microsoft.VSTS.Scheduling.DueDate"
        case areaPath = "System.AreaPath"
        case iterationPath = "System.IterationPath"
        case storyPoints = "Microsoft.VSTS.Scheduling.StoryPoints"
        case originalEstimate = "Microsoft.VSTS.Scheduling.OriginalEstimate"
        case remainingWork = "Microsoft.VSTS.Scheduling.RemainingWork"
        case completedWork = "Microsoft.VSTS.Scheduling.CompletedWork"
    }
}

// MARK: - Team Member Models

/// Represents a team member in Azure DevOps
struct TeamMember: Identifiable, Codable, Hashable {
    let identity: TeamMemberIdentity
    
    var id: String { identity.id }
    var displayName: String { identity.displayName }
    var uniqueName: String { identity.uniqueName }
    var url: String? { identity.url }
    var imageUrl: String? { identity.imageUrl }
    
    /// Short display name for UI (first name + last initial)
    var shortName: String {
        let parts = displayName.split(separator: " ")
        if parts.count >= 2 {
            return "\(parts[0]) \(parts[1].prefix(1))."
        }
        return displayName
    }
    
    /// Email address extracted from uniqueName
    var email: String {
        return uniqueName
    }
}

/// Identity information for team members
struct TeamMemberIdentity: Codable, Hashable {
    let id: String
    let displayName: String
    let uniqueName: String
    let url: String?
    let imageUrl: String?
}

/// Response structure for team members API
struct TeamMembersResponse: Codable {
    let value: [TeamMember]
    let count: Int
}

// MARK: - Work Item Responses

/// Response structure for work item queries
struct WorkItemQueryResponse: Codable {
    let queryType: String
    let queryResultType: String
    let asOf: Date
    let columns: [WorkItemColumn]
    let workItems: [WorkItemReference]
}

/// Work item reference in query results
struct WorkItemReference: Codable {
    let id: Int
    let url: String
}

/// Column definition in work item queries
struct WorkItemColumn: Codable {
    let referenceName: String
    let name: String
    let url: String
}

/// Response structure for work item batch get
struct WorkItemBatchResponse: Codable {
    let count: Int
    let value: [WorkItem]
}

// MARK: - Board Configuration

/// Represents a board column configuration from Azure DevOps
struct BoardColumn: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let order: Int?  // Column order from Azure DevOps
    let itemLimit: Int?
    let states: [String]  // Kept for backward compatibility, but deprecated
    let stateMappings: [String: String]?  // workItemType -> expectedState
    let columnType: String?
    
    /// Get color for column based on index
    func color(at index: Int) -> (r: Double, g: Double, b: Double) {
        let colors: [(Double, Double, Double)] = [
            (0.0, 0.478, 1.0),      // Blue - Planned
            (1.0, 0.584, 0.0),      // Orange - Developing
            (1.0, 0.271, 0.227),    // Red - Troubleshooting
            (0.686, 0.322, 0.871),  // Purple - Testing
            (1.0, 0.8, 0.0),        // Yellow - Stuck
            (0.204, 0.780, 0.349),  // Green - Done
            (0.0, 0.478, 0.659),    // Teal
            (1.0, 0.412, 0.706),    // Pink
            (0.608, 0.349, 0.714),  // Deep Purple
            (0.259, 0.522, 0.957)   // Indigo
        ]
        return colors[index % colors.count]
    }
}

// MARK: - Work Item Operations

/// Request structure for work item updates
struct WorkItemUpdateRequest: Codable {
    let operations: [WorkItemOperation]
    
    init(operations: [WorkItemOperation]) {
        self.operations = operations
    }
}

/// Individual work item field operation
struct WorkItemOperation: Codable {
    let op: String
    let path: String
    let value: AnyCodable?
    
    enum CodingKeys: String, CodingKey {
        case op, path, value
    }
    
    init(op: String, path: String, value: Any?) {
        self.op = op
        self.path = path
        self.value = value != nil ? AnyCodable(value!) : nil
    }
}

/// Helper struct to encode/decode Any values
struct AnyCodable: Codable {
    let value: Any
    
    init(_ value: Any) {
        self.value = value
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        
        if let stringValue = value as? String {
            try container.encode(stringValue)
        } else if let intValue = value as? Int {
            try container.encode(intValue)
        } else if let doubleValue = value as? Double {
            try container.encode(doubleValue)
        } else if let boolValue = value as? Bool {
            try container.encode(boolValue)
        } else if let dictValue = value as? [String: Any] {
            try container.encode(dictValue.mapValues { AnyCodable($0) })
        } else {
            // Fallback to string representation
            try container.encode(String(describing: value))
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        if let stringValue = try? container.decode(String.self) {
            value = stringValue
        } else if let intValue = try? container.decode(Int.self) {
            value = intValue
        } else if let doubleValue = try? container.decode(Double.self) {
            value = doubleValue
        } else if let boolValue = try? container.decode(Bool.self) {
            value = boolValue
        } else {
            value = "null"
        }
    }
}

// MARK: - Utility Extensions

extension WorkItem {
    /// Create a work item operation to update a field
    static func updateOperation(field: String, value: Any?) -> WorkItemOperation {
        return WorkItemOperation(op: "add", path: "/fields/\(field)", value: value)
    }
    
    /// Common field paths for Azure DevOps work items
    enum FieldPath {
        static let title = "System.Title"
        static let description = "System.Description"
        static let state = "System.State"
        static let assignedTo = "System.AssignedTo"
        static let tags = "System.Tags"
        static let priority = "Microsoft.VSTS.Common.Priority"
        static let dueDate = "Microsoft.VSTS.Scheduling.DueDate"
        static let storyPoints = "Microsoft.VSTS.Scheduling.StoryPoints"
        static let areaPath = "System.AreaPath"
        static let iterationPath = "System.IterationPath"
    }
}

extension TeamMember {
    /// Create a team member object for API operations
    var apiValue: [String: String] {
        return [
            "id": id,
            "displayName": displayName,
            "uniqueName": uniqueName
        ]
    }
}

// MARK: - Mock Data for Development

extension WorkItem {
    /// Create mock work items for development and testing
    static let mockItems: [WorkItem] = [
        WorkItem(
            id: 1001,
            url: "https://dev.azure.com/myorg/_apis/wit/workItems/1001",
            revision: 5,
            fields: WorkItemFields(
                title: "Implement user authentication system",
                description: "Create a secure authentication system with Entra ID integration. This should include login, logout, and token refresh functionality.",
                state: "Active",
                assignedTo: AssignedUser(
                    displayName: "John Doe",
                    uniqueName: "john.doe@company.com",
                    url: nil,
                    imageUrl: nil
                ),
                tags: "authentication;security;backend",
                priority: 1,
                workItemType: "User Story",
                createdDate: Date().addingTimeInterval(-86400 * 7),
                changedDate: Date().addingTimeInterval(-3600),
                dueDate: Date().addingTimeInterval(86400 * 3),
                areaPath: "MyProject\\Backend",
                iterationPath: "MyProject\\Sprint 1",
                storyPoints: 5.0,
                originalEstimate: 16.0,
                remainingWork: 8.0,
                completedWork: 8.0
            )
        ),
        WorkItem(
            id: 1002,
            url: "https://dev.azure.com/myorg/_apis/wit/workItems/1002",
            revision: 3,
            fields: WorkItemFields(
                title: "Design responsive dashboard layout",
                description: "Create a responsive dashboard that works on desktop and mobile devices.",
                state: "Done",
                assignedTo: AssignedUser(
                    displayName: "Jane Smith",
                    uniqueName: "jane.smith@company.com",
                    url: nil,
                    imageUrl: nil
                ),
                tags: "ui;design;frontend",
                priority: 2,
                workItemType: "User Story",
                createdDate: Date().addingTimeInterval(-86400 * 10),
                changedDate: Date().addingTimeInterval(-86400 * 2),
                dueDate: nil,
                areaPath: "MyProject\\Frontend",
                iterationPath: "MyProject\\Sprint 1",
                storyPoints: 3.0,
                originalEstimate: 12.0,
                remainingWork: 0.0,
                completedWork: 12.0
            )
        ),
        WorkItem(
            id: 1003,
            url: "https://dev.azure.com/myorg/_apis/wit/workItems/1003",
            revision: 1,
            fields: WorkItemFields(
                title: "Fix performance issue in data loading",
                description: "Optimize database queries to improve page load times.",
                state: "New",
                assignedTo: nil,
                tags: "performance;backend;bug",
                priority: 1,
                workItemType: "Bug",
                createdDate: Date().addingTimeInterval(-86400 * 2),
                changedDate: Date().addingTimeInterval(-86400 * 2),
                dueDate: Date().addingTimeInterval(86400),
                areaPath: "MyProject\\Backend",
                iterationPath: "MyProject\\Sprint 2",
                storyPoints: nil,
                originalEstimate: 8.0,
                remainingWork: 8.0,
                completedWork: 0.0
            )
        )
    ]
}

extension TeamMember {
    /// Create mock team members for development and testing
    static let mockMembers: [TeamMember] = [
        TeamMember(
            identity: TeamMemberIdentity(
                id: "12345678-1234-1234-1234-123456789012",
                displayName: "John Doe",
                uniqueName: "john.doe@company.com",
                url: "https://dev.azure.com/myorg/_apis/identities/12345678-1234-1234-1234-123456789012",
                imageUrl: nil
            )
        ),
        TeamMember(
            identity: TeamMemberIdentity(
                id: "87654321-4321-4321-4321-210987654321",
                displayName: "Jane Smith",
                uniqueName: "jane.smith@company.com",
                url: "https://dev.azure.com/myorg/_apis/identities/87654321-4321-4321-4321-210987654321",
                imageUrl: nil
            )
        ),
        TeamMember(
            identity: TeamMemberIdentity(
                id: "11111111-2222-3333-4444-555555555555",
                displayName: "Alex Johnson",
                uniqueName: "alex.johnson@company.com",
                url: "https://dev.azure.com/myorg/_apis/identities/11111111-2222-3333-4444-555555555555",
                imageUrl: nil
            )
        )
    ]
}
