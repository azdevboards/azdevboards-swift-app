import Foundation

/// Utility to convert between Azure DevOps HTML and Markdown
/// Azure DevOps stores work item descriptions as HTML, but Markdown is easier to edit
struct HTMLMarkdownConverter {
    
    // MARK: - HTML to Markdown Conversion
    
    /// Convert Azure DevOps HTML to Markdown for editing
    static func htmlToMarkdown(_ html: String) -> String {
        guard !html.isEmpty else { return "" }
        
        var markdown = html
        
        // Remove common HTML entities first
        markdown = decodeHTMLEntities(markdown)
        
        // Headers (h1-h6)
        for i in 1...6 {
            markdown = markdown.replacingOccurrences(
                of: "<h\(i)[^>]*>(.*?)</h\(i)>",
                with: String(repeating: "#", count: i) + " $1\n",
                options: .regularExpression
            )
        }
        
        // Bold: <strong>, <b>
        markdown = markdown.replacingOccurrences(
            of: #"<strong>(.*?)</strong>"#,
            with: "**$1**",
            options: .regularExpression
        )
        markdown = markdown.replacingOccurrences(
            of: #"<b>(.*?)</b>"#,
            with: "**$1**",
            options: .regularExpression
        )
        
        // Italic: <em>, <i>
        markdown = markdown.replacingOccurrences(
            of: #"<em>(.*?)</em>"#,
            with: "*$1*",
            options: .regularExpression
        )
        markdown = markdown.replacingOccurrences(
            of: #"<i>(.*?)</i>"#,
            with: "*$1*",
            options: .regularExpression
        )
        
        // Code inline: <code>
        markdown = markdown.replacingOccurrences(
            of: #"<code>(.*?)</code>"#,
            with: "`$1`",
            options: .regularExpression
        )
        
        // Links: <a href="url">text</a>
        markdown = markdown.replacingOccurrences(
            of: #"<a\s+href=["']([^"']+)["'][^>]*>(.*?)</a>"#,
            with: "[$2]($1)",
            options: .regularExpression
        )
        
        // Line breaks: <br>, <br/>
        markdown = markdown.replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: .regularExpression)
        
        // Unordered lists: <ul><li>
        markdown = convertUnorderedLists(markdown)
        
        // Ordered lists: <ol><li>
        markdown = convertOrderedLists(markdown)
        
        // Paragraphs and divs - remove tags but keep content
        markdown = markdown.replacingOccurrences(of: #"</?p[^>]*>"#, with: "\n", options: .regularExpression)
        markdown = markdown.replacingOccurrences(of: #"</?div[^>]*>"#, with: "\n", options: .regularExpression)
        
        // Code blocks and pre tags
        markdown = markdown.replacingOccurrences(of: #"</?pre[^>]*>"#, with: "```\n", options: .regularExpression)
        
        // Remove any remaining HTML tags
        markdown = markdown.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: "",
            options: .regularExpression
        )
        
        // Clean up excessive newlines
        markdown = markdown.replacingOccurrences(
            of: #"\n{3,}"#,
            with: "\n\n",
            options: .regularExpression
        )
        
        return markdown.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // MARK: - Markdown to HTML Conversion
    
    /// Convert Markdown to Azure DevOps HTML for saving
    static func markdownToHTML(_ markdown: String) -> String {
        guard !markdown.isEmpty else { return "" }
        
        var html = markdown
        
        // Headers (markdown to HTML) - process from h6 to h1 to avoid conflicts
        for i in (1...6).reversed() {
            let headerMarker = String(repeating: "#", count: i)
            // Match headers at start of line
            let lines = html.components(separatedBy: "\n")
            html = lines.map { line in
                if line.hasPrefix(headerMarker + " ") {
                    let content = line.dropFirst(i + 1)
                    return "<h\(i)>\(content)</h\(i)>"
                }
                return line
            }.joined(separator: "\n")
        }
        
        // Code blocks (must come before inline code) - use fenced code blocks
        let codeBlockPattern = #"```[^\n]*\n(.*?)\n```"#
        if let regex = try? NSRegularExpression(pattern: codeBlockPattern, options: [.dotMatchesLineSeparators]) {
            let nsString = html as NSString
            let matches = regex.matches(in: html, range: NSRange(location: 0, length: nsString.length))
            
            for match in matches.reversed() {
                if match.numberOfRanges >= 2, let range = Range(match.range(at: 1), in: html) {
                    let codeContent = String(html[range])
                    let fullRange = Range(match.range, in: html)!
                    html.replaceSubrange(fullRange, with: "<pre>\(codeContent)</pre>")
                }
            }
        }
        
        // Bold: **text** or __text__
        html = html.replacingOccurrences(
            of: #"\*\*([^\*]+)\*\*"#,
            with: "<strong>$1</strong>",
            options: .regularExpression
        )
        html = html.replacingOccurrences(
            of: #"__([^_]+)__"#,
            with: "<strong>$1</strong>",
            options: .regularExpression
        )
        
        // Italic: *text* or _text_ (but not ** or __)
        html = html.replacingOccurrences(
            of: #"(?<!\*)\*([^\*\n]+)\*(?!\*)"#,
            with: "<em>$1</em>",
            options: .regularExpression
        )
        html = html.replacingOccurrences(
            of: #"(?<!_)_([^_\n]+)_(?!_)"#,
            with: "<em>$1</em>",
            options: .regularExpression
        )
        
        // Inline code: `code`
        html = html.replacingOccurrences(
            of: #"`([^`]+)`"#,
            with: "<code>$1</code>",
            options: .regularExpression
        )
        
        // Links: [text](url)
        html = html.replacingOccurrences(
            of: #"\[([^\]]+)\]\(([^\)]+)\)"#,
            with: "<a href=\"$2\">$1</a>",
            options: .regularExpression
        )
        
        // Unordered lists: - item or * item
        html = convertMarkdownUnorderedListsToHTML(html)
        
        // Ordered lists: 1. item
        html = convertMarkdownOrderedListsToHTML(html)
        
        // Paragraphs - wrap text blocks in <p> tags
        let lines = html.components(separatedBy: "\n\n")
        html = lines.map { block in
            let trimmed = block.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return "" }
            // Don't wrap lists, headers, or pre tags in <p>
            if trimmed.hasPrefix("<ul>") || trimmed.hasPrefix("<ol>") || 
               trimmed.hasPrefix("<h") || trimmed.hasPrefix("<pre>") {
                return trimmed
            }
            // Replace single newlines with <br/>
            let withBreaks = trimmed.replacingOccurrences(of: "\n", with: "<br/>")
            return "<p>\(withBreaks)</p>"
        }.filter { !$0.isEmpty }.joined(separator: "\n")
        
        return html
    }
    
    // MARK: - Helper Methods
    
    private static func decodeHTMLEntities(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: "&nbsp;", with: " ")
        result = result.replacingOccurrences(of: "&amp;", with: "&")
        result = result.replacingOccurrences(of: "&lt;", with: "<")
        result = result.replacingOccurrences(of: "&gt;", with: ">")
        result = result.replacingOccurrences(of: "&quot;", with: "\"")
        result = result.replacingOccurrences(of: "&#39;", with: "'")
        return result
    }
    
    private static func convertUnorderedLists(_ html: String) -> String {
        var result = html
        
        // Match <ul>...</ul> blocks
        let ulPattern = #"<ul[^>]*>(.*?)</ul>"#
        if let regex = try? NSRegularExpression(pattern: ulPattern, options: [.dotMatchesLineSeparators]) {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result))
            
            for match in matches.reversed() {
                if let range = Range(match.range, in: result) {
                    let listContent = String(result[range])
                    
                    // Extract list items
                    let liPattern = #"<li[^>]*>(.*?)</li>"#
                    var markdownList = ""
                    
                    if let liRegex = try? NSRegularExpression(pattern: liPattern, options: [.dotMatchesLineSeparators]) {
                        let liMatches = liRegex.matches(in: listContent, range: NSRange(listContent.startIndex..., in: listContent))
                        
                        for liMatch in liMatches {
                            if let liRange = Range(liMatch.range(at: 1), in: listContent) {
                                let item = String(listContent[liRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                                markdownList += "- \(item)\n"
                            }
                        }
                    }
                    
                    result.replaceSubrange(range, with: markdownList)
                }
            }
        }
        
        return result
    }
    
    private static func convertOrderedLists(_ html: String) -> String {
        var result = html
        
        // Match <ol>...</ol> blocks
        let olPattern = #"<ol[^>]*>(.*?)</ol>"#
        if let regex = try? NSRegularExpression(pattern: olPattern, options: [.dotMatchesLineSeparators]) {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result))
            
            for match in matches.reversed() {
                if let range = Range(match.range, in: result) {
                    let listContent = String(result[range])
                    
                    // Extract list items
                    let liPattern = #"<li[^>]*>(.*?)</li>"#
                    var markdownList = ""
                    var counter = 1
                    
                    if let liRegex = try? NSRegularExpression(pattern: liPattern, options: [.dotMatchesLineSeparators]) {
                        let liMatches = liRegex.matches(in: listContent, range: NSRange(listContent.startIndex..., in: listContent))
                        
                        for liMatch in liMatches {
                            if let liRange = Range(liMatch.range(at: 1), in: listContent) {
                                let item = String(listContent[liRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                                markdownList += "\(counter). \(item)\n"
                                counter += 1
                            }
                        }
                    }
                    
                    result.replaceSubrange(range, with: markdownList)
                }
            }
        }
        
        return result
    }
    
    private static func convertMarkdownUnorderedListsToHTML(_ markdown: String) -> String {
        var result = ""
        var inList = false
        
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                if !inList {
                    result += "<ul>\n"
                    inList = true
                }
                let item = String(trimmed.dropFirst(2))
                result += "<li>\(item)</li>\n"
            } else {
                if inList {
                    result += "</ul>\n"
                    inList = false
                }
                result += line + "\n"
            }
        }
        
        if inList {
            result += "</ul>\n"
        }
        
        return result
    }
    
    private static func convertMarkdownOrderedListsToHTML(_ markdown: String) -> String {
        var result = ""
        var inList = false
        
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            // Check if line starts with number followed by period
            if let regex = try? NSRegularExpression(pattern: #"^\d+\.\s+"#),
               regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                if !inList {
                    result += "<ol>\n"
                    inList = true
                }
                let item = trimmed.replacingOccurrences(
                    of: #"^\d+\.\s+"#,
                    with: "",
                    options: .regularExpression
                )
                result += "<li>\(item)</li>\n"
            } else {
                if inList {
                    result += "</ol>\n"
                    inList = false
                }
                result += line + "\n"
            }
        }
        
        if inList {
            result += "</ol>\n"
        }
        
        return result
    }
}
