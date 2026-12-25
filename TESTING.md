# Testing Azure DevOps Boards Swift App with Microsoft Entra SSO

## 🎯 **Enterprise SSO Only - No Personal Access Tokens**

### **Configure Your Organization**
Set your organization and project before the first run:

```bash
az devops configure --defaults organization=<organization-url> project=<project>
```

Or enter them in the app's Settings window (Command-Comma), which takes precedence over these defaults.

### 🔐 **Microsoft Entra Platform SSO Authentication**

#### **✅ Seamless Enterprise Authentication**
This app uses **Microsoft Entra Platform SSO** exclusively for secure, invisible sign-ins:

- ✅ **No Personal Access Tokens** - Enterprise security only
- ✅ **Platform SSO Integration** - Leverages macOS Keychain and work account
- ✅ **Automatic Token Refresh** - No user interaction required
- ✅ **Conditional Access Compliance** - Works with enterprise policies
- ✅ **Invisible Sign-ins** - After first authentication, subsequent access is seamless

#### **🚀 First-Time Setup**

1. **Open the app in Xcode:**
   ```bash
   cd azdevboards-swift-app
   open Package.swift
   ```

2. **Set target to macOS and run** ▶️

3. **On first launch:**
   - Click **"Sign in with Microsoft"**
   - You'll be redirected to Microsoft sign-in
   - Use your **work account** (the one with access to `your-organization`)
   - Grant permissions to Azure DevOps
   - **That's it!** Future launches will be automatic

#### **🔄 Subsequent Usage**
- App automatically signs you in using Platform SSO
- No user interaction required
- Tokens refresh automatically in the background
- Seamless experience every time

### 🛡️ **Security Features**

#### **Enterprise-Grade Security**
- **No stored credentials** - Platform SSO handles everything
- **OAuth 2.0 tokens** - Industry standard authentication
- **Automatic expiration** - Tokens refresh seamlessly
- **Conditional Access** - Respects your organization's policies
- **Device compliance** - Integrates with macOS security

#### **Privacy & Compliance**
- **No token storage** - Everything handled by macOS Keychain
- **Audit trail** - All access logged through Entra ID
- **MFA support** - Works with multi-factor authentication
- **Device trust** - Leverages macOS device certificates

### 🧪 **Testing Features**

#### **Work Item Management**
- ✅ View all work items in your project
- ✅ Filter by assignee, state, or type
- ✅ Create new work items
- ✅ Update existing work items
- ✅ Search work items

#### **Supported Work Item Types**
- **User Story** - User requirements and features
- **Task** - Implementation work  
- **Bug** - Issues and defects
- **Feature** - High-level capabilities
- **Epic** - Large initiatives

#### **Work Item States**
- **New** - Just created
- **Active** - In progress
- **Resolved** - Completed but not verified
- **Closed** - Completed and verified
- **Done** - Final completion state

### 🔧 **Development Testing**

#### **API Endpoints Tested**
- `GET /_apis/wit/workitems` - Fetch work items
- `POST /_apis/wit/workitems/$Bug` - Create bug
- `POST /_apis/wit/workitems/$Task` - Create task
- `PATCH /_apis/wit/workitems/{id}` - Update work item
- `POST /_apis/wit/wiql` - Query work items with WIQL

#### **Sample WIQL Queries**
```sql
-- All work items in your project
SELECT [System.Id], [System.Title], [System.State] 
FROM workitems 
WHERE [System.TeamProject] = 'YourProject'
ORDER BY [System.ChangedDate] DESC

-- Work items assigned to you
SELECT [System.Id], [System.Title], [System.AssignedTo]
FROM workitems 
WHERE [System.TeamProject] = 'YourProject' 
AND [System.AssignedTo] = @Me

-- Active bugs
SELECT [System.Id], [System.Title] 
FROM workitems 
WHERE [System.TeamProject] = 'YourProject'
AND [System.WorkItemType] = 'Bug'
AND [System.State] = 'Active'
```

### 📱 **Running the App**

#### **Command Line (Basic)**
```bash
cd azdevboards-swift-app
swift run
```

#### **Full SwiftUI Interface (Recommended)**
```bash
cd azdevboards-swift-app
open Package.swift
```
- Opens in Xcode
- Set target to **macOS** 
- Click **Run** ▶️
- Beautiful native macOS interface with full SSO integration

### 🛠 **Troubleshooting**

#### **Common Issues**

1. **"Sign-in required" on first launch**
   - ✅ This is expected - click "Sign in with Microsoft"
   - Use your work account with access to your project

2. **"Access Denied" Error**
   - Verify you have access to: your project in the Azure DevOps web portal
   - Check with your IT admin about Azure DevOps permissions
   - Ensure your account is in the correct organization

3. **Authentication Popup Issues**
   - Check macOS system preferences for browser permissions
   - Verify default browser is set correctly
   - Try signing out and back in

4. **Network/Firewall Issues**
   - Check corporate firewall allows Entra ID endpoints
   - Verify internet connectivity
   - Check VPN if required for access

#### **Debug Information**
```bash
# Enable verbose logging
swift run --verbose

# Check authentication status
# Look for console messages starting with 🔐, ✅, ❌
```

### � **Platform SSO Benefits**

#### **For Users:**
- 🎯 **One-click access** - No passwords or tokens to remember
- 🔒 **Secure by default** - Enterprise security policies enforced
- ⚡ **Fast launch** - Invisible authentication after first setup
- 🔄 **Always current** - Automatic token refresh

#### **For IT/Security:**
- 👀 **Full audit trail** - All access logged in Entra ID
- 🛡️ **Policy enforcement** - Conditional Access rules apply
- 🔐 **No credential storage** - Nothing to compromise locally
- 📱 **Device compliance** - Integrates with device management

### 🔗 **Enterprise Integration**

- **Entra ID Integration**: Full integration with your organization's identity provider
- **Conditional Access**: Respects MFA, device compliance, and location policies  
- **Audit Logging**: All access attempts logged for compliance
- **Token Management**: Automatic refresh without user intervention

---

## 🎉 Ready for Enterprise Testing!

The app now provides true **enterprise-grade authentication** with Microsoft Entra Platform SSO. No Personal Access Tokens, no stored credentials - just seamless, secure access to your Azure DevOps data.

**Start Testing:** Just open in Xcode and run! 🚀
