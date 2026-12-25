import SwiftUI

extension Notification.Name {
    /// Posted after the organization or project is saved in Settings
    static let connectionSettingsChanged = Notification.Name("connectionSettingsChanged")
}

/// Settings window: which organization and project to connect to
struct SettingsView: View {
    @State private var organization = ""
    @State private var project = ""

    var body: some View {
        Form {
            TextField("Organization:", text: $organization, prompt: Text("Name or organization URL"))
            TextField("Project:", text: $project, prompt: Text("Project name"))
            Text("Leave a field empty to use the az devops default.")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear(perform: load)
    }

    private func load() {
        let preferences = ConfigurationManager().preferences
        organization = preferences.lastOrganization ?? ""
        project = preferences.lastProject ?? ""
    }

    private func save() {
        var name = organization.trimmingCharacters(in: .whitespacesAndNewlines)
        // Accept a pasted organization URL as well as a bare name
        if name.contains("://"), let url = URL(string: name) {
            name = url.lastPathComponent
        }
        organization = name
        project = project.trimmingCharacters(in: .whitespacesAndNewlines)
        ConfigurationManager().updateConfiguration(organization: name, project: project)
        NotificationCenter.default.post(name: .connectionSettingsChanged, object: nil)
    }
}
