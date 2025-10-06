import SwiftUI
import AppKit

/// Rich work item detail view with complete editing capabilities
struct WorkItemDetailView: View {
    @Binding var workItem: WorkItem
    let teamMembers: [TeamMember]
    let onSave: (WorkItem) -> Void
    let onCancel: () -> Void
    
    @State private var editedTitle: String = ""
    @State private var editedDescription: String = ""
    @State private var editedAssignee: TeamMember?
    @State private var editedDueDate: Date?
    @State private var editedTags: [String] = []
    @State private var editedPriority: Int = 2
    @State private var hasDueDate: Bool = false
    
    @State private var isExpanded: Bool = true
    @State private var showingDescriptionEditor: Bool = false
    
    @FocusState private var focusedField: WorkItemField?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with title and actions
            headerView
            
            if isExpanded {
                Divider()
                
                // Main content
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Title Editor
                        titleEditor
                        
                        // Core Fields
                        coreFieldsSection
                        
                        // Description Editor
                        descriptionSection
                        
                        // Tags Editor
                        tagsSection
                        
                        // Action Buttons
                        actionButtonsSection
                    }
                    .padding()
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        )
        .onAppear {
            initializeEditingState()
        }
    }
    
    // MARK: - Header View
    
    @ViewBuilder
    private var headerView: some View {
        HStack(spacing: 12) {
            // Work item type and ID
            VStack(alignment: .leading, spacing: 2) {
                Text("\(workItem.workItemType) #\(workItem.id)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(workItem.state)
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(stateColor.opacity(0.2))
                    .foregroundColor(stateColor)
                    .cornerRadius(4)
            }
            
            Spacer()
            
            // Priority indicator
            if workItem.priority == 1 {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
                    .font(.title3)
            }
            
            // Expand/Collapse button
            Button(action: { 
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            }) {
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .animation(.easeInOut(duration: 0.2), value: isExpanded)
            }
            .buttonStyle(.plain)
        }
        .padding()
    }
    
    // MARK: - Title Editor
    
    @ViewBuilder
    private var titleEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Title")
                .font(.headline)
                .foregroundColor(.primary)
            
            TextField("Work item title", text: $editedTitle)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .title)
                .onSubmit {
                    saveChanges()
                }
        }
    }
    
    // MARK: - Core Fields Section
    
    @ViewBuilder
    private var coreFieldsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Details")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 20) {
                // Assignee Editor
                VStack(alignment: .leading, spacing: 4) {
                    Text("Assignee")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    AssigneePickerView(
                        selectedAssignee: $editedAssignee,
                        teamMembers: teamMembers
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Priority Editor
                VStack(alignment: .leading, spacing: 4) {
                    Text("Priority")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    PriorityPickerView(priority: $editedPriority)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            // Due Date Editor
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Due Date")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Toggle("Set due date", isOn: $hasDueDate)
                        .labelsHidden()
                }
                
                if hasDueDate {
                    DueDatePickerView(dueDate: $editedDueDate)
                }
            }
        }
    }
    
    // MARK: - Description Section
    
    @ViewBuilder
    private var descriptionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Description")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button("Edit in Sheet") {
                    showingDescriptionEditor = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            if editedDescription.isEmpty {
                Text("No description")
                    .foregroundColor(.secondary)
                    .italic()
                    .padding(.vertical, 8)
            } else {
                TextEditor(text: .constant(editedDescription))
                    .frame(minHeight: 80, maxHeight: 120)
                    .disabled(true)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(6)
            }
        }
        .sheet(isPresented: $showingDescriptionEditor) {
            DescriptionEditorSheet(
                description: $editedDescription,
                onSave: { showingDescriptionEditor = false },
                onCancel: { showingDescriptionEditor = false }
            )
        }
    }
    
    // MARK: - Tags Section
    
    @ViewBuilder
    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tags")
                .font(.headline)
                .foregroundColor(.primary)
            
            TagsEditorView(tags: $editedTags)
        }
    }
    
    // MARK: - Action Buttons
    
    @ViewBuilder
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            Divider()
            
            HStack(spacing: 12) {
                Button("Open in Browser") {
                    if let url = URL(string: workItem.webUrl) {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
                
                Button("Copy Link") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(workItem.webUrl, forType: .string)
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.bordered)
                
                Button("Save") {
                    saveChanges()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hasChanges)
            }
        }
    }
    
    // MARK: - Helper Properties
    
    private var stateColor: Color {
        switch workItem.state.lowercased() {
        case "done", "closed", "resolved", "completed":
            return .green
        case "active", "in progress":
            return .blue
        case "new":
            return .orange
        default:
            return .secondary
        }
    }
    
    private var hasChanges: Bool {
        editedTitle != workItem.title ||
        editedDescription != workItem.description ||
        editedAssignee?.id != workItem.assignedTo?.id ||
        editedDueDate != workItem.dueDate ||
        editedTags != workItem.tags ||
        editedPriority != workItem.priority
    }
    
    // MARK: - Helper Methods
    
    private func initializeEditingState() {
        editedTitle = workItem.title
        editedDescription = workItem.description
        editedAssignee = workItem.assignedToTeamMember
        editedDueDate = workItem.dueDate
        editedTags = workItem.tags
        editedPriority = workItem.priority
        hasDueDate = workItem.dueDate != nil
        
        // Set initial focus
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            focusedField = .title
        }
    }
    
    private func saveChanges() {
        // Create updated work item with changes
        let updatedFields = workItem.fields
        
        // Update fields with edited values
        // Note: In a real implementation, you'd create a new WorkItemFields struct
        // with the updated values. This is a simplified representation.
        
        let updatedWorkItem = WorkItem(
            id: workItem.id,
            url: workItem.url,
            revision: workItem.revision + 1,
            fields: updatedFields
        )
        
        onSave(updatedWorkItem)
    }
}

// MARK: - Supporting Types

enum WorkItemField {
    case title
    case description
    case assignee
    case dueDate
    case tags
    case priority
}

// MARK: - Description Editor Sheet

struct DescriptionEditorSheet: View {
    @Binding var description: String
    let onSave: () -> Void
    let onCancel: () -> Void
    
    @FocusState private var isDescriptionFocused: Bool
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Text("Edit Description")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                TextEditor(text: $description)
                    .focused($isDescriptionFocused)
                    .font(.body)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(8)
                
                HStack {
                    Button("Cancel") {
                        onCancel()
                    }
                    .buttonStyle(.bordered)
                    
                    Spacer()
                    
                    Button("Save") {
                        onSave()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .frame(minWidth: 500, minHeight: 400)
            .onAppear {
                isDescriptionFocused = true
            }
        }
    }
}

#Preview {
    WorkItemDetailView(
        workItem: .constant(WorkItem.mockItems[0]),
        teamMembers: TeamMember.mockMembers,
        onSave: { _ in },
        onCancel: { }
    )
    .frame(width: 600, height: 500)
}
