import SwiftUI
import AppKit

// MARK: - Assignee Picker

struct AssigneePickerView: View {
    @Binding var selectedAssignee: TeamMember?
    let teamMembers: [TeamMember]
    
    var body: some View {
        Menu {
            Button("Unassigned") {
                selectedAssignee = nil
            }
            
            Divider()
            
            ForEach(teamMembers) { member in
                Button(member.displayName) {
                    selectedAssignee = member
                }
            }
        } label: {
            HStack {
                if let assignee = selectedAssignee {
                    Text(assignee.shortName)
                        .foregroundColor(.primary)
                } else {
                    Text("Unassigned")
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Priority Picker

struct PriorityPickerView: View {
    @Binding var priority: Int
    
    private let priorities = [
        (value: 1, name: "High", color: Color.red),
        (value: 2, name: "Medium", color: Color.orange),
        (value: 3, name: "Low", color: Color.blue),
        (value: 4, name: "Lowest", color: Color.gray)
    ]
    
    var body: some View {
        Menu {
            ForEach(priorities, id: \.value) { priorityItem in
                Button {
                    priority = priorityItem.value
                } label: {
                    HStack {
                        Circle()
                            .fill(priorityItem.color)
                            .frame(width: 8, height: 8)
                        
                        Text(priorityItem.name)
                        
                        if priority == priorityItem.value {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack {
                if let selectedPriority = priorities.first(where: { $0.value == priority }) {
                    Circle()
                        .fill(selectedPriority.color)
                        .frame(width: 8, height: 8)
                    
                    Text(selectedPriority.name)
                        .foregroundColor(.primary)
                } else {
                    Text("Select Priority")
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Due Date Picker

struct DueDatePickerView: View {
    @Binding var dueDate: Date?
    
    @State private var selectedDate: Date = Date()
    @State private var showingDatePicker: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Quick preset buttons
            HStack(spacing: 8) {
                Button("Today 5PM") {
                    setQuickDate(.todayEvening)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Button("Tomorrow 9AM") {
                    setQuickDate(.tomorrowMorning)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Button("End of Week") {
                    setQuickDate(.endOfWeek)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                
                Spacer()
                
                if dueDate != nil {
                    Button("Clear") {
                        dueDate = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .foregroundColor(.red)
                }
            }
            
            // Date picker
            HStack {
                DatePicker(
                    "Due Date",
                    selection: Binding(
                        get: { dueDate ?? selectedDate },
                        set: { newValue in
                            selectedDate = newValue
                            dueDate = newValue
                        }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
            }
            
            // Current due date display
            if let currentDueDate = dueDate {
                HStack {
                    Text("Due: \(currentDueDate, formatter: dueDateFormatter)")
                        .font(.caption)
                        .foregroundColor(currentDueDate < Date() ? .red : .secondary)
                    
                    if currentDueDate < Date() {
                        Text("(Overdue)")
                            .font(.caption)
                            .foregroundColor(.red)
                            .fontWeight(.semibold)
                    }
                }
            }
        }
        .onAppear {
            if let existingDate = dueDate {
                selectedDate = existingDate
            }
        }
    }
    
    private func setQuickDate(_ preset: DatePreset) {
        let calendar = Calendar.current
        let now = Date()
        
        switch preset {
        case .todayEvening:
            selectedDate = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: now) ?? now
        case .tomorrowMorning:
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            selectedDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        case .endOfWeek:
            let endOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.end ?? now
            selectedDate = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: endOfWeek) ?? endOfWeek
        }
        
        dueDate = selectedDate
    }
}

private enum DatePreset {
    case todayEvening
    case tomorrowMorning
    case endOfWeek
}

private let dueDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
}()

// MARK: - Tags Editor

struct TagsEditorView: View {
    @Binding var tags: [String]
    
    @State private var newTagText: String = ""
    @FocusState private var isNewTagFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Existing tags
            if !tags.isEmpty {
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 80), spacing: 8)
                ], spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        TagChip(
                            text: tag,
                            onDelete: { removeTag(tag) }
                        )
                    }
                }
            }
            
            // Add new tag
            HStack {
                TextField("Add tag", text: $newTagText)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNewTagFocused)
                    .onSubmit {
                        addTag()
                    }
                
                Button("Add") {
                    addTag()
                }
                .buttonStyle(.bordered)
                .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
    
    private func addTag() {
        let trimmedTag = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedTag.isEmpty && !tags.contains(trimmedTag) else {
            newTagText = ""
            return
        }
        
        tags.append(trimmedTag)
        newTagText = ""
        isNewTagFocused = true
    }
    
    private func removeTag(_ tag: String) {
        tags.removeAll { $0 == tag }
    }
}

// MARK: - Tag Chip

struct TagChip: View {
    let text: String
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.caption)
                .lineLimit(1)
            
            Button {
                onDelete()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.blue.opacity(0.1))
        .foregroundColor(.blue)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.blue.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - State Picker

struct StatePickerView: View {
    @Binding var state: String
    let workItemType: String
    
    // Common states for different work item types
    private var availableStates: [String] {
        switch workItemType.lowercased() {
        case "user story", "feature":
            return ["New", "Active", "Resolved", "Closed"]
        case "bug":
            return ["New", "Active", "Resolved", "Closed"]
        case "task":
            return ["To Do", "In Progress", "Done"]
        case "epic":
            return ["New", "In Progress", "Done", "Removed"]
        default:
            return ["New", "Active", "Done", "Removed"]
        }
    }
    
    var body: some View {
        Menu {
            ForEach(availableStates, id: \.self) { stateOption in
                Button {
                    state = stateOption
                } label: {
                    HStack {
                        Text(stateOption)
                        
                        if state == stateOption {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack {
                Text(state)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(stateBackgroundColor)
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(stateColor.opacity(0.5), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    private var stateColor: Color {
        switch state.lowercased() {
        case "done", "closed", "resolved", "completed":
            return .green
        case "active", "in progress":
            return .blue
        case "new", "to do":
            return .orange
        case "removed":
            return .red
        default:
            return .secondary
        }
    }
    
    private var stateBackgroundColor: Color {
        stateColor.opacity(0.1)
    }
}

// MARK: - Story Points Editor

struct StoryPointsPickerView: View {
    @Binding var storyPoints: Double?
    
    private let fibonacciPoints = [0.5, 1, 2, 3, 5, 8, 13, 21, 34]
    
    var body: some View {
        Menu {
            Button("No Story Points") {
                storyPoints = nil
            }
            
            Divider()
            
            ForEach(fibonacciPoints, id: \.self) { points in
                Button {
                    storyPoints = points
                } label: {
                    HStack {
                        Text("\(points, specifier: "%.1f") points")
                        
                        if storyPoints == points {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack {
                if let points = storyPoints {
                    Text("\(points, specifier: "%.1f") points")
                        .foregroundColor(.primary)
                } else {
                    Text("No Story Points")
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Work Estimation Editor

struct WorkEstimationView: View {
    @Binding var originalEstimate: Double?
    @Binding var remainingWork: Double?
    @Binding var completedWork: Double?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Work Estimation (Hours)")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Original")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    TextField("0", value: $originalEstimate, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Remaining")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    TextField("0", value: $remainingWork, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Completed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    TextField("0", value: $completedWork, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }
                
                Spacer()
            }
            
            // Progress indicator
            if let original = originalEstimate, 
               let completed = completedWork,
               original > 0 {
                
                let progress = min(completed / original, 1.0)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Progress")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(progress * 100))%")
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    
                    ProgressView(value: progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                }
            }
        }
    }
}

// MARK: - Previews

#Preview("Assignee Picker") {
    AssigneePickerView(
        selectedAssignee: .constant(TeamMember.mockMembers[0]),
        teamMembers: TeamMember.mockMembers
    )
    .frame(width: 200)
    .padding()
}

#Preview("Priority Picker") {
    PriorityPickerView(priority: .constant(1))
        .frame(width: 150)
        .padding()
}

#Preview("Due Date Picker") {
    DueDatePickerView(dueDate: .constant(Date().addingTimeInterval(86400)))
        .frame(width: 300)
        .padding()
}

#Preview("Tags Editor") {
    TagsEditorView(tags: .constant(["frontend", "bug", "high-priority"]))
        .frame(width: 300)
        .padding()
}
