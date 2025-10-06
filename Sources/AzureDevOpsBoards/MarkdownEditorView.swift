import SwiftUI
import MarkdownUI

/// Rich Markdown editor with preview and formatting toolbar
struct MarkdownEditorView: View {
    @Binding var markdown: String
    @Binding var isEditing: Bool
    let onSave: () -> Void
    
    @State private var showPreview = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            toolbar
            
            Divider()
            
            // Editor or Preview
            if showPreview {
                previewView
            } else {
                editorView
            }
        }
    }
    
    // MARK: - Toolbar
    
    private var toolbar: some View {
        HStack(spacing: 16) {
            // Formatting buttons
            Button(action: { insertMarkdown("**", "**") }) {
                Image(systemName: "bold")
            }
            .help("Bold")
            
            Button(action: { insertMarkdown("*", "*") }) {
                Image(systemName: "italic")
            }
            .help("Italic")
            
            Button(action: { insertMarkdown("`", "`") }) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
            }
            .help("Inline Code")
            
            Divider()
                .frame(height: 20)
            
            Button(action: { insertMarkdown("[", "](url)") }) {
                Image(systemName: "link")
            }
            .help("Link")
            
            Button(action: { insertList(ordered: false) }) {
                Image(systemName: "list.bullet")
            }
            .help("Bullet List")
            
            Button(action: { insertList(ordered: true) }) {
                Image(systemName: "list.number")
            }
            .help("Numbered List")
            
            Spacer()
            
            // Preview toggle
            Button(action: { showPreview.toggle() }) {
                Label(showPreview ? "Edit" : "Preview", systemImage: showPreview ? "pencil" : "eye")
            }
            .buttonStyle(.bordered)
            
            if isEditing {
                Button("Done") {
                    onSave()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(8)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    // MARK: - Editor View
    
    private var editorView: some View {
        TextEditor(text: $markdown)
            .font(.system(.body, design: .monospaced))
            .padding(12)
            .frame(minHeight: 200)
    }
    
    // MARK: - Preview View
    
    private var previewView: some View {
        ScrollView {
            Markdown(markdown)
                .markdownTheme(.gitHub)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(NSColor.textBackgroundColor))
    }
    
    // MARK: - Helper Methods
    
    private func insertMarkdown(_ prefix: String, _ suffix: String) {
        // Simple insertion - in a real app, you'd track cursor position
        markdown += prefix + "text" + suffix
    }
    
    private func insertList(ordered: Bool) {
        let newLine = markdown.isEmpty ? "" : "\n"
        if ordered {
            markdown += newLine + "1. Item"
        } else {
            markdown += newLine + "- Item"
        }
    }
}

/// Simple read-only Markdown renderer
struct MarkdownView: View {
    let markdown: String
    
    var body: some View {
        ScrollView {
            if markdown.isEmpty {
                Text("No description")
                    .foregroundColor(.secondary)
                    .italic()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            } else {
                Markdown(markdown)
                    .markdownTheme(.gitHub)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(NSColor.textBackgroundColor))
    }
}

#Preview {
    MarkdownEditorView(
        markdown: .constant("# Hello\n\nThis is **bold** and *italic* text."),
        isEditing: .constant(true),
        onSave: {}
    )
    .frame(width: 600, height: 400)
}
