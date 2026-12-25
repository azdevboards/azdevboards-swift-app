import Foundation
import Security

/// Manages Azure DevOps authentication using Platform SSO tokens and Azure CLI only
/// NO PAT TOKENS - ONLY MODERN AUTHENTICATION
@MainActor
class AuthenticationManager: ObservableObject {
    @Published var isAuthenticated = false
    /// True until the first sign-in attempt finishes, and during later ones
    @Published var isAuthenticating = true
    @Published var userEmail: String?
    @Published var authToken: String?
    @Published var errorMessage: String?
    @Published var currentOrganization: String?
    @Published var currentProject: String?
    
    func authenticate() async {
        errorMessage = nil
        isAuthenticating = true
        defer { isAuthenticating = false }
        
        // First try Platform SSO tokens
        if let ssoToken = await tryPlatformSSO() {
            await validateToken(ssoToken, source: "Platform SSO")
            return
        }
        
        // Fallback to Azure CLI ONLY - NO PAT
        if let cliToken = await tryAzureCLI() {
            await validateToken(cliToken, source: "Azure CLI")
            return
        }
        
        await MainActor.run {
            self.errorMessage = "Authentication failed: Please use 'az login && az devops configure'"
        }
    }
    
    private func tryPlatformSSO() async -> String? {
        // Platform SSO authentication would go here
        // For now, return nil to focus on Azure CLI
        return nil
    }
    
    private func tryAzureCLI() async -> String? {
        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/az")
            process.arguments = ["account", "get-access-token", "--resource", "499b84ac-1321-427f-aa17-267ca6975798", "--query", "accessToken", "--output", "tsv"]
            
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            
            do {
                try process.run()
                process.waitUntilExit()
                
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let token = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !token.isEmpty && process.terminationStatus == 0 {
                    continuation.resume(returning: token)
                } else {
                    continuation.resume(returning: nil)
                }
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }
    
    private func validateToken(_ token: String, source: String) async {
        // Try to get organization/project from Azure CLI config
        let (org, project) = await getAzureDevOpsConfig()
        
        print("🔍 Organization: \(org)")
        print("🔍 Project: \(project)")
        print("🔍 Token length: \(token.count)")
        
        guard !org.isEmpty, !project.isEmpty else {
            self.errorMessage = "No organization or project set. Enter them in Settings (Command-Comma), or run: az devops configure --defaults organization=<organization-url> project=<project>"
            self.isAuthenticated = false
            return
        }
        
        let url = URL(string: "https://dev.azure.com/\(org)/_apis/projects")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                print("🔍 HTTP Status: \(httpResponse.statusCode)")
                if httpResponse.statusCode == 200 {
                    // Try to extract user info
                    await extractUserInfo(token: token)
                    
                    self.authToken = token
                    self.isAuthenticated = true
                    self.currentOrganization = org
                    self.currentProject = project
                    self.errorMessage = nil
                    
                    Swift.print("✅ Successfully authenticated with \(source)")
                    
                } else {
                    self.errorMessage = "Invalid token from \(source) or access denied (HTTP \(httpResponse.statusCode))"
                    self.isAuthenticated = false
                }
            }
        } catch {
            self.errorMessage = "Authentication failed with \(source): \(error.localizedDescription)"
            self.isAuthenticated = false
        }
    }
    
    private func getAzureDevOpsConfig() async -> (String, String) {
        // Get organization and project from Azure CLI - simplify the parsing
        let orgOutput = await executeCommand("PATH=\"$PATH:/opt/homebrew/bin:/usr/local/bin\" az devops configure --list") ?? ""
        print("🔍 Raw config output: \(orgOutput)")
        
        // Parse organization from the output
        var org = ""
        var project = ""
        
        // Try to extract from the output
        let lines = orgOutput.components(separatedBy: .newlines)
        for line in lines {
            if line.contains("organization") && line.contains("=") {
                let parts = line.components(separatedBy: "=")
                if parts.count > 1 {
                    let orgUrl = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    // The organization name is the last path component of its URL
                    if let url = URL(string: orgUrl) {
                        org = url.lastPathComponent
                    }
                }
            }
            if line.contains("project") && line.contains("=") {
                let parts = line.components(separatedBy: "=")
                if parts.count > 1 {
                    project = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
        
        // Values entered in Settings take precedence over the CLI defaults
        let preferences = ConfigurationManager().preferences
        if let saved = preferences.lastOrganization, !saved.isEmpty { org = saved }
        if let saved = preferences.lastProject, !saved.isEmpty { project = saved }
        
        return (org, project)
    }
    
    private func executeCommand(_ command: String) async -> String? {
        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-c", command]
            
            let pipe = Pipe()
            process.standardOutput = pipe
            
            do {
                try process.run()
                process.waitUntilExit()
                
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8)
                continuation.resume(returning: output)
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }
    
    private func extractUserInfo(token: String) async {
        let url = URL(string: "https://app.vssps.visualstudio.com/_apis/profile/profiles/me")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let emailAddress = json["emailAddress"] as? String {
                await MainActor.run {
                    self.userEmail = emailAddress
                }
            }
        } catch {
            Swift.print("Failed to extract user info: \(error)")
        }
    }
    
    func signOut() {
        isAuthenticated = false
        authToken = nil
        userEmail = nil
        currentOrganization = nil
        currentProject = nil
        errorMessage = nil
    }
}
