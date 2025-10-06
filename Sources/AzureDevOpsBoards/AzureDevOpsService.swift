import Foundation

/// Service for interacting with Azure DevOps APIs
final class AzureDevOpsService: @unchecked Sendable {
    private let configuration: AzureDevOpsConfiguration
    
    init(configuration: AzureDevOpsConfiguration) {
        self.configuration = configuration
    }
    
    // MARK: - Work Items
    
    /// Fetch work items using WIQL query
    func fetchWorkItems() async throws -> [WorkItem] {
        let url = URL(string: "\(configuration.queriesApiUrl)?api-version=7.0")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Add authorization header
        if let token = configuration.personalAccessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        // WIQL query to get work items
        let wiqlQuery = """
        {
            "query": "SELECT [System.Id], [System.Title], [System.WorkItemType], [System.State], [System.AssignedTo], [Microsoft.VSTS.Scheduling.DueDate], [System.Description], [System.AreaPath], [System.IterationPath] FROM WorkItems WHERE [System.TeamProject] = '\(configuration.project)' ORDER BY [System.ChangedDate] DESC"
        }
        """
        
        request.httpBody = wiqlQuery.data(using: .utf8)
        
        print("🔍 Making WIQL query to: \(url)")
        print("📝 Query: \(wiqlQuery)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("📊 WIQL Response status: \(httpResponse.statusCode)")
        }
        
        print("🔍 WIQL Response data: \(String(data: data, encoding: .utf8) ?? "Unable to decode")")
        
        // Check if we have an error response first
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
            throw NSError(domain: "AzureDevOpsService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(httpResponse.statusCode): \(String(data: data, encoding: .utf8) ?? "Unknown error")"])
        }
        
        // Parse WIQL response to get work item IDs
        struct WIQLResponse: Codable {
            let workItems: [WorkItemReference]
        }
        
        struct WorkItemReference: Codable {
            let id: Int
        }
        
        let wiqlResponse: WIQLResponse
        do {
            wiqlResponse = try JSONDecoder().decode(WIQLResponse.self, from: data)
        } catch {
            print("❌ Failed to decode WIQL response: \(error)")
            print("📄 Raw response: \(String(data: data, encoding: .utf8) ?? "Unable to decode")")
            throw error
        }
        
        // If no work items found, return empty array
        if wiqlResponse.workItems.isEmpty {
            print("ℹ️ No work items found in query")
            return []
        }
        
        // Fetch detailed work item data
        let ids = wiqlResponse.workItems.map { String($0.id) }
        
        if ids.isEmpty {
            print("ℹ️ No work items found in query")
            return []
        }
        
        print("📊 Found \(ids.count) work items, fetching details...")
        
        // Azure DevOps limits work item batch requests to 200 items
        let batchSize = 200
        var allWorkItems: [WorkItem] = []
        
        // Split IDs into chunks of batch size
        let chunks = stride(from: 0, to: ids.count, by: batchSize).map {
            Array(ids[$0..<Swift.min($0 + batchSize, ids.count)])
        }
        
        for (index, chunk) in chunks.enumerated() {
            print("📦 Fetching batch \(index + 1)/\(chunks.count) (\(chunk.count) items)")
            
            let idsString = chunk.joined(separator: ",")
            let detailUrl = URL(string: "\(configuration.workItemsApiUrl)?ids=\(idsString)&$expand=fields&api-version=7.0")!
            var detailRequest = URLRequest(url: detailUrl)
            detailRequest.httpMethod = "GET"
            
            if let token = configuration.personalAccessToken {
                detailRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            
            print("🔍 Fetching work item details: \(detailUrl)")
            
            let (detailData, detailResponse) = try await URLSession.shared.data(for: detailRequest)
            
            if let httpResponse = detailResponse as? HTTPURLResponse {
                print("📊 Detail Response status: \(httpResponse.statusCode)")
                if httpResponse.statusCode != 200 {
                    print("❌ Detail request failed with status \(httpResponse.statusCode)")
                    print("📄 Detail error response: \(String(data: detailData, encoding: .utf8) ?? "Unable to decode")")
                    throw NSError(domain: "AzureDevOpsService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "Detail request failed with HTTP \(httpResponse.statusCode)"])
                }
            }
            
            // Parse work item details for this batch
            let batchWorkItems = try parseWorkItemDetails(from: detailData)
            allWorkItems.append(contentsOf: batchWorkItems)
        }
        
        print("✅ Successfully fetched \(allWorkItems.count) work items")
        return allWorkItems
    }
    
    // Helper method to parse work item details from API response
    private func parseWorkItemDetails(from data: Data) throws -> [WorkItem] {
        // Parse work item details
        struct APIWorkItemsResponse: Codable {
            let value: [WorkItemDetail]
        }
        
        struct WorkItemDetail: Codable {
            let id: Int
            let rev: Int?
            let revision: Int?
            let url: String?
            let webUrl: String?
            let fields: WorkItemFields
            
            enum CodingKeys: String, CodingKey {
                case id
                case rev
                case revision
                case url
                case webUrl
                case fields
            }
        }
        
        struct WorkItemFields: Codable {
            let title: String?
            let workItemType: String?
            let state: String?
            let assignedTo: AssignedToField?
            let dueDate: String?
            let description: String?
            let areaPath: String?
            let iterationPath: String?
            
            enum CodingKeys: String, CodingKey {
                case title = "System.Title"
                case workItemType = "System.WorkItemType"
                case state = "System.State"
                case assignedTo = "System.AssignedTo"
                case dueDate = "Microsoft.VSTS.Scheduling.DueDate"
                case description = "System.Description"
                case areaPath = "System.AreaPath"
                case iterationPath = "System.IterationPath"
            }
        }
        
        struct AssignedToField: Codable {
            let displayName: String?
            let uniqueName: String?
        }
        
        print("🔍 Parsing work item details response...")
        
        let workItemsResponse: APIWorkItemsResponse
        do {
            workItemsResponse = try JSONDecoder().decode(APIWorkItemsResponse.self, from: data)
        } catch {
            print("❌ Failed to decode work items detail response: \(error)")
            print("📄 Raw detail response: \(String(data: data, encoding: .utf8) ?? "Unable to decode")")
            throw error
        }
        
        print("✅ Successfully decoded WorkItemsResponse with \(workItemsResponse.value.count) items")
        
        // Convert to WorkItem models
        let dateFormatter = ISO8601DateFormatter()
        
        let workItems: [WorkItem] = workItemsResponse.value.map { detail in
            // Create the AssignedUser object if we have assignment data
            let assignedTo: AssignedUser?
            if let assignedToField = detail.fields.assignedTo {
                assignedTo = AssignedUser(
                    displayName: assignedToField.displayName ?? "Unknown",
                    uniqueName: assignedToField.uniqueName ?? "",
                    url: nil,
                    imageUrl: nil
                )
            } else {
                assignedTo = nil
            }
            
            // Parse the due date if available
            let dueDate: Date? = detail.fields.dueDate.flatMap { dateFormatter.date(from: $0) }
            
            // Create the global WorkItemFields (not the local API struct) using the service response data
            let workItemFields = AzureDevOpsBoards.WorkItemFields(
                title: detail.fields.title ?? "Untitled",
                description: detail.fields.description,
                state: detail.fields.state ?? "Unknown",
                assignedTo: assignedTo,
                tags: nil as String?,
                priority: nil as Int?,
                workItemType: detail.fields.workItemType ?? "Unknown",
                createdDate: Date(),
                changedDate: Date(),
                dueDate: dueDate,
                areaPath: detail.fields.areaPath,
                iterationPath: detail.fields.iterationPath,
                storyPoints: nil as Double?,
                originalEstimate: nil as Double?,
                remainingWork: nil as Double?,
                completedWork: nil as Double?
            )
            
            return WorkItem(
                id: detail.id,
                url: detail.url ?? "", 
                revision: detail.revision ?? detail.rev ?? 1,
                fields: workItemFields
            )
        }
        
        return workItems
    }
    
    /// Update a work item
    func updateWorkItem(_ workItem: WorkItem, operations: [PatchOperation]) async throws -> WorkItem {
        let url = URL(string: "\(configuration.workItemsApiUrl)/\(workItem.id)?api-version=7.0")!
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json-patch+json", forHTTPHeaderField: "Content-Type")
        
        if let token = configuration.personalAccessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(operations)
        
        print("🔄 Updating work item \(workItem.id)")
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("📊 Update Response status: \(httpResponse.statusCode)")
        }
        
        // For now, return the original work item
        // In a full implementation, you'd parse the response and return the updated item
        return workItem
    }
    
    // MARK: - Board Configuration
    
    /// List available boards for a team
    func listBoards() async throws -> [String] {
        // Try multiple team name variations
        let teamNamesToTry = [
            configuration.team,
            configuration.project + " Team",
            configuration.project
        ].compactMap { $0 }
        
        for teamName in teamNamesToTry {
            let urlString = "\(configuration.baseUrl)/\(configuration.organization)/\(configuration.project)/\(teamName)/_apis/work/boards?api-version=7.0"
            
            guard let url = URL(string: urlString) else {
                continue
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            
            if let token = configuration.personalAccessToken {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            
            print("🔍 Trying to list boards with team: '\(teamName)' from: \(url)")
            
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                
                if let httpResponse = response as? HTTPURLResponse {
                    print("📊 Boards List Response status: \(httpResponse.statusCode)")
                    if httpResponse.statusCode == 200 {
                        struct BoardsListResponse: Codable {
                            let value: [BoardInfo]
                        }
                        
                        struct BoardInfo: Codable {
                            let id: String
                            let name: String
                            let url: String
                        }
                        
                        let boardsResponse = try JSONDecoder().decode(BoardsListResponse.self, from: data)
                        let boardNames = boardsResponse.value.map { $0.name }
                        
                        print("✅ Found \(boardNames.count) boards with team '\(teamName)': \(boardNames)")
                        return boardNames
                    } else {
                        print("❌ Boards list request failed with status \(httpResponse.statusCode): \(String(data: data, encoding: .utf8) ?? "Unknown error")")
                    }
                }
            } catch {
                print("❌ Error listing boards with team '\(teamName)': \(error)")
            }
        }
        
        // All team name attempts failed
        throw NSError(domain: "AzureDevOpsService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to list boards with any team name variant"])
    }
    
    /// Fetch board columns configuration
    func fetchBoardColumns(boardName: String) async throws -> [BoardColumn] {
        // Azure DevOps API endpoint for board columns
        // https://dev.azure.com/{organization}/{project}/{team}/_apis/work/boards/{board}/columns
        // Try multiple team name variations
        let teamNamesToTry = [
            configuration.team,
            configuration.project + " Team",
            configuration.project
        ].compactMap { $0 }
        
        let encodedBoardName = boardName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? boardName
        
        for teamName in teamNamesToTry {
            let urlString = "\(configuration.baseUrl)/\(configuration.organization)/\(configuration.project)/\(teamName)/_apis/work/boards/\(encodedBoardName)/columns?api-version=7.0"
            
            guard let url = URL(string: urlString) else {
                continue
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            
            if let token = configuration.personalAccessToken {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            
            print("🔍 Fetching board '\(boardName)' columns with team '\(teamName)' from: \(url)")
            
                do {
                    let (data, response) = try await URLSession.shared.data(for: request)
                    
                    if let httpResponse = response as? HTTPURLResponse {
                        print("📊 Board Columns Response status: \(httpResponse.statusCode)")
                        if httpResponse.statusCode != 200 {
                            print("❌ Board columns request failed: \(String(data: data, encoding: .utf8) ?? "Unknown error")")
                            continue // Try next team name
                        }
                    }
                
                    // Success! Decode the response
                    struct BoardColumnsResponse: Codable {
                        let value: [BoardColumnResponse]
                    }
                    
                    struct BoardColumnResponse: Codable {
                        let id: String
                        let name: String
                        let order: Int?
                        let itemLimit: Int?
                        let stateMappings: [String: String]?
                        let columnType: String?
                        
                        enum CodingKeys: String, CodingKey {
                            case id, name, order, itemLimit, stateMappings, columnType
                        }
                    }
                    
                    // Debug: log raw response
                    if let jsonString = String(data: data, encoding: .utf8) {
                        print("📋 Raw board columns response: \(jsonString)")
                    }
                    
                    let columnsResponse = try JSONDecoder().decode(BoardColumnsResponse.self, from: data)
                    
                    let boardColumns = columnsResponse.value.map { column in
                        let states = column.stateMappings?.keys.map { String($0) } ?? []
                        print("📌 Column '\(column.name)' order=\(column.order ?? -1) has state mappings: \(column.stateMappings ?? [:])")
                        return BoardColumn(
                            id: column.id,
                            name: column.name,
                            order: column.order,
                            itemLimit: column.itemLimit,
                            states: states,
                            stateMappings: column.stateMappings,
                            columnType: column.columnType
                        )
                    }.sorted { ($0.order ?? Int.max) < ($1.order ?? Int.max) }
                    
                    print("✅ Successfully fetched \(boardColumns.count) board columns with team '\(teamName)' in order: \(boardColumns.map { $0.name })")
                    return boardColumns
                } catch {
                    print("❌ Error fetching board columns with team '\(teamName)': \(error)")
                }
            }
        
        // All team name attempts failed
        throw NSError(domain: "AzureDevOpsService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to fetch board columns with any team name variant"])
    }
    
    // MARK: - Team Members
    
    /// Fetch team members
    func fetchTeamMembers() async throws -> [TeamMember] {
        let url = URL(string: "\(configuration.teamMembersApiUrl)?api-version=7.0")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        if let token = configuration.personalAccessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        print("🔍 Fetching team members from: \(url)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("📊 Team Members Response status: \(httpResponse.statusCode)")
        }
        
        // Parse team members response
        struct TeamMembersResponse: Codable {
            let value: [TeamMemberResponse]
        }
        
        struct TeamMemberResponse: Codable {
            let identity: TeamMemberIdentity
        }
        
        let teamMembersResponse = try JSONDecoder().decode(TeamMembersResponse.self, from: data)
        
        let teamMembers = teamMembersResponse.value.map { memberResponse in
            TeamMember(identity: memberResponse.identity)
        }
        
        print("✅ Successfully fetched \(teamMembers.count) team members")
        return teamMembers
    }
    
    /// Fetch available area paths for the project
    /// GET https://dev.azure.com/{organization}/{project}/_apis/wit/classificationnodes/areas?$depth=10&api-version=7.0
    func fetchAreaPaths() async throws -> [String] {
        let urlString = "\(configuration.baseUrl)/\(configuration.organization)/\(configuration.project)/_apis/wit/classificationnodes/areas?$depth=10&api-version=\(configuration.apiVersion)"
        
        guard let url = URL(string: urlString) else {
            throw NSError(domain: "Invalid URL", code: 0, userInfo: nil)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        if let token = configuration.personalAccessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        print("🔍 Fetching area paths from: \(url)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("📊 Area Paths Response status: \(httpResponse.statusCode)")
            if httpResponse.statusCode != 200 {
                throw NSError(domain: "Area paths request failed: \(httpResponse.statusCode)", code: httpResponse.statusCode, userInfo: nil)
            }
        }
        
        struct ClassificationNode: Codable {
            let id: Int?
            let identifier: String?
            let name: String
            let structureType: String?
            let hasChildren: Bool?
            let children: [ClassificationNode]?
            let path: String?
        }
        
        let node = try JSONDecoder().decode(ClassificationNode.self, from: data)
        
        var paths: [String] = []
        
        func extractPaths(from node: ClassificationNode, parentPath: String = "") {
            let currentPath = parentPath.isEmpty ? node.name : "\(parentPath)\\\(node.name)"
            paths.append(currentPath)
            
            if let children = node.children {
                for child in children {
                    extractPaths(from: child, parentPath: currentPath)
                }
            }
        }
        
        extractPaths(from: node)
        
        print("✅ Successfully fetched \(paths.count) area paths")
        return paths.sorted()
    }
    
    /// Fetch available iteration paths for the project
    /// GET https://dev.azure.com/{organization}/{project}/_apis/wit/classificationnodes/iterations?$depth=10&api-version=7.0
    func fetchIterationPaths() async throws -> [String] {
        let urlString = "\(configuration.baseUrl)/\(configuration.organization)/\(configuration.project)/_apis/wit/classificationnodes/iterations?$depth=10&api-version=\(configuration.apiVersion)"
        
        guard let url = URL(string: urlString) else {
            throw NSError(domain: "Invalid URL", code: 0, userInfo: nil)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        if let token = configuration.personalAccessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        print("🔍 Fetching iteration paths from: \(url)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse {
            print("📊 Iteration Paths Response status: \(httpResponse.statusCode)")
            if httpResponse.statusCode != 200 {
                throw NSError(domain: "Iteration paths request failed: \(httpResponse.statusCode)", code: httpResponse.statusCode, userInfo: nil)
            }
        }
        
        struct ClassificationNode: Codable {
            let id: Int?
            let identifier: String?
            let name: String
            let structureType: String?
            let hasChildren: Bool?
            let children: [ClassificationNode]?
            let path: String?
        }
        
        let node = try JSONDecoder().decode(ClassificationNode.self, from: data)
        
        var paths: [String] = []
        
        func extractPaths(from node: ClassificationNode, parentPath: String = "") {
            let currentPath = parentPath.isEmpty ? node.name : "\(parentPath)\\\(node.name)"
            paths.append(currentPath)
            
            if let children = node.children {
                for child in children {
                    extractPaths(from: child, parentPath: currentPath)
                }
            }
        }
        
        extractPaths(from: node)
        
        print("✅ Successfully fetched \(paths.count) iteration paths")
        return paths.sorted()
    }
}

// MARK: - Patch Operation for Updates

struct PatchOperation: Codable {
    let op: String
    let path: String
    let value: String
    
    init(operation: String, path: String, value: String) {
        self.op = operation
        self.path = path
        self.value = value
    }
}