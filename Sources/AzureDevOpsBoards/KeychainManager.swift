import Foundation
import Security
import LocalAuthentication

/// Manages secure storage and retrieval of credentials using the macOS Keychain
final class KeychainManager: @unchecked Sendable {
    
    // MARK: - Constants
    
    private struct Constants {
        static let service = "AzureDevOpsBoards"
        static let accessGroup = "azure-devops-boards"
    }
    
    // MARK: - Error Types
    
    enum KeychainError: Error, LocalizedError {
        case duplicateItem
        case itemNotFound
        case invalidData
        case unexpectedStatus(OSStatus)
        case authenticationFailed
        
        var errorDescription: String? {
            switch self {
            case .duplicateItem:
                return "Item already exists in keychain"
            case .itemNotFound:
                return "Item not found in keychain"
            case .invalidData:
                return "Invalid data format"
            case .unexpectedStatus(let status):
                return "Keychain operation failed with status: \(status)"
            case .authenticationFailed:
                return "Authentication failed"
            }
        }
    }
    
    // MARK: - Singleton
    
    static let shared = KeychainManager()
    private init() {}
    
    // MARK: - Public Methods
    
    /// Store a Personal Access Token for the given organization
    func storePersonalAccessToken(_ token: String, for organization: String) throws {
        let account = "PAT_\(organization)"
        try storeCredential(token, account: account, label: "Azure DevOps PAT for \(organization)")
    }
    
    /// Retrieve a Personal Access Token for the given organization
    func getPersonalAccessToken(for organization: String) throws -> String {
        let account = "PAT_\(organization)"
        return try getCredential(account: account)
    }
    
    /// Store Azure DevOps credentials (username/password)
    func storeCredentials(username: String, password: String, for organization: String) throws {
        let account = "CREDS_\(organization)_\(username)"
        let credential = "\(username):\(password)"
        try storeCredential(credential, account: account, label: "Azure DevOps credentials for \(username)")
    }
    
    /// Retrieve Azure DevOps credentials for the given organization and username
    func getCredentials(for organization: String, username: String) throws -> (username: String, password: String) {
        let account = "CREDS_\(organization)_\(username)"
        let credential = try getCredential(account: account)
        
        let components = credential.components(separatedBy: ":")
        guard components.count >= 2 else {
            throw KeychainError.invalidData
        }
        
        return (username: components[0], password: components.dropFirst().joined(separator: ":"))
    }
    
    /// Store the last used organization
    func storeLastOrganization(_ organization: String) throws {
        try storeCredential(organization, account: "LastOrganization", label: "Last used Azure DevOps organization")
    }
    
    /// Retrieve the last used organization
    func getLastOrganization() throws -> String {
        return try getCredential(account: "LastOrganization")
    }
    
    /// Store the current user identity for an organization
    func storeUserIdentity(_ identity: String, for organization: String) throws {
        let account = "USER_\(organization)"
        try storeCredential(identity, account: account, label: "Current user for \(organization)")
    }
    
    /// Retrieve the current user identity for an organization
    func getUserIdentity(for organization: String) throws -> String {
        let account = "USER_\(organization)"
        return try getCredential(account: account)
    }
    
    /// Delete all stored credentials for an organization
    func deleteCredentials(for organization: String) throws {
        // Delete PAT
        try? deleteCredential(account: "PAT_\(organization)")
        
        // Delete user identity
        try? deleteCredential(account: "USER_\(organization)")
        
        // Delete any stored username/password combinations
        // Note: This is a best-effort cleanup since we don't know all usernames
        print("🧹 Cleaned up credentials for organization: \(organization)")
    }
    
    /// Check if credentials exist for an organization
    func hasCredentials(for organization: String) -> Bool {
        do {
            _ = try getPersonalAccessToken(for: organization)
            return true
        } catch {
            return false
        }
    }
    
    /// List all organizations with stored credentials
    func getStoredOrganizations() -> [String] {
        var organizations: [String] = []
        
        // Query for all PAT entries
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        if status == errSecSuccess,
           let items = result as? [[String: Any]] {
            
            for item in items {
                if let account = item[kSecAttrAccount as String] as? String,
                   account.hasPrefix("PAT_") {
                    let organization = String(account.dropFirst(4)) // Remove "PAT_" prefix
                    organizations.append(organization)
                }
            }
        }
        
        return organizations.sorted()
    }
    
    // MARK: - Private Methods
    
    /// Store a credential in the keychain
    private func storeCredential(_ credential: String, account: String, label: String) throws {
        guard let data = credential.data(using: .utf8) else {
            throw KeychainError.invalidData
        }
        
        // First, try to update existing item
        let updateQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account
        ]
        
        let updateAttributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrLabel as String: label,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        
        let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttributes as CFDictionary)
        
        if updateStatus == errSecSuccess {
            print("🔒 Updated keychain item: \(label)")
            return
        }
        
        // If update failed, try to add new item
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account,
            kSecAttrLabel as String: label,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        
        switch addStatus {
        case errSecSuccess:
            print("🔒 Added keychain item: \(label)")
        case errSecDuplicateItem:
            throw KeychainError.duplicateItem
        default:
            throw KeychainError.unexpectedStatus(addStatus)
        }
    }
    
    /// Retrieve a credential from the keychain
    private func getCredential(account: String) throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        switch status {
        case errSecSuccess:
            guard let data = result as? Data,
                  let credential = String(data: data, encoding: .utf8) else {
                throw KeychainError.invalidData
            }
            return credential
            
        case errSecItemNotFound:
            throw KeychainError.itemNotFound
            
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }
    
    /// Delete a credential from the keychain
    private func deleteCredential(account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        
        switch status {
        case errSecSuccess:
            print("🗑️ Deleted keychain item: \(account)")
            
        case errSecItemNotFound:
            // Item doesn't exist, which is fine
            break
            
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }
    
    /// Check if biometric authentication is available
    func isBiometricAuthenticationAvailable() -> Bool {
        let context = LAContext()
        var error: NSError?
        
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }
    
    /// Require biometric authentication before accessing sensitive data
    func authenticateWithBiometrics() async throws {
        let context = LAContext()
        context.localizedReason = "Access your Azure DevOps credentials"
        
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Authenticate to access Azure DevOps credentials"
            )
            
            if !success {
                throw KeychainError.authenticationFailed
            }
        } catch {
            throw KeychainError.authenticationFailed
        }
    }
}

// MARK: - Convenience Extensions

extension KeychainManager {
    /// Store configuration securely
    func storeConfiguration(_ config: AzureDevOpsConfiguration) throws {
        if !config.organization.isEmpty {
            try storeLastOrganization(config.organization)
        }
        
        if let token = config.personalAccessToken, !token.isEmpty {
            try storePersonalAccessToken(token, for: config.organization)
        }
    }
    
    /// Load configuration from keychain
    func loadConfiguration(for organization: String) -> AzureDevOpsConfiguration? {
        do {
            let token = try getPersonalAccessToken(for: organization)
            var config = AzureDevOpsConfiguration()
            config.organization = organization
            config.personalAccessToken = token
            return config
        } catch {
            print("⚠️ Failed to load configuration for \(organization): \(error)")
            return nil
        }
    }
    
    /// Get the most recent organization with stored credentials
    func getMostRecentOrganization() -> String? {
        // First try to get the explicitly stored last organization
        if let lastOrg = try? getLastOrganization() {
            return lastOrg
        }
        
        // Fallback to the first available organization
        let organizations = getStoredOrganizations()
        return organizations.first
    }
}

// MARK: - Debug Helpers

#if DEBUG
extension KeychainManager {
    /// Clear all stored credentials (DEBUG ONLY)
    func clearAllCredentials() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        
        switch status {
        case errSecSuccess, errSecItemNotFound:
            print("🧹 Cleared all Azure DevOps credentials")
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }
    
    /// List all stored keychain items for debugging
    func debugListAllItems() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        if status == errSecSuccess,
           let items = result as? [[String: Any]] {
            
            print("🔍 Keychain items for \(Constants.service):")
            for item in items {
                let account = item[kSecAttrAccount as String] as? String ?? "Unknown"
                let label = item[kSecAttrLabel as String] as? String ?? "No label"
                print("  - Account: \(account), Label: \(label)")
            }
        } else {
            print("🔍 No keychain items found or error: \(status)")
        }
    }
}
#endif
